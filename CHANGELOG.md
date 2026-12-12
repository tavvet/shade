# Changelog

All notable changes to Shade are documented in this file. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Current limitations

- No prebuilt download: Shade must be built from source. Developer ID release
  signing and notarization are not configured yet, and local builds are
  ad-hoc signed.
- No window splits, scrollback search, or session save/restore yet, so custom
  tab names do not survive a restart.
- macOS 13 is the minimum supported version.

## [Unreleased]

## [0.1.30] — 2026-12-11

### Fixed

- Fix prompt navigation and copying the previous command's output after
  clearing scrollback or reducing its size. Old prompt marks could point
  to different lines after the terminal renumbered the remaining rows.

## [0.1.29] — 2026-12-11

### Changed

- Update SwiftTerm to v1.99.6 for PTY, text input, terminal mode and reflow
  fixes. Shade now uses SwiftTerm's public link resolver to find relative files
  in the local shell directory and reveal checked targets in Finder.
- Build `Shade.app` with standalone Command Line Tools as well as full Xcode
  (Swift 6.2+). `make build` adapts KeyboardShortcuts' recorder sources for
  that toolchain; running the unit tests still needs full Xcode.
- Document building from source as the only way to install Shade. Prebuilt
  DMGs are not published while Developer ID signing and notarization remain
  unconfigured.

### Removed

- Remove the Support link from the About window and the repository's Sponsor
  button. Both pointed to the README's Support section, which no longer exists.

## [0.1.28] — 2026-10-29

### Added

- Ask before quitting while a tab is pinned, listing the tabs and the programs
  running in them. Settings → General → Behavior → Ask before quitting can also
  ask while any tab runs a program, or never ask (`quitConfirmation`: `never`,
  `pinnedTabs` by default, `pinnedOrBusyTabs`). Logging out, restarting or
  shutting down never waits for the question. Portable `settings.json` moves to
  version 4; older files load with the default. Older Shade releases cannot
  read a version-4 file, so update every Mac that shares a configuration
  folder.

### Fixed

- Switch and close tabs on the first mouse click. Each click used to wait for
  the double-click interval.
- A double-click on a tab's pin or close button acts once: it no longer unpins
  and then closes the tab, or closes the next tab that moves under the pointer.
- List pinning (`⌘⇧K`), font size, prompt navigation and output copying in
  Settings → Shortcuts, and `tabMinimumWidth` in the README's `defaults`
  examples.

## [0.1.27] — 2026-10-26

### Added

- Add a background color picker under Appearance → Color & Background. The
  opacity slider still controls translucency, and the color is saved in local
  defaults (`backgroundHex`) and in portable `settings.json`, which moves to
  version 3; older files load with the previous dark gray (`0D0D0D`). Older
  Shade releases cannot read a version-3 file, so update every Mac that shares
  a configuration folder.
- Add a text color picker next to it for the default terminal text color
  (`foregroundHex`, the previous light gray `EBEBEB` by default). Programs that
  choose their own colors keep them.
- Flash the visual bell in the text color, so it stays visible on a light
  background.
- Pin tabs with `⌘⇧K` or the tab's context menu. A pinned tab moves to the
  left, shows a pin instead of the close button and can't be closed with `⌘W`,
  the button or Close Tab until it is unpinned. If its shell exits, a new
  local login shell starts in the same tab and directory (an SSH tab does not
  reconnect); pinning a tab whose shell already exited starts one too.

### Changed

- Stop resetting the cursor to the configured shape on every panel show. A
  shape left by a program (for example a block after quitting vim) now stays
  until the program or a changed cursor preference replaces it.

### Fixed

- Keep the terminal selection and the cursor shape chosen by programs such as
  vim or zsh vi-mode when the panel is shown or settings reload. Each tab now
  applies only the appearance preferences that changed.
- Hold back a changed cursor preference while a tab runs a full-screen
  program, and apply it on a later panel show or settings reload once the tab
  is back in its shell.
- Make a program's request for the default cursor restore the configured shape
  in tabs opened after that shape was chosen. Older tabs restore the shape they
  were opened with.
- Correct the documented build requirement to Xcode 26+ / Swift 6.2+, list the
  current source files in the README architecture tree, and mark the SwiftTerm
  1.99.1 migration as released.
