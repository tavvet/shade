import CryptoKit
import Foundation

// Native SwiftPM accessors look beside the app and in the build directory.
// The app stores its resource bundles in Contents/Resources.
let arguments = CommandLine.arguments
let mode = arguments.dropFirst(3).first
guard arguments.count == 3 ||
        (arguments.count == 4 && (mode == "--verify-generated" || mode == "--command-line-tools")) else {
    fail("Usage: prepare-build-overlay.swift <bin-path> <output-directory> [--verify-generated | --command-line-tools]")
}

let productsPath = arguments[1]
let output = URL(fileURLWithPath: arguments[2]).standardizedFileURL
let modules = ["KeyboardShortcuts"]

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(EXIT_FAILURE)
}

func moduleBuildPath(for module: String) -> String {
    // Preserve SwiftPM's exact spelling of the compiler input path.
    productsPath + "/\(module).build"
}

func generatedAccessorPath(for module: String) -> String {
    moduleBuildPath(for: module) + "/DerivedSources/resource_bundle_accessor.swift"
}

if mode == "--verify-generated" {
    // Fail packaging if a SwiftPM update moves/renames an accessor and our VFS
    // mapping no longer covers the source the compiler actually receives.
    for module in modules {
        let original = URL(fileURLWithPath: generatedAccessorPath(for: module))
        let source = try String(contentsOf: original, encoding: .utf8)
        guard source.contains("\(module)_\(module).bundle"), source.contains("module: Bundle") else {
            fail("Unexpected generated resource accessor for \(module)")
        }
    }
    exit(EXIT_SUCCESS)
}

struct OverlaySource {
    let originalPath: String
    let fileName: String
    let contents: String
}

var sources = modules.map { module in
    let contents = """
    import Foundation

    extension Foundation.Bundle {
        static nonisolated let module: Bundle = {
            let name = "\(module)_\(module).bundle"
            for directory in [Bundle.main.resourceURL, Bundle.main.bundleURL] {
                if let url = directory?.appendingPathComponent(name),
                   let bundle = Bundle(url: url) {
                    return bundle
                }
            }
            Swift.fatalError("Missing packaged resource bundle: \\(name)")
        }()
    }
    """
    return OverlaySource(originalPath: generatedAccessorPath(for: module),
                         fileName: "\(module).swift", contents: contents)
}

if mode == "--command-line-tools" {
    // Planning writes the compiler's output file map with the actual input
    // paths, including packages resolved through edits or mirrors.
    let mapPath = moduleBuildPath(for: "KeyboardShortcuts") + "/output-file-map.json"
    let outputFileMap: [String: [String: String]]
    do {
        let data = try Data(contentsOf: URL(fileURLWithPath: mapPath))
        outputFileMap = try JSONDecoder().decode([String: [String: String]].self, from: data)
    } catch {
        fail("Cannot read SwiftPM output file map at \(mapPath): \(error.localizedDescription)")
    }

    func sourcePath(named name: String) -> String {
        guard let path = outputFileMap.keys.first(where: { $0.hasPrefix("/") && $0.hasSuffix("/" + name) }) else {
            fail("Missing KeyboardShortcuts source \(name) in \(mapPath)")
        }
        return path
    }

    // KeyboardShortcuts 2.4.0 has IDE-only previews in Recorder.swift.
    let recorderPath = sourcePath(named: "Recorder.swift")
    let recorder = try String(contentsOfFile: recorderPath, encoding: .utf8)
    let withoutPreviews = recorder.replacingOccurrences(
        of: #"(?m)^#Preview \{\n(?:[ \t][^\n]*\n)+\}\n"#, with: "", options: .regularExpression
    )
    guard withoutPreviews.range(of: #"(?m)^[ \t]*#Preview\b"#, options: .regularExpression) == nil else {
        fail("Unsupported #Preview declaration in KeyboardShortcuts/Recorder.swift")
    }
    if withoutPreviews != recorder {
        sources.append(OverlaySource(originalPath: recorderPath,
                                     fileName: "Recorder.swift", contents: withoutPreviews))
    }

    // Select the public State property wrapper explicitly on newer SDKs.
    let modifiersPath = sourcePath(named: "ViewModifiers.swift")
    let modifiers = try String(contentsOfFile: modifiersPath, encoding: .utf8)
    var withPropertyWrappers = modifiers.replacingOccurrences(
        of: #"(?m)^([ \t]*)@State\b"#, with: "$1@SwiftUIState", options: .regularExpression
    )
    if withPropertyWrappers != modifiers {
        guard let swiftUIImport = withPropertyWrappers.range(
            of: #"(?m)^import SwiftUI\n"#, options: .regularExpression
        ) else {
            fail("Missing SwiftUI import in KeyboardShortcuts/ViewModifiers.swift")
        }
        withPropertyWrappers.insert(
            contentsOf: "\nprivate typealias SwiftUIState<Value> = SwiftUI.State<Value>\n",
            at: swiftUIImport.upperBound
        )
        sources.append(OverlaySource(originalPath: modifiersPath,
                                     fileName: "ViewModifiers.swift", contents: withPropertyWrappers))
    }
}

// Changing an input path, replacement or generator changes the compiler
// argument so SwiftPM rebuilds objects compiled with an older overlay.
let generator = try Data(contentsOf: URL(fileURLWithPath: arguments[0]))
let inputs = sources.flatMap { [$0.originalPath, $0.contents] }.joined(separator: "\0")
let fingerprint = SHA256.hash(data: generator + Data(inputs.utf8))
    .map { String(format: "%02x", $0) }.joined()
let directory = output.appendingPathComponent(fingerprint)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

func writeIfChanged(_ data: Data, to url: URL) throws {
    if (try? Data(contentsOf: url)) != data {
        try data.write(to: url, options: .atomic)
    }
}

var roots: [[String: String]] = []
for source in sources {
    let replacement = directory.appendingPathComponent(source.fileName)
    try writeIfChanged(Data(source.contents.utf8), to: replacement)
    roots.append([
        "type": "file",
        "name": source.originalPath,
        "external-contents": replacement.path,
    ])
}
let overlay = directory.appendingPathComponent("overlay.json")
try writeIfChanged(
    JSONSerialization.data(withJSONObject: ["version": 0, "use-external-names": false, "roots": roots],
                           options: [.sortedKeys]),
    to: overlay
)
print(overlay.path)
