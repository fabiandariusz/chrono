# Chrono — Product Requirements Document (PRD)

| Field | Value |
| --- | --- |
| **Product Name** | Chrono |
| **Bundle Identifier** | `com.fabiandariusz.chrono` |
| **Repository** | `fabiandariusz/chrono` |
| **Platform** | macOS 14.0+ (Sonoma and later) |
| **Tech Stack** | Native Swift, SwiftUI, AppKit, `AVAudioEngine`, Carbon (`RegisterEventHotKey`) |
| **Status** | Approved for Implementation (v1.0) |
| **Last Updated** | 2026-12-28 |

---

## 1. Executive Summary

### 1.1 Vision
**Chrono** is a lightweight, native macOS menu bar Pomodoro timer designed to make focused work feel calm, tactile, and enjoyable. It combines drift-free Pomodoro timing with selectable synthesized tick sounds, an expressive vector mascot that visually tracks session progress, optional lightweight task estimation, and honest local session analytics—all without accounts, telemetry, or desktop clutter.

### 1.2 Goals
1. **Minimal macOS footprint**: Live natively in the menu bar with near-zero idle CPU and instant popover access, plus an optional floating mini-widget for peripheral awareness.
2. **Tactile acoustic focus**: Offer five distinct, zero-latency synthesized tick sounds (plus Silent) and selectable completion chimes with independent volume controls.
3. **Delightful visual feedback**: Provide four switchable minimalist vector mascots that smoothly reflect focus progress (`0%` → `100%`), rest during breaks, and celebrate completions.
4. **Frictionless optional planning**: Allow users to run the timer completely standalone or track optional tasks with Pomodoro estimates and honest overrun counts.
5. **Trustworthy session tracking**: Log full completions and meaningful partial sessions (`>= 1 min`), auto-pause on Mac sleep, and surface daily progress, 7-day history, and streaks entirely offline.
6. **Reproducible macOS verification**: Keep core logic isolated in a unit-testable Swift Package library and verify builds, tests, and packaged `Chrono.app` bundles automatically on GitHub Actions (`macos-latest`).

### 1.3 Non-Goals (v1.0)
The following are intentionally out of scope for v1.0:
- Cloud sync, user accounts, or cross-device state sharing.
- iOS, iPadOS, watchOS, or Windows/Linux companion apps.
- Importing custom audio files (`.wav`, `.aiff`, `.mp3`) for ticks or chimes.
- Projects, tags, nested subtasks, priorities, or due dates on tasks.
- CSV/JSON data export UI or third-party calendar/task integrations.
- Strict focus lock-outs, website/app blocking, or forced break screens.
- Global hotkeys requiring macOS Accessibility permissions.

---

## 2. System Architecture & Packaging

### 2.1 Architecture Overview

```mermaid
flowchart LR
  subgraph SwiftPM["Swift Package (fabiandariusz/chrono)"]
    Core["ChronoCore (Pure Swift Library)"]
    Tests["ChronoCoreTests (Unit Tests)"]
    App["Chrono (macOS App Target)"]
  end

  subgraph CoreModules["ChronoCore Modules"]
    Models["Models (Settings, TaskItem, PomodoroSession)"]
    Timer["TimerEngine & CycleCalculator"]
    Stats["StatsAggregator"]
    Storage["JSONPersistence (Atomic File I/O)"]
    DSP["AudioDSP (PCM Buffer Synthesis)"]
  end

  subgraph AppModules["Chrono macOS Integration"]
    MenuBar["Menu Bar Item & Popover (SwiftUI)"]
    Panel["Floating Mini-Widget (NSPanel)"]
    Audio["AudioPlayer (AVAudioEngine)"]
    Sys["System Services (Notifications, Login, Hotkey, Sleep)"]
  end

  subgraph Delivery["Packaging & CI"]
    Bundle["scripts/build-app.sh -> Chrono.app"]
    CI["GitHub Actions (macos-latest)"]
  end

  Core --- CoreModules
  App --- AppModules
  App --> Core
  Tests --> Core
  Core --> Disk[("Application Support/Chrono JSON")]
  CI --> Tests
  CI --> Bundle
```

