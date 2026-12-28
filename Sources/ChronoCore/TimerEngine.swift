import Foundation

public final class TimerEngine {
    public private(set) var phase: TimerPhase
    public private(set) var state: TimerRunState
    public private(set) var totalSeconds: Int
    public var onPhaseComplete: ((TimerPhase) -> Void)?

    private let now: () -> Date
    private var endDate: Date?
    private var pausedRemaining: TimeInterval

    public init(focusDurationSeconds: Int = 25 * 60, now: @escaping () -> Date = Date.init) {
        let clampedDuration = max(1, focusDurationSeconds)
        self.phase = .focus
        self.state = .idle
        self.totalSeconds = clampedDuration
        self.now = now
        self.endDate = nil
        self.pausedRemaining = TimeInterval(clampedDuration)
    }

    public func start() {
        switch state {
        case .idle:
            let duration = TimeInterval(totalSeconds)
            endDate = now().addingTimeInterval(duration)
            pausedRemaining = duration
            state = .running
        case .paused:
            resume()
        case .running:
            return
        }
    }

    public func pause() {
        guard state == .running, let endDate else { return }
        pausedRemaining = max(0, endDate.timeIntervalSince(now()))
        self.endDate = nil
        state = .paused
    }

    public func resume() {
        guard state == .paused else { return }
        endDate = now().addingTimeInterval(max(0, pausedRemaining))
        state = .running
    }

    public func toggleStartPause() {
        switch state {
        case .idle:
            start()
        case .running:
            pause()
        case .paused:
            resume()
        }
    }

    public func stop() {
        endDate = nil
        pausedRemaining = TimeInterval(totalSeconds)
        state = .idle
    }

    public func tick() {
        guard state == .running, let endDate else { return }
        if now() >= endDate {
            let completedPhase = phase
            self.endDate = nil
            pausedRemaining = TimeInterval(totalSeconds)
            state = .idle
            onPhaseComplete?(completedPhase)
        }
    }

    public func remainingSeconds(at date: Date? = nil) -> Int {
        let remaining = remainingTimeInterval(at: date ?? now())
        return Self.ceilSeconds(from: remaining, maxSeconds: totalSeconds)
    }

    public func snapshot(at date: Date? = nil) -> TimerSnapshot {
        let referenceDate = date ?? now()
        let remainingInterval = remainingTimeInterval(at: referenceDate)
        let remaining = Self.ceilSeconds(from: remainingInterval, maxSeconds: totalSeconds)
        let total = TimeInterval(totalSeconds)
        let rawProgress = total > 0 ? (total - remainingInterval) / total : 1.0
        let progress = min(max(rawProgress, 0.0), 1.0)
        let formatted = Self.formatMMSS(remaining)
        let menuBarText: String? = state == .idle ? nil : formatted

        return TimerSnapshot(
            phase: phase,
            state: state,
            totalSeconds: totalSeconds,
            remainingSeconds: remaining,
            progress: progress,
            formattedTime: formatted,
            menuBarText: menuBarText
        )
    }

    public static func formatMMSS(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let minutes = clamped / 60
        let secs = clamped % 60
        let minuteString = minutes < 10 ? "0\(minutes)" : "\(minutes)"
        let secondString = secs < 10 ? "0\(secs)" : "\(secs)"
        return "\(minuteString):\(secondString)"
    }

    private func remainingTimeInterval(at referenceDate: Date) -> TimeInterval {
        let total = TimeInterval(totalSeconds)
        switch state {
        case .idle:
            return total
        case .paused:
            return min(max(pausedRemaining, 0), total)
        case .running:
            guard let endDate else { return 0 }
            return min(max(endDate.timeIntervalSince(referenceDate), 0), total)
        }
    }

    private static func ceilSeconds(from interval: TimeInterval, maxSeconds: Int) -> Int {
        guard interval > 0 else { return 0 }
        return min(maxSeconds, Int(ceil(interval)))
    }
}