- Read colors in a hand-edited `settings.json` written as `#rrggbb` or in
  lowercase, including `linkHighlightHex`, in the uppercase `RRGGBB` form local
  defaults use, so the same color always compares equal. Ignore a color with no
  sRGB form from the color panel instead of crashing.
- Keep the color panel's sliders from jumping while dragging: the picker shows
  the exact chosen color until the stored `RRGGBB` value changes.
- Stop `ZdotdirShimTests` from hanging when `swift test` runs in a terminal:
  the interactive zsh under test no longer takes the terminal for job control.

## [0.1.26] — 2026-10-24

### Added

- Add Close Tab to each tab's context menu alongside the rename actions.
- Add a minimum tab width setting under Appearance → Interface, applied live
  and saved in both local and portable configuration (120 pt by default).

### Changed

- Make tabs easier to click with a 12 pt font, larger padding and close buttons,
  and a 36 pt tab bar. Keep tab titles on the left and close buttons on the
  right when the minimum width adds extra space. Migrate version-1 settings
  to the version-2 schema with the default minimum tab width.

### Fixed

- Wait for the PTY child's process group in termination tests to avoid a
  startup race on GitHub Actions runners.

## [0.1.25] — 2026-10-23

### Changed

- Update SwiftTerm to v1.99.1 with four audited fork patches. Keep keyboard
  selection, local clearing, link tint and OSC 133 history working with the
  new background parser and copied-state API.
- Require Swift 6.2+ to build; select Xcode 26.3 in CI and use native SwiftPM
  consistently for tests and app packaging.
- Package only KeyboardShortcuts' resource bundle: SwiftTerm now embeds its
  shader source directly in the library.

### Fixed

- Load saved SSH connections in optimized builds without falsely reporting
  control characters in ordinary names; run release unit tests in CI as well.
- Do not signal PID zero when closing a terminal whose shell has exited while
  SwiftTerm is still draining its output.
- Draw the configured link background tint on default-background cells, while
  leaving ordinary cells unchanged and removing the tint when disabled.

## [0.1.24] — 2026-10-19

### Added

- Add Settings → Storage for choosing a portable configuration folder containing
  `settings.json` and `connections.json`. Copy into an empty destination or
  explicitly use an existing valid configuration; preserve the original data.
- Keep the folder selection, global hotkey, login item and system permissions
  local. Detect invalid/missing custom files and stale saves without replacing
  data with defaults; provide explicit reload and return-to-local actions.
- Keep configuration file access off the UI thread, serialize pending saves,
  reject stale SSH editor drafts, and check file-size limits before writing.

### Fixed

- Align SSH connection inputs in a shared column with left-aligned text and
  visible rounded borders; keep the form's help text fully visible.
- Keep asynchronous test assertions on the main actor so the test suite builds
  with Swift 6.1 in GitHub Actions.

## [0.1.23] — 2026-09-12

### Fixed

- Make `⌘K` clear previous visible text without executing pending shell input
  or moving the cursor; preserve the current logical line and OSC 133 multiline
  prompts, and leave alternate-screen apps and IME composition untouched.
  Inline images remain intact because the public buffer API only clears text.
- Restrict terminal Cut to a terminal responder in the dropdown panel so `⌘X`
  in auxiliary windows cannot send backspaces to an unrelated session.
- Include SwiftPM dependency resources in the signed application and verify
  packaged localization without relying on the developer's build directory.
- Fail packaging on copy, metadata or signing errors and verify the resulting
  code signature rather than reporting a successful incomplete build.
- Let slow Git-status refreshes finish while recurring weak events arrive, and
  rediscover newly initialized, nested or removed repositories without a `cd`.
- Invalidate prompt coordinates after column reflow while preserving command
  timing; keep normal-buffer history intact when shortcuts are used inside an
  alternate-screen application.
- Match each command-start mark with its first completion so empty Enter presses
  do not append prompt text to the copied command output.
- Restore the selected SSH profile's scroll position when filtering recreates
  the result list, including when the selection itself has not changed.
- Correct the documented build requirement to Xcode 16.3+ / Swift 6.1+.

## [0.1.22] — 2026-09-05

