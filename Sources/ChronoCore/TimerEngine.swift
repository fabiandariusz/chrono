import Foundation

public final class TimerEngine {
    public private(set) var phase: TimerPhase
    public private(set) var state: TimerRunState
    public private(set) var totalSeconds: Int
    public var completedInCycle: Int { cycleCalculator.completedFocusSessionsInCycle }
    public var sessionsPerLongBreak: Int { cycleCalculator.sessionsPerLongBreak }

    public var onPhaseComplete: ((TimerPhase) -> Void)?
    public var onPhaseTransition: ((_ from: TimerPhase, _ to: TimerPhase, _ completed: Bool, _ elapsedSeconds: Int, _ plannedSeconds: Int) -> Void)?
    public var onPhaseStopped: ((_ phase: TimerPhase, _ elapsedSeconds: Int, _ plannedSeconds: Int) -> Void)?

    private let now: () -> Date
    private var endDate: Date?
    private var pausedRemaining: TimeInterval
    private var focusDurationSeconds: Int
    private var shortBreakDurationSeconds: Int
    private var longBreakDurationSeconds: Int
    private var autoStartBreaks: Bool
    private var autoStartFocus: Bool
    private var cycleCalculator: CycleCalculator

    public init(focusDurationSeconds: Int = 25 * 60, now: @escaping () -> Date = Date.init) {
        let clampedFocus = max(1, focusDurationSeconds)
        self.phase = .focus
        self.state = .idle
        self.totalSeconds = clampedFocus
        self.now = now
        self.endDate = nil
        self.pausedRemaining = TimeInterval(clampedFocus)
        self.focusDurationSeconds = clampedFocus
        self.shortBreakDurationSeconds = 5 * 60
        self.longBreakDurationSeconds = 15 * 60
        self.autoStartBreaks = false
        self.autoStartFocus = false
        self.cycleCalculator = CycleCalculator(sessionsPerLongBreak: 4)
    }

    public init(settings: AppSettings, now: @escaping () -> Date = Date.init) {
        var clamped = settings
        clamped.clamp()
        let focusSeconds = clamped.focusMinutes * 60
        self.phase = .focus
        self.state = .idle
        self.totalSeconds = focusSeconds
        self.now = now
        self.endDate = nil
        self.pausedRemaining = TimeInterval(focusSeconds)
        self.focusDurationSeconds = focusSeconds
        self.shortBreakDurationSeconds = clamped.shortBreakMinutes * 60
        self.longBreakDurationSeconds = clamped.longBreakMinutes * 60
        self.autoStartBreaks = clamped.autoStartBreaks
        self.autoStartFocus = clamped.autoStartFocus
        self.cycleCalculator = CycleCalculator(sessionsPerLongBreak: clamped.sessionsPerLongBreak)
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
        let wasActive = (state == .running || state == .paused)
        let stoppedPhase = phase
        let planned = totalSeconds
        let elapsed = wasActive ? max(0, planned - remainingSeconds(at: now())) : 0

        endDate = nil
        totalSeconds = durationSeconds(for: phase)
        pausedRemaining = TimeInterval(totalSeconds)
        state = .idle

        if wasActive {
            onPhaseStopped?(stoppedPhase, elapsed, planned)
        }
    }

    public func extend(bySeconds seconds: Int = 300) {
        guard seconds > 0 else { return }
        let delta = TimeInterval(seconds)
        switch state {
        case .idle:
            return
        case .running:
            guard let currentEndDate = endDate else { return }
            totalSeconds += seconds
            endDate = currentEndDate.addingTimeInterval(delta)
            pausedRemaining += delta
        case .paused:
            totalSeconds += seconds
            pausedRemaining += delta
        }
    }

    public func skipPhase() {
        let currentTime = now()
        let fromPhase = phase
        let plannedSeconds = totalSeconds
        let elapsedSeconds = currentElapsedSeconds(at: currentTime)
        let nextPhase = cycleCalculator.nextPhase(after: fromPhase, completed: false)
        let nextDuration = durationSeconds(for: nextPhase)

        phase = nextPhase
        totalSeconds = nextDuration
        endDate = nil
        pausedRemaining = TimeInterval(nextDuration)
        state = .idle

        onPhaseTransition?(fromPhase, nextPhase, false, elapsedSeconds, plannedSeconds)
    }

    public func applySettings(_ settings: AppSettings) {
        var clamped = settings
        clamped.clamp()
        focusDurationSeconds = clamped.focusMinutes * 60
        shortBreakDurationSeconds = clamped.shortBreakMinutes * 60
        longBreakDurationSeconds = clamped.longBreakMinutes * 60
        autoStartBreaks = clamped.autoStartBreaks
        autoStartFocus = clamped.autoStartFocus
        cycleCalculator.sessionsPerLongBreak = clamped.sessionsPerLongBreak

        if state == .idle {
            totalSeconds = durationSeconds(for: phase)
            pausedRemaining = TimeInterval(totalSeconds)
        }
    }

    public func tick() {
        guard state == .running, let endDate else { return }
        let currentTime = now()
        guard currentTime >= endDate else { return }

        let fromPhase = phase
        let plannedSeconds = totalSeconds
        let elapsedSeconds = plannedSeconds
        let nextPhase = cycleCalculator.nextPhase(after: fromPhase, completed: true)
        let nextDuration = durationSeconds(for: nextPhase)
        let shouldAutoStart = (fromPhase == .focus && autoStartBreaks) || (fromPhase != .focus && autoStartFocus)

        phase = nextPhase
        totalSeconds = nextDuration
        pausedRemaining = TimeInterval(nextDuration)

        if shouldAutoStart {
            self.endDate = currentTime.addingTimeInterval(TimeInterval(nextDuration))
            state = .running
        } else {
            self.endDate = nil
            state = .idle
        }

        onPhaseComplete?(fromPhase)
        onPhaseTransition?(fromPhase, nextPhase, true, elapsedSeconds, plannedSeconds)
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
            menuBarText: menuBarText,
            completedInCycle: cycleCalculator.completedFocusSessionsInCycle,
            sessionsPerLongBreak: cycleCalculator.sessionsPerLongBreak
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

    private func durationSeconds(for phase: TimerPhase) -> Int {
        switch phase {
        case .focus:
            return focusDurationSeconds
        case .shortBreak:
            return shortBreakDurationSeconds
        case .longBreak:
            return longBreakDurationSeconds
        }
    }

    private func currentElapsedSeconds(at referenceDate: Date) -> Int {
        guard state != .idle else { return 0 }
        let remaining = remainingTimeInterval(at: referenceDate)
        let elapsed = TimeInterval(totalSeconds) - remaining
        return min(totalSeconds, max(0, Int(elapsed)))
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
