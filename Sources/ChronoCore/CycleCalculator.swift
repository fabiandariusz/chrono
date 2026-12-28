public struct CycleCalculator: Sendable, Equatable {
    public private(set) var completedFocusSessionsInCycle: Int
    public var sessionsPerLongBreak: Int {
        didSet {
            sessionsPerLongBreak = Self.clampSessionsPerLongBreak(sessionsPerLongBreak)
        }
    }

    public init(sessionsPerLongBreak: Int = 4, completedFocusSessionsInCycle: Int = 0) {
        self.sessionsPerLongBreak = Self.clampSessionsPerLongBreak(sessionsPerLongBreak)
        self.completedFocusSessionsInCycle = max(0, completedFocusSessionsInCycle)
    }

    public mutating func nextPhase(after current: TimerPhase, completed: Bool) -> TimerPhase {
        switch current {
        case .focus:
            if completed {
                completedFocusSessionsInCycle += 1
                if completedFocusSessionsInCycle >= sessionsPerLongBreak {
                    return .longBreak
                }
                return .shortBreak
            } else {
                return .shortBreak
            }
        case .shortBreak:
            return .focus
        case .longBreak:
            completedFocusSessionsInCycle = 0
            return .focus
        }
    }

    public mutating func reset() {
        completedFocusSessionsInCycle = 0
    }

    private static func clampSessionsPerLongBreak(_ value: Int) -> Int {
        min(max(value, 1), 12)
    }
}
