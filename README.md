# Splay

**A native macOS archive extractor. Drop archives. Watch them splay open.**

Splay is a Swift 6 / SwiftUI app for macOS 26+ that turns archive extraction into a one-gesture interaction: drag a `.rar`, `.zip`, `.7z`, `.tar.gz`, `.iso`, or any of ~20 other formats onto the window and it expands in place, with live progress, password prompts, and a dock badge.

It's built as a thin, native wrapper around `unar` from [The Unarchiver](https://theunarchiver.com/command-line) — no Electron, no Python, no background daemons.

---

## Why

The macOS archive-extraction story is fragmented. The built-in unarchiver doesn't handle RAR or 7z, The Unarchiver itself hasn't seen a meaningful update in years, and most alternatives are either paid or carry unrelated bloat. Splay is the minimum I want to ship: drag → extract → done, with the modern macOS visual language and a permission model that doesn't ambush you on launch.

It also doubles as a clean canvas for SwiftUI on macOS 26, Swift 6 strict concurrency, and structured `AsyncThrowingStream` patterns.

---

## Highlights

- **Native end to end.** SwiftUI views, `Process`-driven extraction, no JavaScript or web layers.
- **One-gesture flow.** A hero drop zone covers the full window; drop one or many archives, the UI morphs into a working state with per-archive cards and spring transitions.
- **Live progress.** Each card streams progress via `AsyncThrowingStream` — every line `unar` emits is parsed into a typed event and rendered without polling.
- **Open With handler.** Right-click → Open With → Splay (or set Splay as default) routes through `NSApplication.application(_:open:)`, bridged to the SwiftUI state via a shared `JobsManager`.
- **Encryption-aware.** Before launching `unar`, Splay runs `lsar -j` and inspects `XADIsEncrypted` to detect password-protected archives. Encrypted jobs collapse into an inline `SecureField` for retry-until-correct, with wrong-password errors surfaced inline.
- **Dock badge.** Active extractions count badges the dock tile; clears on idle.
- **Batch-complete notifications.** Authorization is requested lazily, only when the first notification is about to fire, so the OS prompt arrives in clear context — never on launch.
- **Programmatic app icon.** Three fanned-out cards on a coral→amber gradient, generated at all 10 macOS asset-catalog sizes by a single Swift script using `ImageRenderer`.

---

## Tech stack

| Layer | Choice |
|---|---|
| Language | Swift 6 |
| UI | SwiftUI |
| Platform | macOS 26+ |
| Concurrency | structured concurrency, `AsyncThrowingStream` |
| State | `@Observable` (Observation framework) |
| Project graph | XcodeGen (`project.yml` is the source of truth) |
| Extraction backend | bundled `unar` / `lsar` (LGPL, arm64) |

---

## Architecture

```
Splay/
├── App/
│   ├── SplayApp.swift          @main, scenes
│   └── AppDelegate.swift       NSApplication.application(_:open:) bridge for Open With
├── Models/
│   ├── ArchiveJob.swift        @Observable per-archive state (status, progress, password retry)
│   └── JobsManager.swift       @Observable shared queue (singleton via .shared)
├── Services/
│   ├── BinaryLocator.swift     resolves bundled helper paths
│   ├── Extractor.swift         unar wrapper, AsyncThrowingStream<Event>
│   ├── DockProgress.swift      NSDockTile badge management
│   └── Notifications.swift     lazy-permission UNUserNotifications
├── Views/
│   ├── DropZone.swift          full-window NSItemProvider drop target
│   ├── ArchiveCard.swift       per-job card with password retry
│   ├── RootView.swift          idle ↔ working state machine
│   └── SettingsView.swift
└── Resources/
    ├── Assets.xcassets/
    ├── unar                    LGPL — see NOTICE
    └── lsar                    LGPL — see NOTICE
```

The bundled `unar` / `lsar` binaries (native arm64) are copied into `Splay.app/Contents/Resources/` by a `postCompileScripts` phase declared in `project.yml`. The Swift side never shells out by path string — `BinaryLocator` resolves them via `Bundle.main.resourceURL`.

---

## Engineering decisions worth a look

- **`AsyncThrowingStream` for extraction progress.** Each `Extractor.extract(_:)` returns a single stream of typed events (`.progress(Double)`, `.fileExtracted(String)`, `.needsPassword`, `.wrongPassword`, `.failed(String)`). The view layer subscribes with `for try await event in stream { … }` — no Combine, no delegate callbacks, errors propagate naturally.

- **Encryption detection before launch.** Running `unar` against an encrypted archive without a password hangs on a TTY prompt. Splay runs `lsar -j` first, parses the JSON, and only launches `unar` when it already knows whether a password is needed — encrypted jobs go straight to a `passwordRequired` state without writing any partial output to disk.

- **Lazy notification permission.** The OS prompt for notifications is jarring on first launch. Splay defers `requestAuthorization(...)` until the moment it's about to post the first notification, so the prompt arrives with clear context ("Splay would like to send notifications" right when an extraction finishes).

- **XcodeGen as source of truth.** `Splay.xcodeproj/` is gitignored. The entire project graph — target settings, build phases, bundled binaries — lives in `project.yml`. Clone, `xcodegen generate`, and you have a deterministic project.

- **Stderr classification.** `unar`'s exit code is the same for "wrong password" and "corrupted archive". The extractor inspects stderr to distinguish `needsPassword`, `wrongPassword`, and generic failure so the UI can decide whether to prompt or surface a hard error.

---

## Build

Requires macOS 26+ and Xcode 26+.

```sh
brew install xcodegen
xcodegen generate
open Splay.xcodeproj
```

Then `⌘R`.

`Splay.xcodeproj/` is gitignored and regenerable from `project.yml`. The bundled `unar` / `lsar` binaries already live in `Splay/Resources/`.

---

## Roadmap

- [x] **M1** — SwiftUI scaffold, XcodeGen project, bundled helpers
- [x] **M2** — full-window drop zone, extraction engine, per-archive cards
- [x] **M3** — app icon, dock badge, batch-complete notifications
- [x] **M4** — Open With handler, encryption detection, password retry
- [ ] **M5** — re-enable App Sandbox with `NSSavePanel` + security-scoped bookmarks
- [ ] **M6** — notarization and first signed release on `splay.app`

---

## Supported formats

RAR, ZIP, 7Z, TAR, GZ, BZ2, XZ, LZH, CAB, ISO, ARJ, ACE, StuffIt, DMG — and anything else `unar` can read. Splay declares the common ones in `CFBundleDocumentTypes` with `LSHandlerRank=Alternate`, so it shows up in Open With without ever overriding your existing default handler.

---

## Third-party attribution

`unar` and `lsar` are part of [The Unarchiver](https://theunarchiver.com/command-line) by Dag Ågren, licensed under **LGPL-2.1-or-later**. Source: <https://github.com/MacPaw/XADMaster>.

See [NOTICE](NOTICE) for full attribution.

---

Built by [Edgar Matos](https://github.com/matosr96). Bundle ID `app.splay.mac`. Domain `splay.app` (reserved).
