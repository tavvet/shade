// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Shade",
    platforms: [.macOS(.v13)],
    dependencies: [
        // SwiftTerm v1.99.6 with Shade's four feature patches.
        // Preserved by shade-pin-2026-12-11. See docs/swiftterm-fork-migration.md.
        .package(url: "https://github.com/tavvet/SwiftTerm", revision: "1474acea5c4a29cd1d934fe6662820918feb4276"),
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
