# SwiftTerm fork maintenance

## Current state

Shade uses upstream `v1.99.6` (`2ac12e98beadedc67cd56e622285a38f369075b8`)
with four approved patches. `Package.swift` and `Package.resolved` pin the
fork's [revision `583ec88ae690e0b94c7109fed1914f493ff14716`](https://github.com/tavvet/SwiftTerm/commit/583ec88ae690e0b94c7109fed1914f493ff14716)
on `main`.

| Commits | Patch |
|---|---|
| `4d4f843` | Atomic keyboard selection, including active rectangular selections and pending wrap |
| `a76af32` | Local clear that preserves input and parser state |
| `a4f0976`, `583ec88a` | Copied parser-time OSC geometry and timestamps, with generation tracking for row number changes |
| `1474ace` | Link cell-background tint |

Shade 0.1.29 pinned `1474acea5c4a29cd1d934fe6662820918feb4276` on
`shade/update-1.99.6`, preserved by tag `shade-pin-2026-12-11`.
The earlier v1.99.4 pin was `99adeba7e11fb6d47da2cf181a1b06fc4e50176d` on
`shade/update-1.99.4-r3`. Both macOS view extensions now exclude Embedded
builds, where SwiftTerm omits TerminalView. Upstream fixed the Powerline build
in [#876](https://github.com/migueldeicaza/SwiftTerm/pull/876) and added a
host link resolver in [#856](https://github.com/migueldeicaza/SwiftTerm/pull/856).
See the [1.99.3 migration audit](swiftterm-1.99.3-update.md)
for the trusted-directory and compiler compatibility work, and the
[1.99.1 migration audit](swiftterm-1.99.1-update.md) for the original feature patches.

Shade uses copied content and input snapshots, `observeOscEvents(codes:)`,
`setProcessOutputHandler`, and the fork's commands that take the terminal lock.
Shell integration, prompt history, command timing, notifications, preferences
and shortcut routing are implemented in Shade. SwiftTerm checks the link
and gives the delegate its absolute URL. Shade reveals approved local file
targets in Finder and opens other approved URLs through the system handler.
Shade uses `duplicatePrimaryDescriptor()` for foreground process group queries
and closes each descriptor after the query.

For detected paths, a local OSC 7 directory takes precedence and a remote
host blocks local resolution. Without a usable directory, Shade verifies the
foreground shell and reads its working directory on each click. Hover checks
run separately and cannot authorize a click. Explicit OSC 8 targets never
acquire a file URL from the fallback. SwiftTerm checks the resulting file,
including symlinks, before Shade receives the approved URL.

### OSC 133 marks and scrollback

During normal scrolling, SwiftTerm keeps absolute row numbers stable. Shade
drops marks as their rows leave the retained history.

Erasing saved lines with `CSI 3 J` resets `linesTop` to zero. Shrinking
the history with `changeScrollback(_:)` or `changeHistorySize(_:)` can
remove rows without advancing `linesTop`. Both operations can renumber
the remaining rows, so SwiftTerm increments `geometryGeneration` only
when they actually remove lines.

Shade's `TerminalPromptHistory` discards marks from earlier generations and
ignores stale coordinates in delayed OSC events. It still uses the event
timestamps to measure command duration. New marks support prompt navigation
and copying output from subsequent commands.

## Patch inventory

| Patch | Current owner | Decision |
|---|---|---|
| Link underline color | Shade and upstream | Set `linkUnderlineColor` through the public API |
| Link cell-background tint | SwiftTerm fork | Blend 35% into the existing cell background in each render path. Hover ranges and cell rendering are internal |
| Trusted local link cwd | Shade + upstream | Use `resolveLocalLink(_:shellDirectory:)` and the checked URL callback on `LocalProcessTerminalView` |
| Atomic keyboard selection | SwiftTerm fork | Read the live cursor, step through the buffer and update the selection under one lock. `setSelectionRange` takes coordinates the caller already computed |
| Local clear preserving input and parser state | SwiftTerm fork | Clear visible rows above the input. `clearScrollback` clears history and a locally fed escape can interrupt PTY parsing |
| Parser-time OSC geometry and generation | SwiftTerm fork | Capture the buffer, coordinates, generation and time before later bytes can change them. The upstream command-output query can select a running command's output |
| Swift 6.2 Powerline compilation | Upstream | Fixed in #876 |
| OSC parsing and PTY chunk splitting | Upstream | **Drop Shade parser** — passive copied OSC observation preserves built-in handling |
| Prompt history and output extraction | Shade | **Keep** — copied bounded snapshots and parser-time events are sufficient |
| Read-only cut | Shade + upstream public API | **Keep** — `getSelection()` and `selectNone()` remain public |
| Metal warning cleanup | Upstream unchanged | **Dropped** — cosmetic warnings do not justify a fork patch |
| CoreGraphics dirty-region fix | Upstream | **Dropped** — merged as SwiftTerm #582 |
| Wheel → xterm button 4/5 | Upstream | **Dropped** — upstream implementation is a strict superset |

## Patch policy

Treat every SwiftTerm modification as a last resort:

1. First test whether the behavior can be implemented in Shade through public
   API, configuration, delegates, subclassing or composition.
2. A fork patch is acceptable only when the feature cannot be implemented
   correctly at the app layer.
3. Get explicit user approval for each new or changed SwiftTerm patch.
4. Keep each accepted patch as one focused commit with focused tests.
5. Do not mix warning cleanup, formatting or unrelated upstream fixes into the
   fork delta.

The audit documents why each retained command or render hook cannot be
implemented correctly through the new public view API. No mutable terminal
reference or escaping locked closure is exposed by these patches. Shade uses
CoreGraphics; enabling Metal still requires a separate visual audit.

## Upstream sync procedure

1. Fetch and intentionally choose a tagged upstream release or `upstream/main`.
2. Re-audit every remaining patch against new public APIs. Drop anything that
   upstream implemented or Shade can now own; obtain approval for specific
   new or changed fork patches.
3. Keep each patch in a focused commit and run the complete SwiftTerm test suite.
4. Publish the candidate fork branch and tag it as `shade-pin-YYYY-MM-DD`.
5. Update the revision in Shade's `Package.swift`, then run
   `swift package resolve` so `Package.resolved` records the same SHA.
6. Remove editable dependency overrides, run Shade's complete test suite and
   release packaging checks against the published revision.

Never commit a remote revision before it has been pushed: an editable local
dependency can hide a broken pin.

## Verification checklist

For each pin update, run the complete SwiftTerm suite, Shade's
`swift test --build-system native` and `swift test --build-system native -c release`
from a fresh checkout of the published pin, and
`make test-build` for the release bundle, signature, resources and packaging
fixtures. The Kitty `Ctrl+/` test failed with the RussianWin input source on
both the `v1.99.4` baseline and the previous fork. A passing run on another
keyboard layout does not verify RussianWin.

These former manual checks are now covered by automated Shade tests against
the pinned fork (they exercise the terminal view and session, not keyboard
delivery through a running app):

- [x] keyboard selection: character, word, wide glyph, emoji and soft wrap —
  `TerminalKeyboardSelectionTests`; BiDi movement is covered by the fork's
  keyboard-selection regressions
- [x] selection starts at the live cursor while the viewport is scrolled up —
  `TerminalKeyboardSelectionTests.testSelectionStartsAtTheLiveCursorWhileScrolledUp`
- [x] `⌘X` copies the selection, clears it and sends one DEL per selected
  character — `TerminalClipboardTests`; the Cut menu action reaching the
  keyboard controller — `AppDelegateWiringTests`
- [x] OSC 133 navigation (`⌘⇧↑` / `⌘⇧↓`) and output copy (`⌘⇧O`) —
  `TerminalClipboardTests.testPromptNavigationAndOutputCopyFollowOSC133Marks`;
  the `⌘⇧O` key event through the panel's key handler —
  `AppDelegateWiringTests.testCopyOutputShortcutUsesTheDelegatePasteboard`
- [x] OSC 133 split across PTY chunks and multiple marks in one chunk —
  `TerminalOscObservationTests`
- [x] Normal scrolling drops only marks outside the retained history —
  `TerminalPromptHistoryTests.testMarksTrimmedOutOfScrollbackAreDroppedAndNotNavigated`
- [x] detected file links follow the live shell across directory changes,
  exit and restart. Remote OSC 7, explicit relative OSC 8, unsafe files and
  stale confirmations stay blocked — `TrustedLinkDirectoryIntegrationTests`
- [x] literal filenames take precedence over line and column suffixes —
  `TerminalLinkOpenerTests.testLocationSuffixAndLiteralFilenames`

The fork's [`OscGeometryContextTests`](https://github.com/tavvet/SwiftTerm/blob/583ec88ae690e0b94c7109fed1914f493ff14716/Tests/SwiftTermTests/OscGeometryContextTests.swift)
cover `CSI 3 J` and changes to the scrollback limit, both with and without
line removal. Shade checks delayed events after a generation change in
`TerminalPromptHistoryTests.testDelayedEventsKeepTimingButCannotRestoreCoordinatesAfterWidthRoundTrip`.

These remain manual checks in a running application, because they judge what
is drawn on screen:

- [ ] configurable link tint on `⌘`-hover (the configured color reaching the
  view is tested in `TerminalSessionAppearanceTests`)
- [ ] rendering and translucency in nano, vim, less and htop

## Historical note

Shade originally vendored an edited SwiftTerm checkout under
`Vendor/SwiftTerm`. The 2026-07-02 migration reconstructed those edits as
feature commits on a rebase-tracked fork and replaced the vendor directory with
a normal SwiftPM dependency. The first fork pin was
`87eb734e9a2e866f8a5c50945a58837a935b08e4`, tagged
`shade-pin-2026-07-02`.

The initial fork carried keyboard selection, link styling, read-only cut,
OSC 133 accessors and a Metal warning cleanup. That inventory is retained here
only as history; it is not the current architecture.

## References

- Fork: https://github.com/tavvet/SwiftTerm
- SwiftTerm renderer fix: [#582](https://github.com/migueldeicaza/SwiftTerm/pull/582)
- Initial vendor commit in Shade: `9822b33`
