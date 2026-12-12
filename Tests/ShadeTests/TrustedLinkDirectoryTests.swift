import AppKit
import XCTest
@testable import SwiftTerm
@testable import Shade

final class TrustedLinkDirectoryTests: XCTestCase {
    private let local = TrustedLinkDirectory.State(running: true, pid: 10, foregroundGroup: 10)
    private let shell = TrustedLinkDirectory.ShellIdentity(
        path: "/bin/zsh", group: 10, startedSeconds: 100, startedMicroseconds: 0)

    func testReadsFreshCwdOnEveryActivation() {
        var directory = "/first"
        let read = { TrustedLinkDirectory.read(state: { self.local }, inspect: { _ in self.shell }, cwd: { _ in directory }) }
        XCTAssertEqual(read(), "/first")
        directory = "/second"
        XCTAssertEqual(read(), "/second")
    }

    func testMissingLifecycleOrForegroundGroupNeverReadsCwd() {
        for state in [TrustedLinkDirectory.State(running: false, pid: 10, foregroundGroup: 10),
                      .init(running: true, pid: 0, foregroundGroup: 10),
                      .init(running: true, pid: 10, foregroundGroup: nil),
                      .init(running: true, pid: 10, foregroundGroup: 20)] {
            XCTAssertNil(TrustedLinkDirectory.read(state: { state }, inspect: { _ in self.shell }, cwd: { _ in
                XCTFail("Untrusted lifecycle must not read cwd"); return "/wrong"
            }))
        }
    }

    func testMissingMetadataAndUnreadableOrInvalidCwdFailClosed() {
        XCTAssertNil(TrustedLinkDirectory.read(state: { local }, inspect: { _ in nil }, cwd: { _ in "/wrong" }))
        for directory in [nil, "", "relative", "/bad\0path"] as [String?] {
            XCTAssertNil(TrustedLinkDirectory.read(state: { local }, inspect: { _ in shell }, cwd: { _ in directory }))
        }
    }

    func testShellDirectoryUsesSwiftTermsCharacterPolicyBeforeURLConversion() {
        let samples = ["\n", "\t", "\u{7f}", "\u{9f}", "\u{61c}", "\u{200b}", "\u{200f}",
                       "\u{2028}", "\u{2029}", "\u{202e}", "\u{2066}", "\u{2069}", "\u{feff}",
                       " ", "é", "каталог", "日本語"]
        for sample in samples {
            let path = "/tmp/one" + sample + "two"
            let directory = TrustedLinkDirectory.read(state: { local }, inspect: { _ in shell }, cwd: { _ in path })
            XCTAssertEqual(directory, UntrustedTerminalLink.containsUnsafeCharacters(path) ? nil : path,
                           sample.debugDescription)
        }
    }

    func testExitAndRestartNeverReuseOldDirectory() {
        var state = local
        let read = { TrustedLinkDirectory.read(state: { state }, inspect: { _ in self.shell }, cwd: { _ in "/old" }) }
        XCTAssertEqual(read(), "/old")
        state.running = false
        XCTAssertNil(read())
        state = .init(running: true, pid: 20, foregroundGroup: 20)
        XCTAssertNil(read()) // Old process metadata cannot qualify the new PID.
        var replacement = shell
        replacement.group = 20
        XCTAssertEqual(TrustedLinkDirectory.read(state: { state }, inspect: { _ in replacement }, cwd: { _ in "/new" }), "/new")
    }

    func testProcessIdentityOrLifecycleChangeDuringReadFailsClosed() {
        var identity = shell
        XCTAssertNil(TrustedLinkDirectory.read(state: { local }, inspect: { _ in identity }, cwd: { _ in
            identity.startedSeconds += 1 // Same PID reused by a different process.
            return "/stale"
        }))
        var state = local
        XCTAssertNil(TrustedLinkDirectory.read(state: { state }, inspect: { _ in shell }, cwd: { _ in
            state.running = false
            return "/stale"
        }))
    }

