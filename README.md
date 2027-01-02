# Chrono

A lightweight, native macOS menu bar Pomodoro timer built with Swift, SwiftUI, AppKit, and `AVAudioEngine`. Chrono combines drift-free timing with synthesized tick sounds, expressive vector mascots, optional task estimation, a detachable always-on-top mini-widget, and honest offline session analytics—with zero accounts, zero telemetry, and no Dock clutter.

---

## Screenshots

| Timer & Tasks | History & Streaks | Presets & Mascots | Audio & Behavior |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/timer.jpg" alt="Chrono Timer and Tasks tab" width="210" /> | <img src="docs/screenshots/history.jpg" alt="Chrono History and Streaks tab" width="210" /> | <img src="docs/screenshots/settings-mascots.jpg" alt="Chrono Presets, Durations, and Mascot selector" width="210" /> | <img src="docs/screenshots/settings-audio.jpg" alt="Chrono Audio and Behavior settings" width="210" /> |

---

## Features

- **Full Pomodoro Cycle**: Configurable Focus (`1–180 min`), Short Break (`1–60 min`), Long Break (`1–90 min`), and sessions per cycle (`1–12`). Includes quick presets (**Classic** `25/5/15`, **Deep Work** `50/10/20`, **Ultradian** `90/20/30`, and **Custom**), `+5 min` extend (running or paused), Skip Phase, and optional auto-start toggles (off by default).
- **Drift-Free Timing & Sleep Safety**: Driven by wall-clock target timestamps (`endDate`) with near-0% idle CPU. Automatically pauses on Mac sleep (`NSWorkspace.willSleepNotification`) so lid-closed time is never counted as focus.
- **Synthesized Tick & Chime Audio (`AVAudioEngine`)**: 100% programmatically generated PCM buffers—zero external audio files:
  - **5 Tick Sounds + Silent**: Mechanical Clock (alternating tick/tock), Wooden Metronome, Soft Tactile Click, Vintage Kitchen Timer, Gentle Water Drop, and Silent.
  - **3 Completion Chimes + Silent**: Classic Bell, Soft Chime, Warm Marimba, and Silent.
  - Independent Tick and Chime volume sliders, live preview buttons in Settings, and an optional "Tick during breaks" toggle (off by default).
- **Configurable Time-Tracking Mascots**: Four handcrafted animated SwiftUI vector mascots (**Cat**, **Sprout**, **Owl**, and **Tomato**) that smoothly track focus progress (`0%` → `100%`), rest during breaks, and celebrate on completion. Includes a monochrome template silhouette in the menu bar, **Follow Phase** (Coral `#E85D4A` / Sage `#4CA67A` / Indigo `#5B6FE8`) or fixed accent swatches, `Reduce Motion` support, and full VoiceOver descriptions.
- **Optional Tasks with Overrun Tracking**: Collapsible Tasks drawer inside the Timer tab. Create tasks with Pomodoro estimates (`1–20`), select an active task, and auto-increment on full Focus completions only. Tasks at their estimate (e.g., `4/4`) stay open with an *Estimate met* badge and honestly record overruns (`5/4`, `6/4`) until manually checked off. Includes a collapsible **Done** section with **Clear Completed** and preserves task title snapshots in History even after deletion.
- **Local Session History & Streaks**: Today's completed Pomodoros and focus minutes, configurable Daily Goal progress bar (default `8`), Current & All-time Best streaks, a 7-day bar chart, and a newest-first session log. Focus sessions stopped under 1 minute are discarded; sessions `>= 1 minute` log as *Interrupted* (adding focus minutes without incrementing completed Pomodoros or streaks).
- **Detachable Floating Mini-Widget**: Borderless, translucent `NSPanel` floating always on top across all macOS Spaces and fullscreen apps. Displays the animated mascot, circular progress ring, and countdown, with hover-revealed Play/Pause and Close controls and persisted screen position (safely clamped when displays change).
- **Native macOS Integrations**: Banner notifications (`UNUserNotificationCenter`), customizable system-wide Start/Pause hotkey via Carbon `RegisterEventHotKey` (default `⌃⌥Space`, **no Accessibility permissions required**), and **Launch at Login** (`SMAppService.mainApp`).
- **Offline & Private**: All settings, tasks, and sessions are stored atomically as JSON in `~/Library/Application Support/Chrono/`. No network requests or analytics.

