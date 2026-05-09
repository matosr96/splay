# Splay

A native macOS archive extractor.

> Drop archives. Watch them splay open.

Supports RAR, ZIP, 7Z, TAR, GZ, BZ2, LZH, CAB, ISO, ARJ, ACE, StuffIt, DMG, and more — anything `unar` can read.

## Status

Pre-release. Personal use today; cleaned up for distribution later.

- ✅ M1 — scaffold, hero idle state, project generated via XcodeGen
- ✅ M2 — drop zone, extraction engine, archive cards with progress
- ⏳ M3 — visual polish (Liquid Glass cards, app icon, dock progress, native notifications)

## Build

Requires **macOS 26+** and **Xcode 26+**.

```sh
brew install xcodegen
xcodegen generate
open Splay.xcodeproj
```

Then `⌘R`.

`Splay.xcodeproj/` is gitignored and regenerable from `project.yml` — that file is the source of truth for the project structure.

## Architecture

- **UI**: SwiftUI on macOS 26.
- **Extraction**: `Process` wrapping the bundled `unar` + `lsar` binaries (arm64), exposed as an `AsyncThrowingStream` of progress events.
- **Bundle ID**: `app.splay.mac`.
- **Domain**: `splay.app` (verified available, not yet registered).

```
Splay/
├── App/SplayApp.swift            # @main, Window scene
├── Models/
│   ├── ArchiveJob.swift          # @Observable per-archive state
│   └── JobsManager.swift         # @Observable job queue
├── Services/
│   ├── BinaryLocator.swift       # paths to bundled helpers
│   └── Extractor.swift           # unar wrapper, AsyncThrowingStream
├── Views/
│   ├── DropZone.swift            # HeroIdleView + DropMorePill
│   ├── ArchiveCard.swift         # per-job card with Liquid Glass
│   ├── RootView.swift            # idle/working state machine
│   └── SettingsView.swift        # placeholder
└── Resources/
    ├── Assets.xcassets/          # AppIcon (TBD) + AccentColor
    ├── unar                      # native arm64, LGPL — see NOTICE
    └── lsar                      # native arm64, LGPL — see NOTICE
```

The bundled `unar` and `lsar` binaries are copied into `Splay.app/Contents/Resources/` during build via a `postCompileScripts` phase in `project.yml` (XcodeGen drops files without extensions from default resource handling).

## Third-party attribution

`unar` and `lsar` are part of [The Unarchiver](https://theunarchiver.com/command-line) project by Dag Ågren, licensed under **LGPL-2.1-or-later**. Source: <https://github.com/MacPaw/XADMaster>.

See [NOTICE](NOTICE) for the full attribution.
