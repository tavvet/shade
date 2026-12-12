import AppKit
import SwiftTerm
import ShadeCore

/// Owns SwiftTerm's view and process lifecycle for one tab. It converts
/// delegate/parser callbacks into main-actor closures so the session layer does
/// not need to implement SwiftTerm protocols or manage their threading rules.
@MainActor
final class TerminalProcessController: NSObject {
    typealias ProcessStarter = @MainActor (
        _ view: LocalProcessTerminalView,
        _ executable: String,
        _ arguments: [String],
        _ environment: [String]?,
        _ execName: String?,
        _ currentDirectory: String?
    ) -> Bool
    typealias SignalSender = @MainActor (Int32, Int32) -> Int32
    /// Builds the shell environment from the shell name and the enrichment
    /// setting; nil keeps SwiftTerm's default environment.
    typealias ShellEnvironmentBuilder = @MainActor (_ shellName: String, _ enrichment: Bool) -> [String]?

    let view: LocalProcessTerminalView
    let shellName: String

    var onExit: (() -> Void)?
    var onOpenLink: ((String) -> Void)?
    var onActivity: (() -> Void)?
    var onBell: (() -> Bool)?
    var onPromptMark: ((TerminalOscEvent) -> Void)?
    var onTerminalResize: ((Int) -> Void)?
    var onTitleChange: ((String) -> Void)?
    var onCwdChange: ((String) -> Void)?
    var onUserInput: (() -> Void)?

    private let delegateProxy: TerminalDelegateProxy
    private let activityView: ActivityTerminalView
    private let launchConfiguration: TerminalLaunchConfiguration
    private let shellPath: String
    private let shellEnvironment: ShellEnvironmentBuilder
    private let processStarter: ProcessStarter
    private let signalSender: SignalSender
    private var didPadInitialPrompt = false
    private var didStartProcess = false
    /// Set by a restart: every later launch is a local login shell in this
    /// directory, never the configured initial command (such as `ssh`) again.
    private var restartDirectory: String??

    init(
        configuration: TerminalLaunchConfiguration = TerminalLaunchConfiguration(),
        terminalOptions: TerminalOptions = .default,
        shellPath: String = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh",
        processStarter: ProcessStarter? = nil,
        signalSender: @escaping SignalSender = { kill($0, $1) },
        shellEnvironment: @escaping ShellEnvironmentBuilder = {
            ShellIntegration.environment(shellName: $0, enabled: $1)
        }
    ) {
        self.shellPath = shellPath
        self.shellEnvironment = shellEnvironment
        shellName = (shellPath as NSString).lastPathComponent
        launchConfiguration = configuration
        self.signalSender = signalSender
        self.processStarter = processStarter ?? { view, executable, arguments, environment,
                                                   execName, currentDirectory in
            view.startProcess(
                executable: executable,
                args: arguments,
                environment: environment,
                execName: execName,
                currentDirectory: currentDirectory
            )
            // SwiftTerm does not return a launch result. It assigns shellPid only
            // after forkpty succeeds, and leaves it at zero when PTY creation fails.
            return view.process.shellPid > 0
        }

        let activityView = ActivityTerminalView(frame: .zero, options: terminalOptions)
        self.activityView = activityView
        view = activityView
        delegateProxy = TerminalDelegateProxy(forward: activityView.terminalDelegate)
        super.init()

        view.processDelegate = self
        activityView.linkShellState = { [weak self] in
            guard let self else { return nil }
            return .init(running: self.isRunning && !self.view.process.windingDown,
                         pid: self.shellPid, foregroundGroup: self.foregroundProcessGroup)
        }
        view.terminalDelegate = delegateProxy
        activityView.onCheckedLink = { [weak self] link in
            // The proxy forwarded the request to the view. SwiftTerm can
            // check the view's lifetime, but only Shade knows which proxy
            // must still own a delayed confirmation.
            guard let self, self.view.terminalDelegate === self.delegateProxy else { return }
            self.onOpenLink?(link)
        }
        delegateProxy.onBell = { [weak self] in
            MainActor.assumeIsolated { self?.onBell?() ?? false }
        }
        delegateProxy.onSizeChanged = { [weak self] columns in
            MainActor.assumeIsolated { self?.onTerminalResize?(columns) }
        }
        activityView.onData = { [weak self] in
            MainActor.assumeIsolated { self?.onActivity?() }
        }
        activityView.onUserInput = { [weak self] in
            MainActor.assumeIsolated { self?.onUserInput?() }
        }
        activityView.onOSC133 = { [weak self] event in
            self?.onPromptMark?(event)
        }

        view.translatesAutoresizingMaskIntoConstraints = false
    }

    var isRunning: Bool { view.process.running }
    var shellPid: Int32 { view.process.shellPid }
    var foregroundProcessGroup: Int32? {
        guard case .success(let fileDescriptor?) = view.process.duplicatePrimaryDescriptor() else {
            return nil
        }
        defer { close(fileDescriptor) }
        let processGroup = tcgetpgrp(fileDescriptor)
        return processGroup > 0 ? processGroup : nil
    }