---

## Download & Install

Grab the latest Universal macOS package from **[GitHub Releases](https://github.com/fabiandariusz/chrono/releases/latest)**:

- **`Chrono-<version>-macOS-universal.dmg`** — Recommended installer (open and drag `Chrono.app` to `Applications`).
- **`Chrono-<version>-macOS-universal.zip`** — Portable archive containing `Chrono.app`.
- **`SHA256SUMS.txt`** — Checksums to verify your download (`shasum -a 256 -c SHA256SUMS.txt`).

> **Note:** Move `Chrono.app` into `/Applications` if you want to enable **Launch at Login** in Settings.

### First Launch (Ad-Hoc Signed Build)

Chrono release builds are ad-hoc signed rather than notarized with an Apple Developer ID certificate. On first launch after downloading:

- **macOS Tahoe (26) / Sequoia (15)**: Either run this once in Terminal:
  ```bash
  xattr -dr com.apple.quarantine /Applications/Chrono.app
  ```
  and launch `Chrono.app` normally, **or** double-click `Chrono.app` once, then open **System Settings → Privacy & Security** and click **Open Anyway**.
- **macOS Sonoma (14)**: Right-click (or Control-click) `Chrono.app` → **Open**, then confirm **Open** (or use the `xattr` command above).

---

## Supported OS & Hardware

| Category | Supported |
| --- | --- |
| **Operating System** | **macOS 14.0 (Sonoma)** and later — including **macOS 15 (Sequoia)** and **macOS 26 (Tahoe)** |
| **Processors** | **Intel (`x86_64`)** and **Apple Silicon (`arm64`)** via native Universal Binary |
| **GPU / Hardware APIs** | Standard CoreGraphics / SwiftUI rendering (no Metal 4 or Apple Intelligence required) |
| **CI Build Environment** | Built and tested on GitHub Actions `macos-latest` (macOS 26 Tahoe) |

---

## Tech Stack & Architecture

| Layer | Technology |
| --- | --- |
| **Language & Build** | Swift 5.10, Swift Package Manager (`ChronoCore`, `Chrono`, `ChronoCoreTests`) |
| **UI & Menu Bar** | SwiftUI (`@Observable`, `MenuBarExtra`, `Canvas`, `.ultraThinMaterial`, `SF Pro Rounded`) |
| **Windowing & System** | AppKit (`NSPanel`, `NSImage` template icons, `NSWorkspace.willSleepNotification`), `UserNotifications`, `ServiceManagement` (`SMAppService.mainApp`) |
| **Global Hotkey** | Carbon `RegisterEventHotKey` (works system-wide without Accessibility permissions) |
| **Audio Synthesis** | Pure-Swift PCM DSP in `ChronoCore` (`AudioDSP`) + dual-node `AVAudioEngine` playback in `Chrono` |
| **Persistence** | Atomic local JSON (`settings.json`, `tasks.json`, `sessions.json`) in `~/Library/Application Support/Chrono/` |
| **Testing** | XCTest unit suite covering timer engine, cycles, DSP buffers, mascots, tasks, streaks, hotkeys, and persistence |
| **CI & Packaging** | GitHub Actions (`macos-latest`, Node 24 `@v7` actions), headless CoreGraphics `.icns` generator, `codesign`, `lipo`, `ditto`, `hdiutil` |

### Project Layout

```text
.
├── Package.swift
├── PRD.md
├── Sources/
│   ├── ChronoCore/          # Pure Swift + Foundation domain logic, DSP, persistence
│   │   ├── AppSettings.swift
│   │   ├── AudioDSP.swift
│   │   ├── CycleCalculator.swift
│   │   ├── HotkeyModels.swift
│   │   ├── JSONPersistence.swift
│   │   ├── MascotModels.swift
│   │   ├── SessionModels.swift
│   │   ├── TaskModels.swift
│   │   ├── TimerEngine.swift
│   │   └── TimerModels.swift
│   └── Chrono/              # macOS 14+ SwiftUI / AppKit / AVAudioEngine app target
│       ├── ChronoApp.swift
│       ├── AppDelegate.swift
│       ├── AppState.swift
│       ├── Theme.swift
│       ├── PopoverView.swift
│       ├── TimerTabView.swift
│       ├── TasksDrawerView.swift
│       ├── HistoryTabView.swift
│       ├── HistoryContentView.swift
│       ├── SettingsTabView.swift
│       ├── AudioPlayer.swift
│       ├── AudioSettingsSection.swift
│       ├── MascotView.swift
│       ├── MascotMenuBarIcon.swift
│       ├── MascotSettingsSection.swift
│       ├── FloatingWidgetView.swift
│       ├── FloatingWidgetController.swift
│       ├── NotificationService.swift
│       ├── GlobalHotkeyService.swift
│       ├── SleepMonitor.swift
│       ├── LaunchAtLoginService.swift
│       └── SystemSettingsSection.swift
├── Tests/
│   └── ChronoCoreTests/     # XCTest unit tests (50 tests)
├── scripts/
│   ├── generate-icon.swift  # Headless CoreGraphics .icns generator
│   ├── build-app.sh         # Builds & ad-hoc signs Universal dist/Chrono.app
│   └── package-release.sh   # Packages .dmg, .zip, and SHA256SUMS.txt
└── .github/workflows/
    ├── ci.yml               # Test + Universal Chrono.app CI on main / PRs
    └── release.yml          # Builds & publishes GitHub Release on v* tags
```

---

## How to Build Locally

### Prerequisites

- **macOS 14.0 (Sonoma)** or later
- **Xcode 15.3+** or **Swift 5.10+ Command Line Tools** (`xcode-select --install`)

### Run Unit Tests

```bash
swift test
```

### Run in Development Mode

```bash
swift run Chrono
```

> **Note:** Unbundled `swift run` runs cleanly for UI and audio testing, while native macOS **Notifications** and **Launch at Login** require the bundled `Chrono.app` (and `/Applications/Chrono.app` for Launch at Login).

### Build the Universal `.app` Bundle

Compiles both `arm64` and `x86_64` slices, verifies them with `lipo -archs`, generates `AppIcon.icns`, writes `Info.plist` (`LSUIElement = true`), and ad-hoc signs `dist/Chrono.app`:

```bash
bash scripts/build-app.sh
```

Override version metadata if needed:

```bash
CHRONO_VERSION=1.0.0 CHRONO_BUILD_NUMBER=1 bash scripts/build-app.sh
```

### Build Distributable Release Packages (`.dmg`, `.zip`, `SHA256SUMS.txt`)

Outputs `Chrono-<version>-macOS-universal.dmg`, `Chrono-<version>-macOS-universal.zip`, and `SHA256SUMS.txt` into `dist/release/`:

```bash
bash scripts/package-release.sh 1.0.0
```

### Open in Xcode

```bash
open Package.swift
```

---

## Publishing a New Release

Tag a version on `main` and push the tag to trigger the `Release` GitHub Actions workflow (`.github/workflows/release.yml`):

```bash
git tag -a v1.0.1 -m "Release v1.0.1"
git push origin v1.0.1
```

GitHub Actions will run `swift test`, build the Universal `Chrono.app` (`x86_64` + `arm64`), package `.dmg` + `.zip` + `SHA256SUMS.txt`, and publish them as a GitHub Release.

---

## Documentation

- [PRD.md](PRD.md) — Full v1.0 Product Requirements Document, schemas, and architecture diagrams.