### 2.2 Package Targets
| Target | Type | Responsibilities |
| --- | --- | --- |
| `ChronoCore` | Library (pure Swift / Foundation) | Domain models, `TimerEngine`, `CycleCalculator`, `StatsAggregator`, `JSONPersistence`, and programmatic PCM audio buffer generators (`AudioDSP`). Free of AppKit/SwiftUI dependencies so logic and DSP math run directly under `swift test`. |
| `Chrono` | Executable (macOS 14+) | SwiftUI views, menu bar status item and popover, floating `NSPanel`, `AVAudioEngine` playback graph, `UNUserNotificationCenter`, `SMAppService.mainApp`, Carbon `RegisterEventHotKey`, and `NSWorkspace` sleep notifications. |
| `ChronoCoreTests` | Test target | Unit tests covering timer state transitions, cycle math, sleep handling, early-stop classification, task estimate overruns, streak aggregation, JSON persistence round-trips/versioning, and synthesized audio buffer validity. |

### 2.3 Local Bundling & CI/CD
- **Local app bundler (`scripts/build-app.sh`)**:
  - Compiles the release binary via Swift Package Manager (`swift build -c release`).
  - Assembles `Chrono.app` with `Contents/MacOS/Chrono`, `Contents/Info.plist` (`LSUIElement = true` so no Dock icon appears, bundle ID `com.fabiandariusz.chrono`, minimum OS `14.0`), and generated app icon assets.
  - Applies ad-hoc code signing (`codesign --force --deep --sign -`) so macOS launches the bundle cleanly locally.
- **GitHub Actions workflow (`.github/workflows/ci.yml`)**:
  - Runs on `macos-latest` on pushes and pull requests to `main`.
  - Executes `swift test`, builds the release binary, runs `scripts/build-app.sh`, zips `Chrono.app` into `Chrono.app.zip`, and uploads it as a downloadable workflow artifact.

---

## 3. User Experience & Surfaces

### 3.1 Visual Design Language
- **Material & Theme**: Native macOS vibrancy (`.ultraThinMaterial`) with automatic Light and Dark mode adaptation.
- **Typography**: `SF Pro Rounded` with monospaced tabular digits (`.monospacedDigit()`) for timer countdowns so numbers never jitter horizontally.
- **Phase Accent Palette**:
  | Phase | Accent Name | Hex |
  | --- | --- | --- |
  | Focus | Coral | `#E85D4A` |
  | Short Break | Sage | `#4CA67A` |
  | Long Break | Indigo | `#5B6FE8` |
- **Control Philosophy**: Calm hierarchy with minimal chrome—primary play/pause action dominates, secondary actions stay subtle, and configuration lives cleanly inside Settings.

### 3.2 App Surfaces

#### Menu Bar Item
- Renders a subtle monochrome silhouette of the currently selected mascot alongside a live `MM:SS` countdown when the timer is running or paused.
- Automatically hides the countdown text when idle to conserve menu bar space.
- Includes a user preference to hide menu bar timer text entirely (icon-only mode).
- Clicking toggles the main popover anchored directly beneath the menu bar item.

#### Main Popover
- Fixed-width translucent popover with a compact top navigation bar switching between:
  1. **Timer** (default): Mascot centerpiece, circular progress ring/indicator, large countdown readout, phase badge, cycle progress dots, primary controls (`Start` / `Pause` / `Resume`, `Stop`, `Skip`, `+5 min`), active task pill (if selected), and a collapsible **Tasks** drawer underneath.
  2. **History**: Today summary cards, daily goal progress bar, current/best streaks, 7-day bar chart, and recent session log.
  3. **Settings**: Presets & durations, tick/chime audio controls with previews, mascot & accent selection, menu bar / auto-start toggles, global hotkey recorder, and Launch at Login toggle.
- Header also exposes a **Detach Floating Widget** button to summon or dismiss the mini-widget.

#### Detachable Floating Mini-Widget
- Implemented as a borderless, translucent `NSPanel` with:
  - Window level set to `.floating` (always on top).
  - Collection behavior allowing visibility across all macOS Spaces and as an auxiliary window over fullscreen apps.
  - Drag-to-reposition anywhere on screen, persisting the last known origin in user settings.
- Visual contents: Compact animated mascot inside a circular progress ring with the live countdown.
- Hover interaction: Smoothly reveals compact **Play/Pause** and **Close** controls without cluttering the resting view.

---

## 4. Functional Requirements

### FR-1: Pomodoro Timer & Cycle Engine

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Running: "Start"
  Running --> Paused: "Pause or Mac Sleep"
  Paused --> Running: "Resume"
  Running --> Idle: "Stop or Skip (discard if Focus < 60s; log interrupted if >= 60s)"
  Paused --> Idle: "Stop or Skip (discard if Focus < 60s; log interrupted if >= 60s)"
  Running --> PhaseComplete: "Remaining time reaches 0"
  PhaseComplete --> Running: "Auto-start enabled for next phase"
  PhaseComplete --> Idle: "Auto-start disabled (await manual start)"