### Changed

- Refresh the saved-connections action bar with labeled profile actions, grouped
  ordering controls and a prominent connect button.

### Removed

- Drop Homebrew Cask as a supported distribution path for now. GitHub Release
  DMGs remain the supported prebuilt installation method.

### Fixed

- Make `↑` / `↓` move the selected saved SSH connection while the picker search
  field stays focused, without stealing navigation from active IME composition.
- Restore immediate single-click selection and list focus in Settings →
  Connections while preserving double-click editing.

## [0.1.21] — 2026-08-19

### Added

- Add an optional live keyboard input-source badge to the tab bar, showing a
  compact language marker such as `EN`, `RU` or `FI`. It is off by default and
  can be enabled under Settings → Appearance → Interface.

### Changed

- Split the saved-connections Settings page into focused composition,
  testable interaction state, reusable UI components and shared destination
  formatting without changing its behavior.

## [0.1.20] — 2026-08-18

### Added

- Add a built-in saved SSH connection library backed by the system OpenSSH
  client, with named profiles, optional user/port/identity overrides and a
  dedicated Settings page for editing and quick-slot ordering.
- Add a searchable connection picker on `⌘⇧P` and layout-independent
  `⌘⇧1`…`⌘⇧9` shortcuts for opening the first nine profiles in new
  terminal tabs.

### Changed

- Rebase the SwiftTerm fork onto the audited upstream base `c74d1e6` and reduce
  Shade's local fork delta from five patches to one focused link-highlight
  patch. Keyboard selection, cut and OSC 133 observation now live in Shade on
  public APIs or the open PTY view.
- Generalize terminal startup around an optional directory, pinned title and
  structured initial process invocation, keeping feature-specific SSH details
  outside terminal lifecycle code.
- Run the initial SSH process and subsequent local login shell under one PTY.
  SSH inherits the application environment (including an available agent),
  shell-integration variables stay isolated from it, and closing the tab
  terminates the whole sequence instead of starting the fallback shell.
- Protect unreadable, malformed and unsupported connection libraries from
  accidental replacement: profile edits stay disabled until a reload succeeds,
  while valid updates are written atomically with user-only permissions.

### Fixed

- Reset stale mouse word/row selection state before handling keyboard selection,
  so plain `Shift`+arrow movement remains character-based.
- Keep Shade's OSC 133 observer synchronized with SwiftTerm when a stream uses
  the C1 string terminator (`ST`, `0x9C`).

## [0.1.19] — 2026-08-11

### Changed

- Split terminal tab polling, active-view hosting and collection state out of
  `TerminalsController` into focused, independently tested components.
- Separate the preferences value model from UserDefaults loading and
  persistence while preserving live updates and external `defaults` edits.
- Separate Git repository discovery and cancellable subprocess execution from
  working-tree status aggregation.
- Split the tab strip's observable state, layout and individual tab UI into
  focused components.

### Fixed

- Remove tab notification observers when their observable model is released
  instead of leaving block-observer tokens registered for the process lifetime.

## [0.1.18] — 2026-08-11

### Changed

- Redesign Settings as a compact sidebar interface with focused pages for
  general behavior, appearance, terminal options, notifications and shortcuts.
- Split Settings state, persistence and system integrations into focused,
  testable components backed by a single preferences snapshot.
- Move terminal key translation out of `DropdownPanel` into a pure, tested
  resolver while leaving panel behavior unchanged.

### Fixed

- Refresh Open at Login from macOS whenever Settings opens so external changes
  do not leave the toggle showing stale state.
- Keep the new-tab button reachable, reveal the active tab automatically and
  show horizontal tab scrolling only when the strip actually overflows.
- Preserve custom and unset `ZDOTDIR` semantics across every zsh startup stage
  when shell enrichment is enabled.
- Preserve the last successful Git working-tree status when a refresh command
  fails instead of temporarily presenting the repository as clean.
- Apply preferences changed via `defaults` to existing terminals, blur and all
  other live UI when the panel is next shown.
- Request macOS notification permission on the next panel show when command
  notifications are enabled outside the Settings window.
- Stop automatically respawning the last terminal after repeated startup exits
  without user input, preventing a broken `$SHELL` or startup file from causing
  an unbounded process-launch loop.

