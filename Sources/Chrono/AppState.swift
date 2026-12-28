import AppKit
import ChronoCore
import Foundation
import Observation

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
    private(set) var settings: AppSettings
    private(set) var snapshot: TimerSnapshot
    var selectedTab: PopoverTab = .timer

    @ObservationIgnored
    private var tickerTask: Task<Void, Never>?

    @ObservationIgnored
    private var tickerToken: UInt64 = 0

    var menuBarText: String? {
        snapshot.menuBarDisplayText(showCountdown: settings.showMenuBarCountdown)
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
        let engine = TimerEngine(settings: loadedSettings)

        self.settingsURL = settingsURL
        self.settings = loadedSettings
        self.engine = engine
        self.snapshot = engine.snapshot()

        engine.onPhaseTransition = { [weak self] _, _, _, _, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.handlePhaseTransition()
            }
        }
    }

    func start() {
        engine.start()
        snapshot = engine.snapshot()
        syncTickerWithState()
    }

    func pause() {
        engine.pause()
        stopTicker()
        snapshot = engine.snapshot()
    }

    func resume() {
        engine.resume()
        snapshot = engine.snapshot()
        syncTickerWithState()
    }

    func toggleStartPause() {
        engine.toggleStartPause()
        snapshot = engine.snapshot()
        syncTickerWithState()
    }

    func stop() {
        engine.stop()
        stopTicker()
        snapshot = engine.snapshot()
    }

    func extendFiveMinutes() {
        engine.extend(bySeconds: 300)
        snapshot = engine.snapshot()
    }

    func skipPhase() {
        engine.skipPhase()
        snapshot = engine.snapshot()
        syncTickerWithState()
    }

    func applyPreset(_ preset: TimerPreset) {
        updateSettings { $0.applyPreset(preset) }
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var updated = settings
        mutate(&updated)
        updated.clamp()
        settings = updated
        engine.applySettings(updated)
        snapshot = engine.snapshot()
        syncTickerWithState()
        do {
            try JSONPersistence.save(updated, to: settingsURL)
        } catch {
            print("Chrono: failed to save settings: \(error)")
        }
    }

    func quit() {
        stopTicker()
        NSApplication.shared.terminate(nil)
    }

    private func handlePhaseTransition() {
        snapshot = engine.snapshot()
        syncTickerWithState()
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