    func testLocalShellRequiresCompletePositiveInspection() {
        XCTAssertEqual(ProcessTree.idleLocalShell(10, metadata: { _ in shell }, children: { _ in [] }), shell)
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { _ in nil }, children: { _ in [] }))
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { _ in shell }, children: { _ in nil }))
        var unknownGroup = shell
        unknownGroup.group = 0
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { _ in unknownGroup }, children: { _ in [] }))
        for path in ["/usr/bin/ssh", "/usr/local/bin/zsh", "/usr/bin/tmux", ""] {
            var remote = shell
            remote.path = path
            XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { _ in remote }, children: { _ in [] }))
        }
    }

    func testRemoteForegroundWrapperFailsButVerifiedBackgroundSSHDoesNot() {
        var ssh = shell
        ssh.path = "/usr/bin/ssh"
        let children: (Int32) -> [Int32]? = { $0 == 10 ? [20] : [] }
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { $0 == 10 ? self.shell : ssh }, children: children))
        ssh.group = 20
        XCTAssertNotNil(ProcessTree.idleLocalShell(10, metadata: { $0 == 10 ? self.shell : ssh }, children: children))
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { $0 == 10 ? self.shell : nil }, children: children))
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { $0 == 10 ? self.shell : ssh }, children: { $0 == 10 ? [20] : nil }))
    }

    func testNestedForegroundChildAndCyclesFailClosed() {
        var background = shell
        background.group = 20
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { $0 == 20 ? background : self.shell },
                                              children: { $0 == 10 ? [20] : ($0 == 20 ? [30] : []) }))
        XCTAssertNil(ProcessTree.idleLocalShell(10, metadata: { $0 == 10 ? self.shell : background },
                                              children: { $0 == 10 ? [20] : [10] }))
    }

    func testBackgroundMetadataChangesInvalidateRead() {
        var background = shell
        background.group = 20
        background.path = "/usr/bin/ssh"
        let inspect: (Int32) -> TrustedLinkDirectory.ShellIdentity? = { pid in
            ProcessTree.idleLocalShell(pid, metadata: { $0 == 10 ? self.shell : background },
                                      children: { $0 == 10 ? [20] : [] })
        }
        XCTAssertNil(TrustedLinkDirectory.read(state: { local }, inspect: inspect, cwd: { _ in
            background.startedSeconds += 1
            return "/changed"
        }))
        background.group = 0
        XCTAssertNil(inspect(10))
    }

    func testChildSnapshotDistinguishesEmptySuccessFromZeroByteFailure() {
        errno = EACCES // Stale errno must be cleared before a successful call.
        XCTAssertEqual(ProcessTree.inspectedChildren(10, list: { _, _, _ in
            XCTAssertEqual(errno, 0)
            return 0
        }), [])
        for error in [EACCES, ESRCH, EPERM] {
            XCTAssertNil(ProcessTree.inspectedChildren(10, list: { _, _, _ in
                errno = error
                return 0
            }))
        }
    }

    func testChildSnapshotRejectsInvalidLengthsAndRetainsKnownChildren() {
        for bytes in [-1, 1, 256, 260] as [Int32] {
            XCTAssertNil(ProcessTree.inspectedChildren(10, list: { _, _, _ in bytes }))
        }
        XCTAssertEqual(ProcessTree.inspectedChildren(10, list: { _, buffer, _ in
            buffer.storeBytes(of: pid_t(20), as: pid_t.self)
            return Int32(MemoryLayout<pid_t>.stride)
        }), [20])
    }
}

@MainActor
final class TrustedLinkDirectoryIntegrationTests: XCTestCase {
    func testHoverRechecksTheSamePathAfterSilentDirectoryChanges() throws {
        try checkSilentDirectoryChanges(inWindow: false)
    }

    func testWindowRefreshesOnlyTheLinkStillUnderThePointer() throws {
        try checkSilentDirectoryChanges(inWindow: true)
    }

    private func checkSilentDirectoryChanges(inWindow: Bool) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let first = root.appendingPathComponent("first")
        let second = root.appendingPathComponent("second")
        try FileManager.default.createDirectory(at: first, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: second, withIntermediateDirectories: true)
        try Data("text".utf8).write(to: first.appendingPathComponent("note.txt"))

        let controller = TerminalProcessController(shellPath: "/bin/sh")
        let view = try XCTUnwrap(controller.view as? ActivityTerminalView)
        // The shell changes directory on each input line without producing
        // any output that would independently invalidate the hover.
        let script = "stty -echo && cd first && read a && cd ../second && read b && cd ../first && read c"
        view.onData = { XCTFail("Expected a silent shell") }
        view.startProcess(executable: "/bin/sh", args: ["-c", script],
                          environment: ["PATH=/usr/bin:/bin", "HOME=\(root.path)", "TERM=xterm-256color"],
                          currentDirectory: root.path)
        defer {
            view.process.terminate()
            withExtendedLifetime(controller) {}
        }
        let cwd = { view.trustedLinkDirectory().map { URL(fileURLWithPath: $0).lastPathComponent } }
        let hand = { view.pointerShowsHand(overLink: "./note.txt", isExplicit: false) }
        waitForCondition { cwd() == "first" }

