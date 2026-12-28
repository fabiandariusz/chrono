import AppKit
import ChronoCore
import Observation

@MainActor
@Observable
final class AppState {
    private let engine: TimerEngine
    private(set) var snapshot: TimerSnapshot

    @ObservationIgnored
    private var tickerTask: Task<Void, Never>?

    @ObservationIgnored
    private var tickerToken: UInt64 = 0

    init() {
        let engine = TimerEngine()
        self.engine = engine
        self.snapshot = engine.snapshot()
        engine.onPhaseComplete = { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.handlePhaseComplete()
            }
        }
    }

    func start() {
        engine.start()
        snapshot = engine.snapshot()
        if snapshot.state == .running {
            if tickerTask == nil {
                startTicker()
            }
        } else {
            stopTicker()
        }
    }

    func pause() {
        engine.pause()
        stopTicker()
        snapshot = engine.snapshot()
    }

    func resume() {
        engine.resume()
        snapshot = engine.snapshot()
        if snapshot.state == .running {
            if tickerTask == nil {
                startTicker()
            }
        } else {
            stopTicker()
        }
    }

    func toggleStartPause() {
        engine.toggleStartPause()
        snapshot = engine.snapshot()
        if snapshot.state == .running {
            if tickerTask == nil {
                startTicker()
            }
        } else {
            stopTicker()
        }
    }

    func stop() {
        engine.stop()
        stopTicker()
        snapshot = engine.snapshot()
    }

    func quit() {
        stopTicker()
        NSApplication.shared.terminate(nil)
    }

    private func handlePhaseComplete() {
        stopTicker()
        snapshot = engine.snapshot()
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
