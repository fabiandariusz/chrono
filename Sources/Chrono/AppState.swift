import AppKit
import ChronoCore
import Foundation
import Observation
import SwiftUI

enum PopoverTab: String, CaseIterable, Identifiable {
    case timer
    case history
    case settings

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .timer:
            return "Timer"
        case .history:
            return "History"
        case .settings:
            return "Settings"
        }
    }
}

@MainActor
@Observable
final class AppState {
    private let engine: TimerEngine
    private let settingsURL: URL
    private let sessionsURL: URL
    private(set) var settings: AppSettings
    private(set) var snapshot: TimerSnapshot
    private(set) var sessions: [PomodoroSession]
    private(set) var isCelebrating: Bool = false
    var selectedTab: PopoverTab = .timer

    @ObservationIgnored
    private let audioPlayer = AudioPlayer()

    @ObservationIgnored
    private let sleepMonitor = SleepMonitor()

    let notificationService = NotificationService()
    let globalHotkeyService = GlobalHotkeyService()
    let launchAtLoginService = LaunchAtLoginService()

    @ObservationIgnored
    private var tickerTask: Task<Void, Never>?

    @ObservationIgnored
    private var tickerToken: UInt64 = 0

    @ObservationIgnored
    private var celebrationTask: Task<Void, Never>?

    @ObservationIgnored
    private var celebrationToken: UInt64 = 0

    var menuBarText: String? {
        snapshot.menuBarDisplayText(showCountdown: settings.showMenuBarCountdown)
    }

    var accentColor: Color {
        Theme.accentColor(for: snapshot.phase, mode: settings.accentMode)
    }

    var mascotState: MascotState {
        MascotState.state(from: snapshot, isCelebrating: isCelebrating)
    }

    var hotkeyError: String? {
        globalHotkeyService.statusError
    }

    init() {
        let settingsURL = JSONPersistence.defaultSupportDirectory()
            .appendingPathComponent("settings.json")
        var loadedSettings = JSONPersistence.load(
            AppSettings.self,
            from: settingsURL,
            default: AppSettings()
        )
        loadedSettings.clamp()

        let sessionsURL = StatsAggregator.defaultSessionsURL()
        let loadedSessions = JSONPersistence.load(
            [PomodoroSession].self,
            from: sessionsURL,
            default: []
        )

        let engine = TimerEngine(settings: loadedSettings)

        self.settingsURL = settingsURL
        self.sessionsURL = sessionsURL
        self.settings = loadedSettings
        self.sessions = loadedSessions
        self.engine = engine
        self.snapshot = engine.snapshot()

        engine.onPhaseTransition = { [weak self] from, to, completed, elapsedSeconds, plannedSeconds in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.handlePhaseTransition(
                    from: from,
                    to: to,
                    completed: completed,
                    elapsedSeconds: elapsedSeconds,
                    plannedSeconds: plannedSeconds
                )
            }
        }