## [0.1.17] — 2026-08-03

### Fixed

- Include Shade's license and bundled third-party license notices in release
  artifacts, and preserve full Git history in CI so `CFBundleVersion` remains
  monotonic instead of resetting to `1` in every shallow build.
- Keep the Settings window synchronized with keyboard or external preference
  changes so editing an unrelated control cannot restore stale values.
- Keep terminal key translations and Cut handling on the standard macOS
  responder chain while an inline tab name is being edited.
- Detect remote sessions only in the terminal's foreground process group, so a
  background `ssh` job no longer masks local cwd and Git context.
- Preserve hard line breaks while removing visual soft wraps when copying the
  last command's output.
- Clarify that remote OSC 7 paths are intentionally masked while an SSH-like
  foreground session is active.
- Suppress SwiftTerm's audible beep when the visual bell handles the event;
  disabling the visual bell continues to use the normal audible bell.
- Give tab views stable session identities so closing an earlier tab cannot
  transfer SwiftUI editing/hover state to a different session.
- Correct the documented minimum toolchain to Xcode 16 for Swift 6 packages.

### Security

- Pin every GitHub Action used by the build and release workflow to a reviewed
  commit SHA, including the release action with `contents: write` access.

## [0.1.16] — 2026-08-03

### Changed

- Split application menus, panel layout, command notifications and keyboard
  routing out of `ShadeApp`/`AppDelegate`, leaving application startup and
  lifecycle coordination in the entry-point file.
- Split SwiftTerm process/view wiring, appearance and link handling, OSC 133
  prompt-history state, CWD/Git/remote tracking, and tab presentation state out
  of `TerminalSession`, leaving it as a small coordinator without changing
  behavior.
- **De-vendored SwiftTerm onto a rebase-tracked fork.** Shade no longer keeps an
  in-place-edited copy of SwiftTerm under `Vendor/SwiftTerm/`; it now depends on a
  [fork](https://github.com/tavvet/SwiftTerm) (`shade` branch, pinned by revision)
  whose local patches sit as clean per-feature commits on top of `upstream/main`.
  Upstream syncs become `git rebase upstream/main` + a revision bump instead of a
  manual re-vendor. Two former local patches dropped out entirely — the
  CoreGraphics renderer fix (merged upstream, #582) and wheel → xterm-button
  forwarding (upstream implemented it natively). No user-facing behavior change.
  See [docs/swiftterm-fork-migration.md](docs/swiftterm-fork-migration.md).

## [0.1.15] — 2026-06-27

### Fixed

- **Full-screen-app rendering artifacts fixed at the renderer level** — scrolling
  or editing inside a restricted scroll region (apps with a fixed header/footer
  like `nano`, `vim`, `less`, `htop`) no longer leaves stale rows or a bottom-edge
  ghost on the CoreGraphics renderer. The vendored terminal now clears each
  invalidated region before repainting (default-background cells previously kept
  stale pixels on a partial redraw) and extends the invalidation past a mid-screen
  region's bottom edge — fixing every scroll / edit primitive at the source, with
  translucent backgrounds preserved.

## [0.1.14] — 2026-06-27

### Fixed

- **Normal scrolling no longer forces a full-viewport repaint** — the 0.1.12
  restricted-region rendering fix also repainted the whole viewport on every
  ordinary full-screen scroll, defeating the renderer's scroll-blit (heavier
  redraws on fast output like `cat` or build logs). The vendored SwiftTerm patch
  now keeps the cheap blit path for full-screen scrolls with scrollback and only
  repaints everything where it's actually needed (a restricted scroll region, or
  no scrollback to blit into). `nano` / `vim` / `less` paging stays artifact-free.

## [0.1.13] — 2026-06-25

### Added

- **Richer completion inside Shade (opt-in)** — a new **Settings → Shell**
  toggle enriches a bare zsh *inside Shade* without touching your dotfiles. It
  points the shell at a bundled `ZDOTDIR` shim that loads your real `~/.zshrc`
  first (your `PATH` / aliases / prompt win), then runs `compinit` only if you
  haven't — lighting up `git` / `make` / `ssh` tab-completion that ships with
  zsh — and enables the OSC 133 prompt marks. Only affects shells Shade spawns,
  and no-ops if your shell already configures completion (oh-my-zsh, …). zsh
  only; off by default (`shellEnrichment`).

