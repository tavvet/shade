// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Shade",
    platforms: [.macOS(.v13)],
    dependencies: [
        // SwiftTerm v1.99.4 with Shade's feature and compatibility patches.
        // Preserved by shade-pin-2026-11-30-r2. See docs/swiftterm-fork-migration.md.
        .package(url: "https://github.com/tavvet/SwiftTerm", revision: "970e9cb535ecec4d99f5bd8124cbebbd16f4adfc"),
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.4.0"),
    ],
    targets: [
        // UI-free logic: models, parsers, process/SSH command construction and
        // settings documents. It has no SwiftTerm or KeyboardShortcuts
        // dependency; ShadeCoreBoundaryTests keeps out AppKit, SwiftUI and
        // other UI frameworks.
        .target(
            name: "ShadeCore",
            path: "Sources/ShadeCore"
        ),
        .executableTarget(
            name: "Shade",
            dependencies: [
                "ShadeCore",
                .product(name: "SwiftTerm", package: "SwiftTerm"),
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
            ],
            path: "Sources/Shade"
        ),
        .testTarget(
            name: "ShadeTests",
            dependencies: ["Shade", "ShadeCore"],
            path: "Tests/ShadeTests"
        ),
    ]
)