        engine.onPhaseStopped = { [weak self] stoppedPhase, elapsedSeconds, plannedSeconds in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.handlePhaseStopped(
                    phase: stoppedPhase,
                    elapsedSeconds: elapsedSeconds,
                    plannedSeconds: plannedSeconds
                )
            }
        }

        sleepMonitor.onWillSleep = { [weak self] in
            guard let self else { return }
            if self.snapshot.state == .running {
                self.pause()
            }
        }
        sleepMonitor.start()

        globalHotkeyService.onTrigger = { [weak self] in
            guard let self else { return }
            self.toggleStartPause()
        }
        globalHotkeyService.update(
            enabled: loadedSettings.globalHotkeyEnabled,
            shortcut: loadedSettings.globalHotkey
        )

        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.notificationService.refreshStatus()
        }
    }

    func start() {
        cancelCelebration()
        notificationService.requestPermissionIfNeeded()
        engine.start()
        snapshot = engine.snapshot()
        syncTickerWithState()
        syncAudioTicking()
    }

    func pause() {
        engine.pause()
        stopTicker()
        snapshot = engine.snapshot()
        syncAudioTicking()
    }

    func resume() {
        cancelCelebration()
        engine.resume()
        snapshot = engine.snapshot()
        syncTickerWithState()
        syncAudioTicking()
    }

    func toggleStartPause() {
        switch snapshot.state {
        case .idle:
            start()
        case .running:
            pause()
        case .paused:
            resume()
        }
    }

    func stop() {
        cancelCelebration()
        engine.stop()
        stopTicker()
        snapshot = engine.snapshot()
        syncAudioTicking()
    }

    func extendFiveMinutes() {
        engine.extend(bySeconds: 300)
        snapshot = engine.snapshot()
    }

    func skipPhase() {
        cancelCelebration()
        engine.skipPhase()
        snapshot = engine.snapshot()
        syncTickerWithState()
        syncAudioTicking()
    }

    func applyPreset(_ preset: TimerPreset) {
        updateSettings { $0.applyPreset(preset) }
    }

    func updateDailyGoal(_ goal: Int) {
        updateSettings { $0.dailyGoalPomodoros = goal }
    }

    func previewTick() {
        audioPlayer.previewTick(sound: settings.tickSound, volume: settings.tickVolume)
    }

    func previewChime() {
        audioPlayer.previewChime(sound: settings.completionChime, volume: settings.chimeVolume)
    }

    func requestNotificationPermission() {
        notificationService.requestPermissionIfNeeded()
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        let previousHotkeyEnabled = settings.globalHotkeyEnabled
        let previousHotkeyShortcut = settings.globalHotkey

        var updated = settings
        mutate(&updated)
        updated.clamp()
        settings = updated
        engine.applySettings(updated)
        snapshot = engine.snapshot()
        syncTickerWithState()
        syncAudioTicking()

        if updated.globalHotkeyEnabled != previousHotkeyEnabled ||
            updated.globalHotkey != previousHotkeyShortcut {
            globalHotkeyService.update(
                enabled: updated.globalHotkeyEnabled,
                shortcut: updated.globalHotkey
            )
        }

        do {
            try JSONPersistence.save(updated, to: settingsURL)
        } catch {
            print("Chrono: failed to save settings: \(error)")
        }
    }

    func quit() {
        stopTicker()
        cancelCelebration()
        audioPlayer.stopAll()
        globalHotkeyService.unregister()
        sleepMonitor.stop()
        NSApplication.shared.terminate(nil)
    }

    private func handlePhaseTransition(
        from: TimerPhase,
        to: TimerPhase,
        completed: Bool,
        elapsedSeconds: Int,
        plannedSeconds: Int
    ) {
        snapshot = engine.snapshot()

        if let session = SessionClassifier.record(
            from: from,
            completed: completed,
            elapsedSeconds: elapsedSeconds,
            plannedDurationSeconds: plannedSeconds,
            endedAt: Date(),
            taskID: settings.activeTaskID,
            taskTitleSnapshot: nil
        ) {
            appendSession(session)
        }

        if completed {
            audioPlayer.playChime(sound: settings.completionChime, volume: settings.chimeVolume)
            notificationService.notifyPhaseComplete(
                completed: from,
                next: to,
                nextDurationMinutes: durationMinutes(for: to)
            )
            if from == .focus {
                triggerCelebration()
            }
        } else {
            cancelCelebration()
        }

        syncTickerWithState()
        syncAudioTicking()
    }

    private func handlePhaseStopped(
        phase: TimerPhase,
        elapsedSeconds: Int,
        plannedSeconds: Int
    ) {
        cancelCelebration()

        if let session = SessionClassifier.record(
            from: phase,
            completed: false,
            elapsedSeconds: elapsedSeconds,
            plannedDurationSeconds: plannedSeconds,
            endedAt: Date(),
            taskID: settings.activeTaskID,
            taskTitleSnapshot: nil
        ) {
            appendSession(session)
        }

        snapshot = engine.snapshot()
        syncAudioTicking()
    }

    private func appendSession(_ session: PomodoroSession) {
        sessions.append(session)
        do {
            try JSONPersistence.save(sessions, to: sessionsURL)
        } catch {
            print("Chrono: failed to save sessions: \(error)")
        }
    }

    private func durationMinutes(for phase: TimerPhase) -> Int {
        switch phase {
        case .focus:
            return settings.focusMinutes
        case .shortBreak:
            return settings.shortBreakMinutes
        case .longBreak:
            return settings.longBreakMinutes
        }
    }

    private func syncAudioTicking() {
        audioPlayer.syncTicking(
            isRunning: snapshot.state == .running,
            phase: snapshot.phase,
            tickSound: settings.tickSound,
            tickVolume: settings.tickVolume,
            tickDuringBreaks: settings.tickDuringBreaks
        )
    }

    private func triggerCelebration() {
        cancelCelebration()
        celebrationToken &+= 1
        let token = celebrationToken
        isCelebrating = true
        celebrationTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self, self.celebrationToken == token else {
                return
            }
            self.isCelebrating = false
            self.celebrationTask = nil
        }
    }

    private func cancelCelebration() {
        celebrationToken &+= 1
        celebrationTask?.cancel()
        celebrationTask = nil
        if isCelebrating {
            isCelebrating = false
        }
    }

    private func syncTickerWithState() {
        if snapshot.state == .running {
            if tickerTask == nil {
                startTicker()
            }
        } else {
            stopTicker()
        }
    }

    private func startTicker() {
        stopTicker()
        tickerToken &+= 1
        let token = tickerToken
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard !Task.isCancelled, let self, self.tickerToken == token else {
                    break
                }
                self.engine.tick()
                guard self.tickerToken == token else {
                    break
                }
                self.snapshot = self.engine.snapshot()
                if self.snapshot.state != .running {
                    break
                }
            }
            if let self, self.tickerToken == token {
                self.tickerTask = nil
            }
        }
    }

    private func stopTicker() {
        tickerToken &+= 1
        tickerTask?.cancel()
        tickerTask = nil
    }
}
