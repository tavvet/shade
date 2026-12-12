import AppKit

/// Path resolution runs before SwiftTerm's file checks. Only an approved
/// absolute URL can reach the system action below.
enum TerminalLinkOpener {
    enum Target: Equatable {
        case reveal(URL)
        case open(URL)
    }

    static func localFile(
        _ link: String, in directory: String,
        fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
    ) -> URL? {
        guard directory.hasPrefix("/"), !directory.utf8.contains(0), !link.isEmpty else { return nil }
        let expanded = (link as NSString).expandingTildeInPath
        let path = expanded.hasPrefix("/") ? expanded : (directory as NSString).appendingPathComponent(expanded)
        // Match SwiftTerm's OSC 7 behavior. A literal filename ending in
        // digits takes precedence over the :line and :line:column forms.
        if fileExists(path) { return URL(fileURLWithPath: path) }
        guard let suffix = path.range(of: #":[0-9]+(?::[0-9]+)?$"#, options: .regularExpression) else {
            return nil
        }
        let file = String(path[..<suffix.lowerBound])
        return fileExists(file) ? URL(fileURLWithPath: file) : nil
    }

    static func resolve(_ checkedLink: String) -> Target? {
        guard let url = URL(string: checkedLink), url.scheme != nil else { return nil }
        return url.isFileURL ? .reveal(url) : .open(url)
    }

    @MainActor
    static func open(_ checkedLink: String) {
        guard let target = resolve(checkedLink) else { return }
        switch target {
        case .reveal(let url):
            NSWorkspace.shared.activateFileViewerSelecting([url])
        case .open(let url):
            NSWorkspace.shared.open(url)
        }
    }
}
