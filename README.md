# MotionDrop

**Live video wallpapers & custom lock screen manager for macOS.**

MotionDrop lets you set local or URL-imported videos as live, looping desktop wallpapers across multiple monitors independently, manage lock screen backgrounds, shuffle wallpapers on custom intervals, and control everything discreetly from the macOS menu bar.

---

## Features

- **Live Video Wallpapers** — Play MP4, MOV, M4V, and more smoothly at the desktop layer (`kCGDesktopWindowLevel + 1`)
- **Independent Multi-Display Support** — Assign different wallpapers to your **Built-in display only**, **External monitor only**, or **All monitors** simultaneously
- **Dedicated Lock Screen Tab** — Preview and assign any wallpaper to your macOS Lock Screen
- **Wallpaper Shuffle** — Enable automatic rotation with preset (5m, 15m, 30m, 60m) or custom minute intervals
- **Playback & Audio Controls** — Pause/resume live desktop wallpapers and toggle audio mute/unmute right from the preview card
- **Drag & Drop + URL Import** — Drop video files directly into the window, pick from Finder, or import from a direct URL
- **Menu Bar App Mode** — Closing the window hides it from the Dock and keeps MotionDrop running smoothly in the menu bar
- **Light & Dark Appearance** — Adaptive UI with a dark/light mode toggle in Preferences
- **Full Persistence** — Automatically saves your library, custom wallpaper names, per-display assignments, lock screen, shuffle timer, and preferences

---

## Requirements

- macOS 14.0 (Sonoma) or later
- Apple Silicon (`arm64`) or Xcode Command Line Tools (`swiftc`, `hdiutil`)

---

## Building from Source

### Standalone App Bundle & DMG (No Xcode Required)

```bash
chmod +x build.sh create_dmg.sh

# Build MotionDrop.app
./build.sh

# Build MotionDrop.app and package MotionDrop.dmg
./create_dmg.sh
```

The built app will be at `build/MotionDrop.app`, and the distributable disk image at `MotionDrop.dmg`.

### Using XcodeGen

```bash
brew install xcodegen
xcodegen generate
open MotionDrop.xcodeproj
```

---

## Architecture

```text
MotionDrop/
├── App/
│   ├── MotionDropApp.swift             # SwiftUI App entry point
│   └── AppDelegate.swift               # Window lifecycle, Dock visibility, menu bar menu
├── Assets.xcassets/
│   └── AppIcon.appiconset/             # macOS app icon set
├── Managers/
│   ├── WallpaperManager.swift          # Central state, multi-display routing, shuffle, persistence
│   ├── DesktopWallpaperController.swift# Per-display AVQueuePlayer + desktop NSWindow sessions
│   └── ThumbnailCache.swift            # Async video frame thumbnail generator
├── Models/
│   └── WallpaperItem.swift             # Wallpaper data model
├── Resources/
│   └── AppIcon.icns                    # Compiled macOS icon bundle
└── Views/
    ├── ContentView.swift               # Desktop & Lock Screen tabs, hero preview, drag-and-drop
    ├── WallpaperRow.swift              # Library row with inline rename & display selector
    ├── VideoPreviewView.swift          # Looping preview player view
    ├── URLImportSheet.swift            # URL video downloader sheet
    └── SettingsView.swift              # Preferences (Dark Mode, Shuffle interval, Launch at login)
```

---

## License

MIT