## [0.1.12] — 2026-06-24

### Fixed

- **Rendering artifacts in full-screen apps** — `nano`, `vim`, `less` and other
  ncurses programs that keep a fixed header/footer (a restricted scroll region)
  no longer leave stale rows when scrolling — in particular a "ghost" line at the
  bottom of the view while paging. The vendored terminal now repaints the whole
  viewport on a restricted-region / alternate-buffer scroll.
- **PageUp / PageDown** now reach the running program, so full-screen apps page
  correctly instead of the terminal scrolling its own viewport. Scrollback stays
  on the trackpad / scroll wheel.

## [0.1.11] — 2026-06-23

### Changed

- **Lower idle CPU / battery use** — the per-second cwd / git / process-tree
  poll now pauses while the panel is hidden (resuming with an immediate refresh
  on show), only the active tab resolves its git branch, and the resolved git
  directory is cached per directory. No behaviour change — just far less
  background work for an app that spends most of its life hidden.

## [0.1.10] — 2026-06-16

### Added

- **Rename a tab** — double-click a tab (or right-click → Rename) to pin a fixed
  name that overrides the automatic cwd / title, handy for long-lived tabs like
  `logs` or `ssh prod`. The name sticks through `cd` and even `[ssh]`; clear it
  with an empty name or right-click → Reset Name.
- **Font zoom** — `⌘+` / `⌘−` resize the terminal font live and `⌘0` resets it
  to the default (clamped to 8–32 pt and saved to settings). Matched by physical
  keyCode, so it works on any keyboard layout.

## [0.1.9] — 2026-06-15

### Added

- **Hide on focus loss** — opt in (Settings → Behavior, off by default) and the
  panel slides away whenever you switch to another app, the way Guake / Yakuake
  behave.
- **Blur material** — choose the frosted-glass style (HUD / under-window /
  sidebar / full-screen) in Settings → Appearance when background blur is on.
- **New tab in the current directory** — opt in (Settings → Behavior) and `⌘T`
  opens the new tab in the active tab's working directory instead of `$HOME`.
- **Cursor style** — pick block / bar / underline and toggle blink in Settings →
  Appearance (applied via DECSCUSR, so full-screen programs can still override it).
- **Visual bell** — opt in (Settings → Behavior) for a brief screen flash on the
  terminal bell.
- **Drag-and-drop** — drop a file from Finder onto the terminal and its
  shell-quoted path is inserted at the cursor.

## [0.1.8] — 2026-06-15

### Added

- **Background blur** behind the terminal (Appearance → Background blur, on by
  default). A frosted-glass backdrop shows through wherever the background
  opacity is below 100%, replacing the plain see-through-to-desktop look with
  the Guake / Yakuake frosted panel. Turn it off for raw transparency.
- **Tab status dots** — each tab shows a red dot when its last command exited
  non-zero (requires the OSC 133 shell snippet) and a neutral dot when a
  background tab has produced output you haven't looked at yet.
- **Command-finished notifications** — opt in (Settings → Notifications) and
  Shade posts a native notification when a command that ran past a threshold
  (default 30 s) finishes while the panel is hidden. Click it to bring the
  panel back. Needs the OSC 133 shell snippet.

## [0.1.7] — 2026-06-15

### Changed

- Detecting an `ssh` / `mosh` session no longer scans the whole system
  process table. Shade now walks the shell's own descendant tree, so the
  once-a-second context refresh costs a few syscalls per tab instead of one
  per process on the machine.
- Settings coalesce live-preview updates while you drag a slider or the
  link-color picker: the terminal re-applies font / opacity once the drag
  settles rather than on every frame.

### Fixed

- The background `git status` behind the badge could hang if git wrote
  enough to stderr to fill the pipe buffer (e.g. autocrlf warnings on a
  large dirty tree). Its stderr is now discarded so it can't block.

## [0.1.6] — 2026-05-21

### Fixed

- Git badge now stays fresh even when Shade's optional OSC 133 shell
  integration is not installed. The active session gets a weak fallback
  `git status` refresh while command-finished marks are absent; once OSC
  133 `D` marks are detected, those precise command-completion events take
  over again.
