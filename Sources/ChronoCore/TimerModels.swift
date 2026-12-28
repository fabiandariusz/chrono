public enum TimerPhase: String, Codable, Sendable, CaseIterable {
    case focus
    case shortBreak
    case longBreak

    public var displayName: String {
        switch self {
        case .focus:
            return "Focus"
        case .shortBreak:
            return "Short Break"
        case .longBreak:
            return "Long Break"
        }
    }
}

public enum TimerRunState: String, Codable, Sendable, Equatable {
    case idle
    case running
    case paused
}

public struct TimerSnapshot: Sendable, Equatable {
    public let phase: TimerPhase
    public let state: TimerRunState
    public let totalSeconds: Int
    public let remainingSeconds: Int
    public let progress: Double
    public let formattedTime: String
    public let menuBarText: String?
    public let completedInCycle: Int
    public let sessionsPerLongBreak: Int

    public init(
        phase: TimerPhase,
        state: TimerRunState,
        totalSeconds: Int,
        remainingSeconds: Int,
        progress: Double,
        formattedTime: String,
        menuBarText: String?,
        completedInCycle: Int = 0,
        sessionsPerLongBreak: Int = 4
    ) {
        self.phase = phase
        self.state = state
        self.totalSeconds = totalSeconds
        self.remainingSeconds = remainingSeconds
        if progress.isNaN {
            self.progress = 0.0
        } else {
            self.progress = min(max(progress, 0.0), 1.0)
        }
        self.formattedTime = formattedTime
        self.menuBarText = menuBarText
        self.completedInCycle = completedInCycle
        self.sessionsPerLongBreak = sessionsPerLongBreak
    }

    public func menuBarDisplayText(showCountdown: Bool) -> String? {
        guard showCountdown else { return nil }
        return menuBarText
    }
}