    /// Starts the process once. `shellEnrichment` is the current setting, read
    /// by the caller at each attempt so a retried launch uses the latest value.
    func start(shellEnrichment: Bool) {
        guard !isRunning,
              !didStartProcess else { return }
        if !didPadInitialPrompt {
            padCursorToBottom()
            didPadInitialPrompt = true
        }
        let shellEnvironment = shellEnvironment(shellName, shellEnrichment)
        if let restartDirectory {
            didStartProcess = startLoginShell(
                environment: shellEnvironment,
                directory: restartDirectory
            )
        } else if let initialCommand = launchConfiguration.initialCommand {
            didStartProcess = startCommandSequence(
                initialCommand,
                shellEnvironment: shellEnvironment
            )
        } else {
            didStartProcess = startLoginShell(
                environment: shellEnvironment,
                directory: launchConfiguration.startupDirectory
            )
        }
    }

    /// Starts a new local login shell in this view after the previous process
    /// exited, for a tab that must not close. A configured initial command
    /// (such as `ssh`) is not repeated. Returns false while a process is still
    /// active, including SwiftTerm's wind-down after an exit.
    @discardableResult
    func restartLoginShell(shellEnrichment: Bool, directory: String?) -> Bool {
        guard !isRunning, !view.process.windingDown else { return false }
        restartDirectory = .some(directory)
        resetModesLeftByExitedProcess()
        view.feed(text: "\r\n[Shade] Shell exited; restarted because the tab is pinned.\r\n")
        didStartProcess = startLoginShell(
            environment: shellEnvironment(shellName, shellEnrichment),
            directory: directory
        )
        return didStartProcess
    }

    private func startCommandSequence(
        _ initialCommand: ProcessInvocation,
        shellEnvironment: [String]?
    ) -> Bool {
        let invocation = TerminalCommandSequence.invocation(
            initialCommand: initialCommand,
            loginShellPath: shellPath
        )
        let environment = TerminalCommandSequence.environment(
            shellIntegrationEnvironment: shellEnvironment
        )
        return processStarter(
            view,
            invocation.executable,
            invocation.arguments,
            environment,
            nil,
            launchConfiguration.startupDirectory
        )
    }

    private func startLoginShell(environment: [String]?, directory: String?) -> Bool {
        processStarter(
            view,
            shellPath,
            ["-l"],
            environment,
            "-" + shellName,
            directory
        )
    }

    /// The exited process may have left the alternate screen, a hidden
    /// cursor, mouse reporting or bracketed paste on. No PTY output is in
    /// flight once it exited, so these local sequences cannot split one.
    private func resetModesLeftByExitedProcess() {
        let isAlternateScreen = view.terminalInputStateSnapshot()?.isAlternateBuffer ?? false
        // 1049l also restores the saved cursor, so send it only when needed.
        let leaveAlternateScreen = isAlternateScreen ? "\u{1B}[?1049l" : ""
        view.feed(text: leaveAlternateScreen
            + "\u{1B}[0m\u{1B}[?25h\u{1B}[?2004l\u{1B}[?1l\u{1B}>"
            + "\u{1B}[?1000l\u{1B}[?1002l\u{1B}[?1003l\u{1B}[?1006l")
    }

    func terminate() {
        guard isRunning else { return }
        // SwiftTerm keeps running true while draining an exited child's output,
        // but clears shellPid first. Never interpret that zero as our own group.
        let pid = shellPid
        guard pid > 0 else { return }
        // forkpty makes the PTY owner its process-group leader. A configured
        // command is a child of our wrapper, so terminate the complete group
        // and prevent the wrapper from continuing into the login shell.
        if getpgid(pid) != pid || signalSender(-pid, SIGTERM) != 0 {
            _ = signalSender(pid, SIGTERM)
        }
    }

    func sendUserInput(_ bytes: [UInt8]) {
        activityView.sendUserInput(bytes)
    }

    func showRespawnStoppedNotice() {
        view.feed(
            text: "\r\n[Shade] Shell exited repeatedly; automatic restart stopped. "
                + "Press ⌘W to retry.\r\n"
        )
    }

    func showPinnedRestartStoppedNotice() {
        view.feed(
            text: "\r\n[Shade] Shell exited repeatedly; automatic restart stopped. "
                + "Unpin the tab (⌘⇧K) and press ⌘W to close it.\r\n"
        )
    }

    private func padCursorToBottom() {
        let rows = view.terminalDimensions.rows
        guard rows > 1 else { return }
        view.feed(text: String(repeating: "\n", count: rows - 1))
    }
}

extension TerminalProcessController: LocalProcessTerminalViewDelegate {
    nonisolated func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}

    nonisolated func setTerminalTitle(source: LocalProcessTerminalView, title: String) {
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.onTitleChange?(title) }
        }
    }

    nonisolated func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {
        let path = directory ?? ""
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.onCwdChange?(path) }
        }
    }

    nonisolated func processTerminated(source: TerminalView, exitCode: Int32?) {
        DispatchQueue.main.async { [weak self] in
            self?.activityView.clearLinkHover()
            self?.onExit?()
        }
    }
}
