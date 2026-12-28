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
    private let tasksURL: URL
    private(set) var settings: AppSettings
    private(set) var snapshot: TimerSnapshot
    private(set) var sessions: [PomodoroSession]
    private(set) var tasks: [TaskItem]
    private(set) var isCelebrating: Bool = false
    var selectedTab: PopoverTab = .timer

    @ObservationIgnored
    private let audioPlayer = AudioPlayer()

    @ObservationIgnored
    private let sleepMonitor = SleepMonitor()

    @ObservationIgnored
    private var floatingWidgetController: FloatingWidgetController?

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

    @ObservationIgnored
    private var widgetOriginSaveTask: Task<Void, Never>?

    @ObservationIgnored
    private var widgetOriginSaveToken: UInt64 = 0

    var menuBarText: String? {
        snapshot.menuBarDisplayText(showCountdown: settings.showMenuBarCountdown)
    }

    var accentColor: Color {
        Theme.accentColor(for: snapshot.phase, mode: settings.accentMode)
    }

    var mascotState: MascotState {
        MascotState.state(from: snapshot, isCelebrating: isCelebrating)
    }

    var activeTask: TaskItem? {
        guard let activeTaskID = settings.activeTaskID else { return nil }
        return tasks.first { $0.id == activeTaskID && !$0.isCompleted }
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

        let tasksURL = TaskManager.defaultTasksURL()
        let loadedTasks = JSONPersistence.load(
            [TaskItem].self,
            from: tasksURL,
            default: []
        )

        var didSanitizeActiveTask = false
        if let activeTaskID = loadedSettings.activeTaskID,
           !loadedTasks.contains(where: { $0.id == activeTaskID && !$0.isCompleted }) {
            loadedSettings.activeTaskID = nil
            didSanitizeActiveTask = true
        }

        let engine = TimerEngine(settings: loadedSettings)

        self.settingsURL = settingsURL
        self.sessionsURL = sessionsURL
        self.tasksURL = tasksURL
        self.settings = loadedSettings
        self.sessions = loadedSessions
        self.tasks = loadedTasks
        self.engine = engine
        self.snapshot = engine.snapshot()

        if didSanitizeActiveTask {
            persistSettings()
        }

        self.floatingWidgetController = FloatingWidgetController(appState: self) { [weak self] origin in
            guard let self else { return }
            self.scheduleWidgetOriginSave(origin)
        }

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

    func addTask(title: String, estimatedPomodoros: Int) {
        var updated = tasks
        guard TaskManager.addTask(
            title: title,
            estimatedPomodoros: estimatedPomodoros,
            to: &updated
        ) != nil else {
            return
        }
        tasks = updated
        persistTasks()
    }

    func selectTask(_ id: UUID?) {
        if let id,
           !tasks.contains(where: { $0.id == id && !$0.isCompleted }) {
            return
        }
        guard settings.activeTaskID != id else { return }
        settings.activeTaskID = id
        persistSettings()
    }

    func toggleTaskComplete(_ id: UUID) {
        var updatedTasks = tasks
        var activeID = settings.activeTaskID
        TaskManager.toggleCompleted(id: id, in: &updatedTasks, activeTaskID: &activeID)
        tasks = updatedTasks
        persistTasks()
        if activeID != settings.activeTaskID {
            settings.activeTaskID = activeID
            persistSettings()
        }
    }

    func editTask(id: UUID, title: String, estimatedPomodoros: Int) {
        var updated = tasks
        TaskManager.updateTask(
            id: id,
            title: title,
            estimatedPomodoros: estimatedPomodoros,
            in: &updated
        )
        guard updated != tasks else { return }
        tasks = updated
        persistTasks()
    }

    func deleteTask(_ id: UUID) {
        var updatedTasks = tasks
        var activeID = settings.activeTaskID
        TaskManager.deleteTask(id: id, in: &updatedTasks, activeTaskID: &activeID)
        tasks = updatedTasks
        persistTasks()
        if activeID != settings.activeTaskID {
            settings.activeTaskID = activeID
            persistSettings()
        }
    }

    func clearCompletedTasks() {
        var updated = tasks
        TaskManager.clearCompleted(from: &updated)
        guard updated != tasks else { return }
        tasks = updated
        persistTasks()
    }

    func setTasksDrawerExpanded(_ expanded: Bool) {
        guard settings.tasksDrawerExpanded != expanded else { return }
        settings.tasksDrawerExpanded = expanded
        persistSettings()
    }

    func toggleFloatingWidget() {
        floatingWidgetController?.toggle(savedOrigin: settings.floatingWidgetOrigin)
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

        persistSettings()
    }

    func quit() {
        stopTicker()
        cancelCelebration()
        if widgetOriginSaveTask != nil {
            widgetOriginSaveToken &+= 1
            widgetOriginSaveTask?.cancel()
            widgetOriginSaveTask = nil
            persistSettings()
        }
        floatingWidgetController?.hide()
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

        let taskSnapshot = TaskManager.activeTaskSnapshot(for: settings.activeTaskID, in: tasks)

        if let session = SessionClassifier.record(
            from: from,
            completed: completed,
            elapsedSeconds: elapsedSeconds,
            plannedDurationSeconds: plannedSeconds,
            endedAt: Date(),
            taskID: taskSnapshot?.id,
            taskTitleSnapshot: taskSnapshot?.title
        ) {
            appendSession(session)
        }

        if from == .focus && completed {
            var updatedTasks = tasks
            TaskManager.recordCompletedFocus(forActiveTaskID: settings.activeTaskID, in: &updatedTasks)
            if updatedTasks != tasks {
                tasks = updatedTasks
                persistTasks()
            }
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

        let taskSnapshot = TaskManager.activeTaskSnapshot(for: settings.activeTaskID, in: tasks)

        if let session = SessionClassifier.record(
            from: phase,
            completed: false,
            elapsedSeconds: elapsedSeconds,
            plannedDurationSeconds: plannedSeconds,
            endedAt: Date(),
            taskID: taskSnapshot?.id,
            taskTitleSnapshot: taskSnapshot?.title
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

    private func persistSettings() {
        do {
            try JSONPersistence.save(settings, to: settingsURL)
        } catch {
            print("Chrono: failed to save settings: \(error)")
        }
    }

    private func persistTasks() {
        do {
            try JSONPersistence.save(tasks, to: tasksURL)
        } catch {
            print("Chrono: failed to save tasks: \(error)")
        }
    }

    private func scheduleWidgetOriginSave(_ origin: CodablePoint) {
        settings.floatingWidgetOrigin = origin
        widgetOriginSaveToken &+= 1
        let token = widgetOriginSaveToken
        widgetOriginSaveTask?.cancel()
        widgetOriginSaveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let self, self.widgetOriginSaveToken == token else {
                return
            }
            self.widgetOriginSaveTask = nil
            self.persistSettings()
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