```

- **FR-1.1 Configurable durations & cycle length**:
  - Focus duration: default `25 min`, range `1–180 min`.
  - Short Break duration: default `5 min`, range `1–60 min`.
  - Long Break duration: default `15 min`, range `1–90 min`.
  - Sessions per Long Break cycle: default `4`, range `1–12`.
- **FR-1.2 Quick presets**:
  - **Classic**: `25 / 5 / 15` (4 sessions).
  - **Deep Work**: `50 / 10 / 20` (4 sessions).
  - **Ultradian**: `90 / 20 / 30` (2–4 sessions; preserves user's configured cycle length or defaults cleanly when switching).
  - **Custom**: Automatically highlighted when durations deviate from built-in presets.
- **FR-1.3 Session controls**:
  - `Start`, `Pause`, `Resume`, `Stop/Reset`, `Skip Phase`, and `+5 min` quick extend (adds `300 s` to the current running or paused phase).
- **FR-1.4 Auto-start toggles**:
  - Auto-start Breaks: default `OFF`.
  - Auto-start Focus: default `OFF`.
- **FR-1.5 Drift-free accuracy**:
  - While `Running`, remaining time is computed from a wall-clock target `endDate` (`endDate - now`) rather than decrementing an integer counter, guaranteeing zero drift across UI stalls or frame drops.
- **FR-1.6 Mac sleep handling**:
  - Subscribes to `NSWorkspace.willSleepNotification`.
  - If a phase is actively `Running` when the Mac enters sleep, the timer pauses immediately and persists remaining seconds so lid-closed duration is never counted as focus time.
  - On wake, the timer remains `Paused` until the user manually resumes.
- **FR-1.7 Early stop / skip classification**:
  - Stopping or skipping a **Focus** session with `< 60 s` elapsed discards it completely (no log entry, no minutes added).
  - Stopping or skipping a **Focus** session with `>= 60 s` elapsed records an `interrupted` session: elapsed focus minutes are added to focus-minute totals, while completed Pomodoro counts, cycle progression, streaks, and active task counts are **not** incremented.
  - Stopping or skipping a **Break** phase transitions cleanly to the next Focus phase without logging a Focus session.
- **FR-1.8 Acceptance Criteria**:
  - Completing 4 consecutive Focus sessions transitions to a Long Break after session 4, then resets the cycle counter to session 1.
  - `+5 min` works in both `Running` and `Paused` states and immediately shifts `endDate` / `remainingSeconds` by `300 s`.
  - Simulated sleep after 10 minutes of a 25-minute session leaves `15:00` remaining after a 2-hour sleep interval, in `Paused` state.
  - Stopping at `0:59` elapsed logs 0 sessions; stopping at `1:00` elapsed logs 1 `interrupted` session with `60 s` duration.

---

### FR-2: Synthesized Tick & Chime Audio Engine (`AVAudioEngine`)

- **FR-2.1 Zero-asset programmatic synthesis**:
  - All tick and chime waveforms are generated programmatically as PCM buffers in `ChronoCore` (`AudioDSP`). Zero third-party audio files are bundled, keeping the app tiny, license-clean, and latency-free.
- **FR-2.2 Tick sound catalog (5 synthesized options + Silent)**:
  1. **Mechanical Clock**: Alternating crisp tick/tock escapement impulse pair.
  2. **Wooden Metronome**: Warm resonant woodblock transient click.
  3. **Soft Tactile Click**: Subtle muted micro-switch pop suited for quiet environments.
  4. **Vintage Kitchen Timer**: Bright metallic spring-escapement tick.
  5. **Gentle Water Drop**: Soft pitch-swept sine droplet pulse.
  6. **Silent (Off)**: Stops tick scheduling completely.
- **FR-2.3 Completion chime catalog**:
  1. **Classic Bell**
  2. **Soft Chime**
  3. **Warm Marimba**
  4. **Silent (Off)**
- **FR-2.4 Audio controls**:
  - Independent **Tick Volume** (`0–100%`) and **Chime Volume** (`0–100%`) sliders.
  - Live **Preview** button next to tick and chime selectors in Settings so users can audition sounds immediately.
  - **Tick during breaks** toggle (default `OFF`).
- **FR-2.5 Acceptance Criteria**:
  - Selecting **Silent** or pausing the timer stops tick playback immediately with no trailing click or pop.
  - Changing tick volume affects only ongoing tick playback and does not attenuate completion chimes (and vice versa).
  - Alternating tick/tock pattern on **Mechanical Clock** produces distinct consecutive sample buffers.
  - All generated PCM buffers contain finite, non-clipped samples within `[-1.0, 1.0]`.

---

### FR-3: Configurable Time-Tracking Mascot

- **FR-3.1 Handcrafted vector mascots (`Canvas` / `Shape`)**:
  | Mascot | Focusing (`0%` → `100%`) | Break / Resting | Completion Celebration |
  | --- | --- | --- | --- |
  | **Cat** | Attentive posture at desk with live progress indicator | Curled up napping | Joyful jump with sparkles |
  | **Sprout** | Smoothly grows from seed → stem → leaves → blooming flower | Gentle breeze sway | Full bloom with sparkles |
  | **Owl** | Wide-eyed attentive study with subtle blinks and progress cue | Tucked-wing perch | Celebratory hoot and wing flap |
  | **Tomato** | Filling and ripening Pomodoro buddy with evolving expression | Relaxed with sunglasses | Playful confetti pop |
- **FR-3.2 Mascot state machine**:
  - Driven directly from timer state via `MascotState`:
    - `idle`
    - `focusing(progress: Double)` (`0.0` to `1.0`)
    - `paused`
    - `resting(breakPhase)` (`shortBreak` / `longBreak`)
    - `celebrating` (brief transition state on completion)
- **FR-3.3 Customization**:
  - Users can switch mascot species anytime in Settings (changes propagate immediately to the popover, floating widget, and menu bar silhouette).
  - Accent color selector: `Follow Phase` (default—Coral/Sage/Indigo) or user-chosen fixed accent swatches.
- **FR-3.4 Acceptance Criteria**:
  - Focus progress visually advances continuously and deterministically with elapsed ratio `0.0...1.0`.
  - Under `accessibilityReduceMotion`, continuous motion effects degrade to calm static/cross-fade state updates.
  - Every mascot state exposes a concise VoiceOver label (e.g., "Sprout focusing, 60 percent complete").

---

### FR-4: Optional Tasks & Pomodoro Estimation

- **FR-4.1 Optional collapsible drawer**:
  - Embedded as a collapsible section inside the **Timer** view.
  - Timer operates cleanly with no tasks created or selected.
- **FR-4.2 Task creation & editing**:
  - Add task with a non-empty title and an estimated Pomodoro stepper (default `1`, range `1–20`).
  - Edit title/estimate or delete any task at any time.
- **FR-4.3 Active task binding**:
  - Clicking a task marks it active (highlighted row + subtle pill near the main countdown).
  - Completing a full **Focus** session automatically increments the active task's `completedPomodoros` by `1`.
  - `interrupted` Focus sessions and Break phases never increment task counts.
- **FR-4.4 Estimate completion & overrun handling**:
  - When `completedPomodoros == estimatedPomodoros` (e.g., `4/4`), the task **remains active** (never auto-completes) and displays a subtle **Estimate met** badge alongside a quick check-off button.
  - Additional completed Focus sessions on that task increment honestly (`5/4`, `6/4`) until the user manually checks it off.
- **FR-4.5 Completed tasks**:
  - Checked-off tasks move into a collapsible **Done** section with a **Clear Completed** action to remove them in one step.
- **FR-4.6 Acceptance Criteria**:
  - Deleting the currently active task safely clears `activeTaskID` without interrupting the running timer.
  - Checking off a task at `5/4` preserves its logged session linkage and moves it to **Done**.

---

### FR-5: Session Tracking, History & Streaks

- **FR-5.1 Today summary**:
  - Displays today's **Completed Pomodoros** count and **Total Focus Minutes** (sum of completed + `interrupted` Focus sessions `>= 1 min`).
  - Configurable **Daily Goal** (default `8` Pomodoros) rendered with a visual progress bar.
- **FR-5.2 Streaks**:
  - **Current Streak**: Consecutive calendar days ending today (or yesterday if today has none yet) with `>= 1` completed Pomodoro.
  - **Best Streak**: All-time longest consecutive run of qualifying calendar days.
  - `interrupted` sessions alone do not qualify a day for a streak.
- **FR-5.3 7-day bar chart**:
  - Displays the trailing 7 calendar days (local time zone) showing completed Pomodoros and focus minutes per day.
- **FR-5.4 Recent session log**:
  - Chronological list (newest first) showing local start/end timestamp, duration, outcome badge (`Completed` or `Interrupted`), and linked task title (when present).
- **FR-5.5 Acceptance Criteria**:
  - Day boundaries are evaluated in the user's current local `Calendar`.
  - A day containing only `interrupted` sessions adds focus minutes to the total but contributes `0` to Completed Pomodoros and does not extend a streak.

---

### FR-6: macOS System Integrations

- **FR-6.1 Native notifications (`UNUserNotificationCenter`)**:
  - Requests permission politely on first timer start (or via Settings).
  - Delivers banner notifications on Focus and Break completions with phase-appropriate copy (e.g., "Focus complete — time for a 5-minute break").
- **FR-6.2 Launch at Login (`SMAppService.mainApp`)**:
  - Toggleable directly from Settings.
  - Gracefully surfaces an informative note/error if running from an unsupported non-`/Applications` dev path instead of failing silently or crashing.
- **FR-6.3 Global Start/Pause hotkey (Carbon `RegisterEventHotKey`)**:
  - Customizable key combination; default `⌃⌥Space`.
  - Toggleable on/off in Settings.
  - Implemented via Carbon `RegisterEventHotKey` so it works system-wide with **zero Accessibility permission prompts**.

---

## 5. Data Model & Local Persistence

All data is persisted locally as atomically written JSON files inside `~/Library/Application Support/Chrono/`:

| File | Root Type | Purpose |
| --- | --- | --- |
| `settings.json` | `AppSettings` | Durations, cycle config, audio preferences, mascot/accent, widget position, hotkey, daily goal |
| `tasks.json` | `[TaskItem]` | Active and completed optional tasks |
| `sessions.json` | `[PomodoroSession]` | Completed and interrupted Focus session log |

### 5.1 `AppSettings` Schema
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `schemaVersion` | `Int` | `1` | Migration guard for future format changes |
| `focusMinutes` | `Int` | `25` | Focus duration (`1–180`) |
| `shortBreakMinutes` | `Int` | `5` | Short break duration (`1–60`) |
| `longBreakMinutes` | `Int` | `15` | Long break duration (`1–90`) |
| `sessionsPerLongBreak` | `Int` | `4` | Focus sessions per cycle (`1–12`) |
| `autoStartBreaks` | `Bool` | `false` | Automatically start Break after Focus |
| `autoStartFocus` | `Bool` | `false` | Automatically start Focus after Break |
| `tickSound` | `TickSound` | `.mechanicalClock` | Selected tick sound or `.silent` |
| `tickVolume` | `Double` | `0.6` | Independent tick volume (`0.0–1.0`) |
| `tickDuringBreaks` | `Bool` | `false` | Play tick sounds during Break phases |
| `completionChime` | `ChimeSound` | `.classicBell` | Selected completion chime or `.silent` |
| `chimeVolume` | `Double` | `0.8` | Independent chime volume (`0.0–1.0`) |
| `mascot` | `MascotType` | `.sprout` | `.cat`, `.sprout`, `.owl`, or `.tomato` |
| `accentMode` | `AccentMode` | `.followPhase` | `.followPhase` or fixed accent swatch |
| `dailyGoalPomodoros` | `Int` | `8` | Target completed Pomodoros per day |
| `showMenuBarCountdown` | `Bool` | `true` | Show `MM:SS` beside menu bar icon when active |
| `activeTaskID` | `UUID?` | `nil` | Currently selected task (optional) |
| `tasksDrawerExpanded` | `Bool` | `true` | Persisted collapse state of Tasks section |
| `floatingWidgetOrigin` | `CGPoint?` | `nil` | Last dragged screen coordinates |
| `globalHotkeyEnabled` | `Bool` | `true` | Enables system-wide Start/Pause hotkey |
| `globalHotkey` | `HotkeyShortcut` | `⌃⌥Space` | Key code and Carbon modifier mask |

### 5.2 `TaskItem` Schema
| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `id` | `UUID` | generated | Stable task identifier |
| `title` | `String` | required | User-entered task label |
| `estimatedPomodoros` | `Int` | `1` | Estimated Pomodoros (`1–20`) |
| `completedPomodoros` | `Int` | `0` | Actual completed Focus sessions logged (supports overruns) |
| `isCompleted` | `Bool` | `false` | Manual completion flag (moves to Done) |
| `createdAt` | `Date` | now | Creation timestamp |
| `completedAt` | `Date?` | `nil` | Timestamp when manually checked off |

### 5.3 `PomodoroSession` Schema
| Field | Type | Description |
| --- | --- | --- |
| `id` | `UUID` | Unique session identifier |
| `startedAt` | `Date` | Local wall-clock session start |
| `endedAt` | `Date` | Session completion or early-stop timestamp |
| `durationSeconds` | `Int` | Actual elapsed focused seconds (`>= 60`) |
| `plannedDurationSeconds` | `Int` | Configured target duration (including `+5 min` extensions) |
| `outcome` | `SessionOutcome` | `.completed` or `.interrupted` |
| `taskID` | `UUID?` | Optional reference to linked task |
| `taskTitleSnapshot` | `String?` | Preserved task title for historical display even after task deletion |

---

## 6. Non-Functional Requirements

| Category | Requirement |
| --- | --- |
| **Performance & Energy** | Near-0% CPU while idle. No polling timers run when the countdown is paused or idle; `AVAudioEngine` pauses/stops when silent or inactive. |
| **Memory Footprint** | Lightweight native SwiftUI/AppKit process with synthesized short PCM buffers instead of heavy decoded audio assets or web runtimes. |
| **Accessibility** | Full VoiceOver labels and hints on controls, task rows, and mascot states; crisp contrast in both macOS Light and Dark modes; full `accessibilityReduceMotion` support. |
| **Reliability & Safety** | Atomic writes (`write(..., options: .atomic)`) prevent corrupted JSON files on crash or sudden power loss; malformed files gracefully fall back to defaults without crashing. |
| **Privacy & Security** | 100% offline and local-only. Zero analytics, zero telemetry, zero outbound network requests, zero Accessibility permissions required. |

---

## 7. Testing, CI/CD & Implementation Milestones

### 7.1 Unit Test Coverage Matrix (`ChronoCoreTests`)
| Area | Key Cases Verified |
| --- | --- |
| **Timer Engine** | Start/Pause/Resume/Reset, wall-clock `endDate` accuracy, `+5 min` extend (running and paused), sleep auto-pause and manual wake resume. |
| **Cycle Calculator** | Short Break after Focus 1–3, Long Break after Focus `N`, cycle reset after Long Break, Break skip transitions. |
| **Early Stop Rules** | `< 60 s` discarded, `== 60 s` and `> 60 s` logged as `interrupted`, break stops produce no Focus records. |
| **Tasks** | Create/edit/delete, active task increment on full completion only, estimate met (`4/4`) stays open, overrun (`5/4`), deleting active task clears binding safely. |
| **Stats & Streaks** | Today totals (completed vs interrupted focus minutes), daily goal ratio, current streak across today/yesterday boundary, best streak, 7-day bucketing. |
| **Audio DSP** | Non-empty PCM generation for all 5 tick sounds (including alternating tick/tock) and all 3 chimes; finite samples strictly within `[-1.0, 1.0]`. |
| **Persistence** | Atomic save/load round-trips for settings, tasks, and sessions; `schemaVersion` decoding and graceful fallback on missing/corrupt JSON. |

### 7.2 Implementation Milestones
| Milestone | Deliverable | Exit Criteria |
| --- | --- | --- |
| **M1 — Core Engine & Storage** | `ChronoCore` models, `TimerEngine`, `CycleCalculator`, `StatsAggregator`, `JSONPersistence`, and `ChronoCoreTests`. | All core unit tests pass (`swift test`). |
| **M2 — Audio Synthesizer** | `AudioDSP` buffer synthesis for 5 ticks + 3 chimes, plus `AVAudioEngine` playback wrapper with independent volume and preview support. | DSP buffer tests pass; zero-glitch start/stop behavior implemented. |
| **M3 — Mascots & Popover UI** | 4 animated vector mascots (`Cat`, `Sprout`, `Owl`, `Tomato`), menu bar status item, translucent popover with **Timer (+ collapsible Tasks)**, **History**, and **Settings**. | Full Light/Dark vibrancy, Reduce Motion, and VoiceOver labels wired. |
| **M4 — Floating Widget & Integrations** | Detachable `NSPanel` mini-widget across Spaces, `UNUserNotificationCenter`, `SMAppService.mainApp`, Carbon `RegisterEventHotKey`, and `NSWorkspace` sleep observer. | End-to-end integration builds cleanly on macOS. |
| **M5 — Packaging & CI Verification** | `scripts/build-app.sh` and `.github/workflows/ci.yml` on `macos-latest`, pushed to `main`. | GitHub Actions passes `swift test`, builds `Chrono.app`, and uploads `Chrono.app.zip` artifact. |