        var window: NSWindow?
        let previousCursor = NSCursor.current
        defer {
            window?.orderOut(nil)
            if inWindow { previousCursor.set() }
        }
        if inWindow {
            // Supply a real hover location for SwiftTerm's synchronous
            // refresh without relying on the user's mouse or modifiers.
            let frame = NSRect(x: 0, y: 0, width: 500, height: 200)
            let host = NSWindow(contentRect: frame.offsetBy(dx: -30000, dy: -30000),
                                styleMask: .borderless, backing: .buffered, defer: false)
            window = host
            host.contentView = NSView(frame: frame)
            view.frame = frame
            view.translatesAutoresizingMaskIntoConstraints = true
            host.contentView?.addSubview(view)
            view.heldModifierFlags = { .command }
            host.orderFrontRegardless()
            view.feed(text: "./note.txt      ")
            let cell = try XCTUnwrap(view.cellDimension)
            let point = view.convert(NSPoint(x: cell.width * 4, y: frame.maxY - cell.height / 2), to: nil)
            view.pointerLocationInTopmostWindow = { _ in point }
            view.refreshPointer()
            waitForCondition { hand() }
        } else {
            // A detached view has no pointer location for a deferred refresh.
            XCTAssertNil(view.window)
            XCTAssertTrue(hand())
        }

        XCTAssertTrue(view.pointerShowsHand(overLink: "https://example.test", isExplicit: false))
        controller.sendUserInput([0x0a])
        waitForCondition { cwd() == "second" }
        XCTAssertFalse(hand())

