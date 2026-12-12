import AppKit
import SwiftTerm
import ShadeCore

/// Handles resize and bell actions around SwiftTerm's local process delegate.
@MainActor
final class TerminalDelegateProxy: NSObject, TerminalViewDelegate {
    weak var forward: TerminalViewDelegate?
    var onSizeChanged: ((Int) -> Void)?
    /// Return true when Shade handled the bell and the default audible bell
    /// should be suppressed.
    var onBell: (() -> Bool)?

    init(forward: TerminalViewDelegate?) {
        self.forward = forward
    }

    func requestOpenLink(source: TerminalView, request: TerminalLinkRequest) {
        forward?.requestOpenLink(source: source, request: request)
    }

    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
        // Observe every reflow, even before a shell is running (the forwarded
        // LocalProcessTerminalView delegate suppresses those notifications).
        let columns = source.terminalDimensions.cols
        onSizeChanged?(columns)
        forward?.sizeChanged(source: source, newCols: newCols, newRows: newRows)
    }

    func setTerminalTitle(source: TerminalView, title: String) {
        forward?.setTerminalTitle(source: source, title: title)
    }

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {
        forward?.hostCurrentDirectoryUpdate(source: source, directory: directory)
    }

    func send(source: TerminalView, data: ArraySlice<UInt8>) {
        forward?.send(source: source, data: data)
    }

    func scrolled(source: TerminalView, position: Double) {
        forward?.scrolled(source: source, position: position)
    }

    func bell(source: TerminalView) {
        if onBell?() != true {
            forward?.bell(source: source)
        }
    }

    func clipboardCopy(source: TerminalView, content: Data) {
        forward?.clipboardCopy(source: source, content: content)
    }

    func iTermContent(source: TerminalView, content: ArraySlice<UInt8>) {
        forward?.iTermContent(source: source, content: content)
    }

    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {
        forward?.rangeChanged(source: source, startY: startY, endY: endY)
    }
}

/// Observes copied parser events and output activity, including hidden tabs.
@MainActor
final class ActivityTerminalView: LocalProcessTerminalView {
    var onData: (() -> Void)?
    var onUserInput: (() -> Void)?
    var onOSC133: ((TerminalOscEvent) -> Void)?
    var onCheckedLink: ((String) -> Void)?
    var linkShellState: () -> TrustedLinkDirectory.State? = { nil }
    private var oscObservation: TerminalOscObservation?

    // SwiftTerm's resolver is also used for explicit OSC 8 previews. Only
    // a detected link may acquire a local file URL from the PTY directory.
    private enum DetectedLink {
        case click(String), hover(String)
    }
    private var detectedLink: DetectedLink?
    private var hoverLookup: (link: String, task: Task<Void, Never>?)?
    private var hoverRefresh: (link: String, directory: String)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureObservations()
    }

    override init(frame: CGRect, font: NSFont? = nil, options: TerminalOptions) {
        super.init(frame: frame, font: font, options: options)
        configureObservations()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureObservations()
    }

    private func configureObservations() {
        // Output chunks arriving before the main actor runs share one call;
        // the activity dot only needs to know that output happened.
        let activity = CoalescedMainSignal { [weak self] in
            self?.clearLinkHover()
            self?.onData?()
        }
        let reportOSC: @MainActor @Sendable (TerminalOscEvent) -> Void = { [weak self] event in
            self?.onOSC133?(event)
        }
        setProcessOutputHandler {
            activity.signal()
        }
        // OSC events keep one call each: their order and payloads matter.
        oscObservation = observeOscEvents(codes: [133]) { event in
            DispatchQueue.main.async { reportOSC(event) }
        }
    }

    override func requestOpenLink(source: TerminalView, request: TerminalLinkRequest) {
        let previous = detectedLink
        detectedLink = request.isExplicit ? nil : .click(request.link)
        defer { detectedLink = previous }
        super.requestOpenLink(source: source, request: request)
    }

    // LocalProcessTerminalView delivers the approved, absolute URL here,
    // including after confirmation. Never open the raw request directly.
    override func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {
        onCheckedLink?(link)
    }

    override func pointerShowsHand(overLink link: String, isExplicit: Bool) -> Bool {
        if let lookup = hoverLookup, isExplicit || lookup.link != link {
            lookup.task?.cancel()
            hoverLookup = nil
        }
        let previous = detectedLink
        detectedLink = isExplicit ? nil : .hover(link)
        defer { detectedLink = previous }
        return super.pointerShowsHand(overLink: link, isExplicit: isExplicit)
    }

    override func resolveLocalLink(_ link: String, shellDirectory: URL?) -> TerminalLocalLinkResolution {
        // SwiftTerm filters remote OSC 7, URLs and unsafe characters before
        // calling us. Keep its own resolution when a local OSC 7 is present.
        guard resolvesLinksAgainstShellDirectory, shellDirectory == nil else { return .useDefault }
        let directory: String?
        switch detectedLink {
        case .click(let text) where text == link:
            directory = trustedLinkDirectory()
        case .hover(let text) where text == link:
            directory = hoverDirectory(for: link)
        default:
            return .blocked
        }
        guard let directory, let url = TerminalLinkOpener.localFile(link, in: directory) else {
            return .blocked
        }
        return .file(url)
    }

    func trustedLinkDirectory() -> String? {
        TrustedLinkDirectory.read(state: linkShellState)
    }

    // SwiftTerm caches the pointer decision until the pointer leaves the
    // link. Each new resolver call starts a fresh lookup, even for the same
    // text after a silent cd. Only the synchronous refresh uses its result.
    private func hoverDirectory(for link: String) -> String? {
        if let refresh = hoverRefresh, refresh.link == link { return refresh.directory }
        hoverLookup?.task?.cancel()
        hoverLookup = (link, nil)
        // A detached view has no AppKit pointer to refresh. Answer a direct
        // query now, so a delayed result cannot recreate a hover that ended.
        guard window != nil else { return trustedLinkDirectory() }
        guard let before = linkShellState() else { return nil }
        hoverLookup?.task = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let directory = await Task.detached {
                TrustedLinkDirectory.read(state: { before })
            }.value
            guard !Task.isCancelled, let self, linkShellState() == before,
                  let directory else { return }
            hoverRefresh = (link, directory)
            defer { hoverRefresh = nil }
            invalidateLocalLinkResolution()
        }
        return nil
    }

    func clearLinkHover() {
        guard let lookup = hoverLookup else { return }
        lookup.task?.cancel()
        hoverLookup = nil
        invalidateLocalLinkResolution()
    }

    override func paste(_ sender: Any) {
        onUserInput?()
        super.paste(sender)
    }

    func sendUserInput(_ bytes: [UInt8]) {
        onUserInput?()
        send(bytes)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        clearLinkHover()
        registerForDraggedTypes([.fileURL])
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: nil) ? .copy : []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
              !urls.isEmpty else { return false }
        let text = urls.map { Self.shellQuoted($0.path) }.joined(separator: " ") + " "
        sendUserInput(Array(text.utf8))
        return true
    }

    /// POSIX single-quote a path so spaces and shell metacharacters survive intact.
    nonisolated static func shellQuoted(_ path: String) -> String {
        "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
