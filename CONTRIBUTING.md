# Contributing to Shade

Thanks for the interest. Shade is a small focused tool — contributions that
make it more reliable, more native to macOS, or close gaps from Guake /
Yakuake / iTerm2 are very welcome.

## Setup

Requirements:

- Deployment target: macOS 13 or later
- Development host: a macOS version supported by the selected Xcode (Xcode
  26 requires macOS 15.6+; CI runs Xcode 26.3 on macOS 15)
- Xcode 26+ (Swift 6.2+ toolchain); newer Xcode releases can require newer macOS

```sh
git clone <fork-url>
cd shade
make            # → build/Shade.app
make run        # build + launch
```

The project uses Swift Package Manager — there is no `.xcodeproj`. You can
open `Package.swift` directly in Xcode if you prefer the IDE.
See [App packaging](docs/app-bundling.md) for the signed app's resource layout
and the `make test-build` packaging checks.

## Development workflow

A lightweight pipeline for landing a feature. Scale it to the change — small,
obvious fixes can skip straight to the implementation step.

1. **Plan (non-trivial features).** Sketch the design before coding: which files
   change, whether it needs a new SwiftTerm fork API, the edge cases and
   risks. The [ROADMAP](ROADMAP.md) tags items S / M / L; M and L are worth a
   plan, S usually isn't.
2. **Implement.** Work on a feature branch, one logical change per commit. Keep
   `swift test --build-system native` and
   `swift test --build-system native -c release` green as you go.
3. **Review & fix.** Re-read the diff critically before merging — correctness
   first, then simplification. Give extra scrutiny to anything touching the PTY,
   concurrency (`@MainActor` boundaries), or AppKit lifecycle, then apply the
   fixes.
4. **Verify.** Run the automated checks (debug and release
   `swift test --build-system native` plus `make test-build`, all enforced by
   CI) and exercise the new behavior in a real `Shade.app` — focused
   view tests do not replace end-to-end keyboard, mouse and focus checks.
5. **Update docs.** Keep documentation in step with the change: the
   [README](README.md) (feature list, Architecture tree, shortcut tables),
   `CHANGELOG.md` under `[Unreleased]`, any matching [ROADMAP](ROADMAP.md) entry,
   and the `integrations/` snippets if they're affected.
6. **Merge.** Open a PR — see [Before you open a PR](#before-you-open-a-pr) for
   the pre-merge checklist — and land one logical change at a time. Releases are
   cut from the accumulated `[Unreleased]` entries.

## Before you open a PR

- `swift test --build-system native` passes (CI runs this on every push).
- `swift test --build-system native -c release` passes, and the release build
  introduces no new warnings. CI runs both configurations with the native
  SwiftPM build system, as `make` does.
- `make test-build` produces and verifies a signed, self-contained `Shade.app`.
- New behavior is exercised manually — describe what you tested in the PR
  description (we don't have an end-to-end UI test suite yet).
- One logical change per PR. Refactors that mix with feature work are hard
  to review; please split them.

## Cutting a release (maintainers)

1. Move the accumulated `[Unreleased]` notes into a dated version section and
   update the comparison links at the bottom of `CHANGELOG.md`.
2. Run debug and release `swift test --build-system native` and
   `make test-build`, then manually exercise the built
   `build/Shade.app`.
3. Commit the release state, tag it as `vX.Y.Z`, and push both `main` and the
   tag. The tag workflow builds `Shade.dmg` and creates a **draft** GitHub
   Release; it does not publish the release automatically.
4. Inspect the draft and its attached DMG. Until Developer ID signing and
   notarization are configured, keep the draft unpublished: the README
   documents source builds as the only installation method. Once signing is
   resolved, publish the draft manually, confirm that `/releases/latest`
   resolves to the new version and restore download instructions in the README.

## Coding style

- Follow [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/)
  and match the surrounding code's style.
- Default to writing no comments. Add them only when the *why* is non-obvious
  (a hidden constraint, an Apple-API quirk, a workaround for a specific bug).
- `@MainActor` everywhere AppKit / SwiftUI is touched. Concurrency boundaries
  use `nonisolated` + `MainActor.assumeIsolated` (see existing examples).
- Components report events to the object that owns them through `on…`
  closure callbacks that the owner installs (for example `TerminalSession` →
  `TerminalsController`). An `on…` slot has exactly one consumer; an event that
  several objects may follow uses an owner-scoped registration instead, such as
  `TerminalsController.observeTabs(by:)`, which `TabsObservable` uses and which
  drops an observer once its owner is released. `NotificationCenter` is
  reserved for `ConfigurationStore`'s announcements, posted with the store as
  the object and observed by that object, and for system notifications.
- Scalar user-facing settings extend the `Preferences` value model and get a
  control on the appropriate settings page. Runtime persistence goes through
  `ConfigurationStore` / `PreferencesStoring`; `PreferencesStore` remains the
  local-defaults backend. Components receive preferences from their creator
  (`PreferencesProviding` or a `Preferences` value) instead of reading
  `ConfigurationStore.shared` themselves. Update the portable document version/migration when
  changing its schema; see [Configuration storage](docs/configuration-storage.md).
  Structured collections such as SSH profiles retain their own model and codec.
- Pure logic (parsers, models, command construction, settings documents)
  belongs in the `ShadeCore` library target, which must not import AppKit,
  SwiftUI, Cocoa, Carbon, UIKit, SwiftTerm or KeyboardShortcuts — in any import
  form; `ShadeCoreBoundaryTests` enforces this. Only declarations the app uses
  are `public`; helpers used inside ShadeCore or by tests stay `internal`
  (tests use `@testable import ShadeCore`). AppKit projections of core models
  (for example `Preferences+AppKit.swift`) stay in the app target. Add a test
  in `Tests/ShadeTests/` alongside the change.

## Reporting bugs

Use the *Bug report* template. Open **Diagnostics…** from Shade's menu-bar
menu, click **Copy**, and paste the complete report whenever the app can launch.
It includes the app build, macOS version and chip, screen layout, hotkey and
active-terminal context. Also include:

- Active keyboard layout(s) — several past bugs have been layout-specific
- Steps to reproduce
- Manual environment details if Shade cannot launch far enough to open Diagnostics

## Licensing

Shade is MIT licensed. By contributing, you agree to release your changes
under the same license.