        // Keep the simulated pointer off the link while the shell moves.
        // A pending refresh must see that the pointer already left.
        let overLink = view.pointerLocationInTopmostWindow
        view.pointerLocationInTopmostWindow = { _ in nil }
        _ = view.pointerCursor(at: NSPoint(x: -1, y: -1), modifiers: [])
        controller.sendUserInput([0x0a])
        waitForCondition { cwd() == "first" }
        view.pointerLocationInTopmostWindow = overLink
        if inWindow {
            waitForCondition { hand() }
        } else {
            XCTAssertTrue(hand())
        }
    }

    func testDeferredApprovalOnlyReachesTheCurrentDelegate() {
        let controller = TerminalProcessController()
        let view = controller.view
        var received: [String] = []
        controller.onOpenLink = { received.append($0) }
        for detach in [false, true] {
            var confirmed = false
            view.activateLink("ssh://example.test", params: [:], isExplicit: true, presentAlert: { alert, _, complete in
                XCTAssertEqual(alert.messageText, "Open link from terminal output?")
                if detach { view.terminalDelegate = nil }
                complete(.alertSecondButtonReturn)
                confirmed = true
            }, open: { _ in XCTFail("Unexpected system open") })
            waitForCondition { confirmed }
            XCTAssertEqual(received, ["ssh://example.test"])
        }
        withExtendedLifetime(controller) {}
    }

    func testProviderTracksLiveShellCwdThenClearsOnExitAndRestart() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let first = root.appendingPathComponent("first")
        let second = root.appendingPathComponent("second")
        try FileManager.default.createDirectory(at: first, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: second, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        // Identical basenames must resolve in the current shell directory,
        // never an OSC 7/UI cache or the assistant/application's working folder.
        try Data("first".utf8).write(to: first.appendingPathComponent("same.txt"))
        try Data("second".utf8).write(to: second.appendingPathComponent("same.txt"))
        let controller = TerminalProcessController(shellPath: "/bin/sh")
        let view = controller.view
        var opened: [String] = []
        var blockedAlerts = 0
        controller.onOpenLink = { opened.append($0) }
        let activate = {
            view.activateLink("same.txt", params: [:], isExplicit: false, presentAlert: { alert, _, completion in
                XCTAssertEqual(alert.messageText, "Link blocked")
                blockedAlerts += 1
                completion(.alertFirstButtonReturn)
            }, open: { _ in
                XCTFail("The Shade delegate must capture the checked URL without launching an application")
            })
        }
        defer { view.process.terminate() }
        let activityView = try XCTUnwrap(view as? ActivityTerminalView)
        let provider = { activityView.trustedLinkDirectory() }
        XCTAssertNil(controller.foregroundProcessGroup)
        XCTAssertNil(provider())
        let environment = ["PATH=/usr/bin:/bin", "HOME=\(root.path)", "ENV=/dev/null",
                           "BASH_ENV=/dev/null", "TERM=xterm-256color"]
        view.startProcess(executable: "/bin/sh", args: ["-i"], environment: environment, currentDirectory: first.path)
        let firstPath = first.resolvingSymlinksInPath().path
        let secondPath = second.resolvingSymlinksInPath().path
        // Darwin may report /private/var while Foundation uses its /var alias.
        // Normalize comparisons only; the provider must return the kernel path.
        let comparablePath = { provider().map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path } }
        waitForCondition { comparablePath() == firstPath }
        XCTAssertEqual(comparablePath(), firstPath)
        XCTAssertEqual(controller.foregroundProcessGroup, controller.shellPid)
        waitForCondition { view.pointerShowsHand(overLink: "same.txt", isExplicit: false) }
        XCTAssertFalse(view.pointerShowsHand(overLink: "same.txt", isExplicit: true))
        activate()
        XCTAssertEqual(opened.compactMap { URL(string: $0)?.resolvingSymlinksInPath().path },
                       [first.appendingPathComponent("same.txt").resolvingSymlinksInPath().path])
        XCTAssertEqual(blockedAlerts, 0)
        controller.sendUserInput(Array("cd '\(second.path)'\n".utf8))
        waitForCondition { comparablePath() == secondPath }
        XCTAssertEqual(comparablePath(), secondPath)
        let base = try XCTUnwrap(provider())
        XCTAssertEqual(try String(contentsOfFile: base + "/same.txt", encoding: .utf8), "second")
        activate()
        XCTAssertEqual(opened.compactMap { URL(string: $0)?.resolvingSymlinksInPath().path },
                       [first.appendingPathComponent("same.txt").resolvingSymlinksInPath().path,
                        second.appendingPathComponent("same.txt").resolvingSymlinksInPath().path])
        XCTAssertEqual(blockedAlerts, 0)
        controller.sendUserInput(Array("exit\n".utf8))
        waitForCondition { !controller.isRunning && !view.process.windingDown }
        XCTAssertNil(controller.foregroundProcessGroup)
        XCTAssertNil(provider())
        activate()
        waitForCondition { blockedAlerts == 1 }
        XCTAssertEqual(opened.count, 2)
        view.startProcess(executable: "/bin/sh", args: ["-i"], environment: environment, currentDirectory: first.path)
        waitForCondition { comparablePath() == firstPath }
        XCTAssertEqual(comparablePath(), firstPath)
        activate()
        XCTAssertEqual(opened.count, 3)
        XCTAssertEqual(opened.first, opened.last)
    }

    func testOnlyDetectedLinksCanUseTheLiveDirectory() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let safe = root.appendingPathComponent("same.txt")
        try Data("text".utf8).write(to: safe)
        try Data("text".utf8).write(to: root.appendingPathComponent("unsafe.command"))
        let controller = TerminalProcessController(shellPath: "/bin/sh")
        let view = try XCTUnwrap(controller.view as? ActivityTerminalView)
        var opened: [String] = []
        var alerts: [String] = []
        controller.onOpenLink = { opened.append($0) }
        func activate(_ link: String, explicit: Bool = false) {
            view.activateLink(link, params: [:], isExplicit: explicit, presentAlert: { alert, _, complete in
                alerts.append(alert.messageText)
                complete(.alertFirstButtonReturn)
            }, open: { _ in XCTFail("Unexpected system open") })
        }
        // No shell yet. Even an existing file in the application's working
        // directory and an absolute detected path must fail closed.
        activate("Package.swift")
        activate(safe.path)
        waitForCondition { alerts.count == 2 }
        XCTAssertTrue(opened.isEmpty)

        view.startProcess(executable: "/bin/sh", args: ["-i"],
                          environment: ["PATH=/usr/bin:/bin", "HOME=\(root.path)", "ENV=/dev/null",
                                        "BASH_ENV=/dev/null", "TERM=xterm-256color"],
                          currentDirectory: root.path)
        defer { view.process.terminate() }
        waitForCondition { view.trustedLinkDirectory() != nil }
        activate("same.txt:12:4")
        activate("same.txt", explicit: true)
        activate("unsafe.command")
        waitForCondition { alerts.count == 4 }
        XCTAssertEqual(alerts, Array(repeating: "Link blocked", count: 4))
        let checked = safe.resolvingSymlinksInPath().absoluteString
        XCTAssertEqual(opened, [checked])
        activate(safe.absoluteString, explicit: true)
        XCTAssertEqual(opened, [checked, checked])

        view.linkShellState = { XCTFail("No PTY fallback expected"); return nil }
        view.feed(text: "\u{1b}]7;file://remote.invalid\(root.path)\u{07}")
        activate("same.txt")
        waitForCondition { alerts.count == 5 }
        XCTAssertEqual(alerts.last, "Link blocked")
        view.feed(text: "\u{1b}]7;file://localhost\(root.path)\u{07}")
        activate("same.txt")
        XCTAssertEqual(opened, [checked, checked, checked])
        activate("https://example.test")
        XCTAssertEqual(opened.last, "https://example.test")
        activate("ssh://example.test", explicit: true)
        waitForCondition { alerts.count == 6 }
        XCTAssertEqual(alerts.last, "Open link from terminal output?")
        XCTAssertEqual(opened.count, 4)
    }
}
