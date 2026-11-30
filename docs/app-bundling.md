# App packaging

`make build` uses native SwiftPM and wraps its executable in a macOS app.
`make verify-bundle` checks the signature, release metadata, license notices
and runtime resource access. `make test-build` also checks failure propagation
and runs the resource smoke check with the developer's `.build` tree hidden.

## SwiftPM resources

The native SwiftPM-generated `Bundle.module` accessor searches beside the
main bundle, then falls back to an absolute path on the build machine. That
layout works for command-line executables, but a signed macOS app must store
resources in `Contents/Resources`. Putting bundles at the app root, including
symlinks, fails code signing with “unsealed contents present in the bundle root”.

For app builds, `scripts/prepare-build-overlay.swift` creates a compiler
VFS overlay for KeyboardShortcuts' generated accessor.
The replacements look in `Bundle.main.resourceURL` first, then beside the
executable for command-line use. The generator stores replacement files
under the ignored `build/overlays` directory. A content hash in the path
invalidates cached compilation results when a replacement changes.

When `xcode-select` selects standalone Command Line Tools, `make build` resolves
the dependencies and adds two KeyboardShortcuts source files to the same
overlay. The compiler sees the recorder without its IDE previews and uses
SwiftUI's `State` property wrapper for shortcut modifiers. Shade also uses
the public property wrapper for its view state. The full Xcode build uses
the resource accessor overlay.

Direct `swift test` and `swift build` use SwiftPM's standard accessors.
The Makefile copies the KeyboardShortcuts resource bundle into
`Contents/Resources` before signing. SwiftTerm embeds its Metal shader source
in Swift code.

App builds and CI explicitly use native SwiftPM so they share the tested
resource-accessor layout and host-architecture build behavior. `SWIFT_BUILD_FLAGS`
defaults to `--build-system native` and can also supply an isolated scratch path.

## Verification

The packaged executable supports a build-only `--verify-resource-bundles`
smoke check. It resolves a localized KeyboardShortcuts key name through the
library's real accessor. It exits
before creating the application, terminals, hotkeys, menus or preferences.

`make test-build` runs this check with `.build` inaccessible, then injects
copy, metadata and signing failures into the actual packaging recipe. It also
checks that missing resources and a removed signature are rejected. All
destructive fixtures are created in, and removed from, a temporary directory.