- Caps Lock no longer breaks Shade's custom shortcuts. Command/control/option
  matching now ignores the Caps Lock modifier, so `⌘T`, `⌘W`, `⌘K`, `⌃R`,
  and `⌥⌫` keep working while Caps Lock is enabled.
- Git branch detection now handles relative `.git` pointer files, as used by
  submodules and some worktrees (`gitdir: ../...` is resolved relative to the
  `.git` file's directory).
- Cancelled git refreshes now terminate any in-flight `git` subprocess before
  it can keep doing background work after rapid tab or cwd changes.
- Release builds are warning-clean again after silencing two unused-result
  warnings in the vendored SwiftTerm Metal renderer.

## [0.1.5] — 2026-05-19

### Fixed

- Scroll wheel now works inside full-screen TUI apps (vim, less, htop,
  k9s, Claude Code, micro, fzf, …). The vendored SwiftTerm previously
  always scrolled its own viewport in response to the wheel, which is
  a no-op while the alternate-screen buffer is active. `scrollWheel`
  now picks one of three paths:
  - If the app enabled mouse reporting (DECSET 1000 / 1002 / 1003 +
    1006), the wheel is forwarded as xterm button 4 / button 5 events
    so the app can react natively. Required for Claude CLI / micro /
    fzf — they consume plain `↑` / `↓` for their own navigation, so
    the arrow-key fallback alone made the wheel jump between messages
    / items instead of scrolling the view.
  - Otherwise, in the alternate-screen buffer, deltas are translated
    into `↑` / `↓` key presses. Covers vim / less / htop / k9s and
    matches iTerm2 / Alacritty / kitty defaults.
  - In the normal buffer, behavior is unchanged (scrolls scrollback).

## [0.1.4] — 2026-05-19

### Fixed

- About and Diagnostics now show the actual release version. The bundled
  `Info.plist` previously hardcoded `0.1.0` for `CFBundleShortVersionString`
  and never updated. The Makefile now stamps `git describe --tags --dirty`
  into the bundle at build time, so CI release builds get a clean `0.1.4`
  and local dev builds get a descriptive `0.1.3-2-gabc123-dirty`.

## [0.1.3] — 2026-05-19

### Added

- **Diagnostics window** — a read-only snapshot of what Shade currently
  sees: app version, macOS version, screen layout, hotkey, and active
  session state (shell, cwd, branch, git status, OSC 133 mark count).
  Includes a "Copy" button so the whole report can be pasted straight
  into a bug report. Available from both the status-bar menu and the
  App menu.

### Changed

- **Ctrl-D / `exit` now closes the tab instead of silently respawning
  the shell.** Matches standard macOS terminal behavior — on the last
  tab the existing "always keep at least one session" rule still
  spawns a fresh shell, so the panel never goes empty.

### Fixed

- **⌘T / ⌘W / ⌘K / ⌘⇧O on non-Latin keyboard layouts.** The shortcuts
  were dispatched through `event.charactersIgnoringModifiers`, which
  on Cyrillic / Greek / etc. input sources returns the layout-native
  character ("е" / "ц" / "л" / "щ") rather than falling back to QWERTY.
  Letter dispatch now goes through the physical keyCode the same way
  control-byte shortcuts do.
- **System ⌘T / ⌘⇧T no longer hijacks Shade's tab shortcuts.** macOS
  auto-installs "Show Tab Bar" / "Merge All Windows" key equivalents on
  any app with an NSWindow; Shade has its own tab model and now
  disables the system feature on launch.

## [0.1.2] — 2026-05-19

### Changed

- Git status badge no longer polls every second on the active tab. The
  per-tick `git status` fork is replaced by event-driven refresh via a
  new `GitRefreshCoordinator`: triggers are cwd change (OSC 7 / cwd
  poll), OSC 133 `D` (command finished), tab activation, and panel
  focus return. Debounced 350 ms with cancel-previous, plus a 5 s
  weak-reason cooldown so rapid tab/focus switching doesn't re-fork
  git. The cwd-polling timer still ticks for cwd / branch / remote
  indicator (in-process reads, cheap).

## [0.1.1] — 2026-05-19

### Added

- OSC 133 prompt-mark navigation: `⌘⇧↑` / `⌘⇧↓` jump between previous /
  next shell prompts, `⌘⇧O` copies the previous command's output to the
  clipboard. Opt-in by sourcing a shell snippet shipped in
  `integrations/shade.{zsh,bash,fish}` (also bundled inside
  `Shade.app/Contents/Resources/integrations/` for Homebrew users; see
  README "Prompt marking"). Marks are stored in scroll-invariant row
  coordinates so they survive scrollback rotation; stale entries are
  pruned lazily. Required three small additions to the vendored
  SwiftTerm: public `scrollInvariantCursorRow`, `scrollInvariantLinesTop`,
  and `maxScrollbackRow` accessors on `Terminal`.
- `Makefile` replaces the `Scripts/*.sh` shell scripts. Targets: `make`
  (build), `make run`, `make dmg`, `make icon`, `make clean`. Honors
  `CONFIG=debug|release` and `DEVELOPER_ID="…"` env vars.

## [0.1.0] — 2026-05-18

First public release.

### Added

- Status-bar app (no Dock icon) toggled by a global hotkey (default `F12`,
  rebindable in Settings).
- Borderless `NSPanel` that slides down from the top of the active screen
  with configurable duration; `Esc` hides it.
- Multi-tab terminal sessions backed by SwiftTerm:
  - `⌘T` / `⌘W` / `⌘1–9` / `⌃Tab` / `⌃⇧Tab`
  - Tab bar at the bottom showing index and abbreviated CWD
  - Shell prompt pinned to the bottom of the panel (Guake-style)
- Layout-agnostic Control+letter shortcuts (`⌃R`, `⌃A`, `⌃E`, `⌃W`, …) —
  work correctly on Cyrillic and other non-Latin keyboard layouts.
- Floating git badge in the top-right of the terminal: branch name plus
  `±N` / `+X` / `-Y` (files changed / insertions / deletions). Hidden
  outside git repositories. Branch read directly from `.git/HEAD`;
  status polled via `git` once a second for the active session only.
- Settings window: hotkey recorder, layout (width / height / horizontal
  alignment / target screen), appearance (font family + size, background
  opacity), animation duration, Open at Login, keyboard-shortcuts cheat
  sheet.
- Live-apply for font, opacity, and animation prefs (no toggle needed).
- About window with version, repository / license / acknowledgement links.
- Open at Login via `SMAppService`.
- Clickable links: `⌘`-hover highlights, `⌘`-click opens. URLs open via
  `NSWorkspace.shared.open`; file paths (absolute, `~`-prefixed, or relative
  to the shell's CWD) are revealed in Finder instead of launched in the
  default app, sidestepping the `paramErr (-50)` you get from
  `NSWorkspace.shared.open` on a bare file path.
- Link underline rendered in `systemYellow` instead of the cell's foreground
  color, so it stays readable when the terminal background is translucent.
  Required vendoring SwiftTerm to add a public `linkHoverColor` property —
  see `Vendor/SwiftTerm/` and `THIRDPARTY.md`.
- Color picker in Settings → Appearance for the link highlight (also tints
  the cells under the hovered link). Stored as `linkHighlightHex` in
  `defaults`. Settings briefly switches the app to `.regular` activation
  while open so `NSColorPanel` actually shows (LSUIElement / `.accessory`
  apps otherwise can't surface it).
- `⌘C` / `⌘V` / `⌘X` / `⌘A` now work inside the terminal. macOS only
  routes those key equivalents through `NSApp.mainMenu`, which Shade
  didn't have until now (LSUIElement apps skip the visible menu bar but
  still need the dispatch table). Installing a small Edit menu wires
  copy/paste/cut/select-all to SwiftTerm's existing responder-chain
  handlers.
- `⌥⌫` deletes the previous word (sends `ESC DEL`, matching
  Terminal.app and readline's `backward-kill-word`). Other Option+key
  combinations are left alone so SwiftTerm can still produce `´` / `©`
  / etc.
- `⌘X` best-effort cut: copies the selection to the pasteboard and
  sends N backspace bytes (`0x7F`) into the PTY so readline removes
  the same number of characters. Clean for `⇧←` / `⌥⇧←` style
  selections that end at the cursor; mid-line / multi-line cuts will
  delete from the cursor instead of from the highlighted region —
  there's no way to reposition readline from outside the shell.
- Keyboard selection in the visible buffer: `⇧←/→/↑/↓` (char-by-char),
  `⌥⇧←/→` (word-by-word), `⌘⇧←/→` (to line edges). Anchors at the
  cursor, extends from there, and SwiftTerm's normal "any keyDown
  clears selection" behavior tears it back down on the next keystroke
  (so a plain arrow returns control to shell navigation). `⌘C` copies
  whatever is selected. Required adding a public `extendKeyboardSelection`
  / `clearKeyboardSelection` API on the vendored SwiftTerm fork.
- Detect `ssh` / `mosh` / `tmate` in the shell's descendant pid tree
  (via `proc_listallpids` + `PROC_PIDTBSDINFO`). While a remote session
  is active, hide the git badge and replace the tab title with `[ssh]`
  — the local cwd polling and `git status` calls would otherwise show
  state from the local machine, which has nothing to do with what the
  user is looking at in the terminal.
- Shells start in `$HOME` instead of `/`.
- Unit tests (`swift test`) for `KeyCodes`, `Preferences`, `GitInfo`,
  `ProcessCwd`, and `TabsObservable.formatLabel`.

[Unreleased]: https://github.com/tavvet/shade/compare/v0.1.30...HEAD
[0.1.30]: https://github.com/tavvet/shade/releases/tag/v0.1.30
[0.1.29]: https://github.com/tavvet/shade/releases/tag/v0.1.29
[0.1.28]: https://github.com/tavvet/shade/releases/tag/v0.1.28
[0.1.27]: https://github.com/tavvet/shade/releases/tag/v0.1.27
[0.1.26]: https://github.com/tavvet/shade/releases/tag/v0.1.26
[0.1.25]: https://github.com/tavvet/shade/releases/tag/v0.1.25
[0.1.24]: https://github.com/tavvet/shade/releases/tag/v0.1.24
[0.1.23]: https://github.com/tavvet/shade/releases/tag/v0.1.23
[0.1.22]: https://github.com/tavvet/shade/releases/tag/v0.1.22
[0.1.21]: https://github.com/tavvet/shade/releases/tag/v0.1.21
[0.1.20]: https://github.com/tavvet/shade/releases/tag/v0.1.20
[0.1.19]: https://github.com/tavvet/shade/releases/tag/v0.1.19
[0.1.18]: https://github.com/tavvet/shade/releases/tag/v0.1.18
[0.1.17]: https://github.com/tavvet/shade/releases/tag/v0.1.17
[0.1.16]: https://github.com/tavvet/shade/releases/tag/v0.1.16
[0.1.15]: https://github.com/tavvet/shade/releases/tag/v0.1.15
[0.1.14]: https://github.com/tavvet/shade/releases/tag/v0.1.14
[0.1.13]: https://github.com/tavvet/shade/releases/tag/v0.1.13
[0.1.12]: https://github.com/tavvet/shade/releases/tag/v0.1.12
[0.1.11]: https://github.com/tavvet/shade/releases/tag/v0.1.11
[0.1.10]: https://github.com/tavvet/shade/releases/tag/v0.1.10
[0.1.9]: https://github.com/tavvet/shade/releases/tag/v0.1.9
[0.1.8]: https://github.com/tavvet/shade/releases/tag/v0.1.8
[0.1.7]: https://github.com/tavvet/shade/releases/tag/v0.1.7
[0.1.6]: https://github.com/tavvet/shade/releases/tag/v0.1.6
[0.1.5]: https://github.com/tavvet/shade/releases/tag/v0.1.5
[0.1.4]: https://github.com/tavvet/shade/releases/tag/v0.1.4
[0.1.3]: https://github.com/tavvet/shade/releases/tag/v0.1.3
[0.1.2]: https://github.com/tavvet/shade/releases/tag/v0.1.2
[0.1.1]: https://github.com/tavvet/shade/releases/tag/v0.1.1
[0.1.0]: https://github.com/tavvet/shade/releases/tag/v0.1.0
