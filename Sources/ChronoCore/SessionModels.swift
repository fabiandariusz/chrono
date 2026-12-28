import Foundation

public enum SessionOutcome: String, Codable, Sendable, Equatable {
    case completed
    case interrupted

    public var displayName: String {
        switch self {
        case .completed:
            return "Completed"
        case .interrupted:
            return "Interrupted"
        }
    }
}

public struct PomodoroSession: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let durationSeconds: Int
    public let plannedDurationSeconds: Int
    public let outcome: SessionOutcome
    public let taskID: UUID?
    public let taskTitleSnapshot: String?

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        durationSeconds: Int,
        plannedDurationSeconds: Int,
        outcome: SessionOutcome,
        taskID: UUID? = nil,
        taskTitleSnapshot: String? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.plannedDurationSeconds = plannedDurationSeconds
        self.outcome = outcome
        self.taskID = taskID
        self.taskTitleSnapshot = taskTitleSnapshot
    }
}

public enum SessionClassifier {
    public static let minimumInterruptedSeconds = 60

    public static func record(
        from phase: TimerPhase,
        completed: Bool,
        elapsedSeconds: Int,
        plannedDurationSeconds: Int,
        endedAt: Date,
        taskID: UUID? = nil,
        taskTitleSnapshot: String? = nil,
        id: UUID = UUID()
    ) -> PomodoroSession? {
        guard phase == .focus else {
            return nil
        }

        if completed {
            let duration = max(elapsedSeconds, 1)
            return PomodoroSession(
                id: id,
                startedAt: endedAt.addingTimeInterval(-Double(duration)),
                endedAt: endedAt,
                durationSeconds: duration,
                plannedDurationSeconds: plannedDurationSeconds,
                outcome: .completed,
                taskID: taskID,
                taskTitleSnapshot: taskTitleSnapshot
            )
        }

        guard elapsedSeconds >= minimumInterruptedSeconds else {
            return nil
        }

        return PomodoroSession(
            id: id,
            startedAt: endedAt.addingTimeInterval(-Double(elapsedSeconds)),
            endedAt: endedAt,
            durationSeconds: elapsedSeconds,
            plannedDurationSeconds: plannedDurationSeconds,
            outcome: .interrupted,
            taskID: taskID,
            taskTitleSnapshot: taskTitleSnapshot
        )
    }
}

public struct DaySummary: Sendable, Equatable, Identifiable {
    public var id: Date { dayStart }
    public let dayStart: Date
    public let label: String
    public let completedPomodoros: Int
    /// Floored whole focus minutes derived from `totalFocusSeconds / 60`.
    public let focusMinutes: Int
    public let totalFocusSeconds: Int

    public init(
        dayStart: Date,
        label: String,
        completedPomodoros: Int,
        focusMinutes: Int,
        totalFocusSeconds: Int
    ) {
        self.dayStart = dayStart
        self.label = label
        self.completedPomodoros = completedPomodoros
        self.focusMinutes = focusMinutes
        self.totalFocusSeconds = totalFocusSeconds
    }
}

public struct HistoryStats: Sendable, Equatable {
    public let todayCompletedPomodoros: Int
    public let todayFocusSeconds: Int
    /// Floored whole focus minutes derived from `todayFocusSeconds / 60`.
    public let todayFocusMinutes: Int
    public let dailyGoalPomodoros: Int
    public let dailyGoalProgress: Double
    public let currentStreak: Int
    public let bestStreak: Int
    /// Trailing 7 local calendar days ordered oldest to newest, ending today.
    public let lastSevenDays: [DaySummary]

    public init(
        todayCompletedPomodoros: Int,
        todayFocusSeconds: Int,
        todayFocusMinutes: Int,
        dailyGoalPomodoros: Int,
        dailyGoalProgress: Double,
        currentStreak: Int,
        bestStreak: Int,
        lastSevenDays: [DaySummary]
    ) {
        self.todayCompletedPomodoros = todayCompletedPomodoros
        self.todayFocusSeconds = todayFocusSeconds
        self.todayFocusMinutes = todayFocusMinutes
        self.dailyGoalPomodoros = dailyGoalPomodoros
        self.dailyGoalProgress = dailyGoalProgress
        self.currentStreak = currentStreak
        self.bestStreak = bestStreak
        self.lastSevenDays = lastSevenDays
    }
}

public enum StatsAggregator {
    private struct DayKey: Hashable {
        let era: Int
        let year: Int
        let month: Int
        let day: Int
    }

    private struct DayBucket {
        var completedPomodoros = 0
        var totalFocusSeconds = 0
    }

    public static func defaultSessionsURL() -> URL {
        JSONPersistence.defaultSupportDirectory().appendingPathComponent("sessions.json")
    }

    public static func compute(
        sessions: [PomodoroSession],
        dailyGoalPomodoros: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> HistoryStats {
        let sanitizedGoal = max(dailyGoalPomodoros, 1)
        let todayStart = calendar.startOfDay(for: now)
        let todayKey = dayKey(for: todayStart, calendar: calendar)

        var buckets: [DayKey: DayBucket] = [:]
        var qualifyingDays: [DayKey: Date] = [:]

        for session in sessions {
            let sessionDayStart = calendar.startOfDay(for: session.endedAt)
            let key = dayKey(for: sessionDayStart, calendar: calendar)
            var bucket = buckets[key] ?? DayBucket()

            switch session.outcome {
            case .completed:
                bucket.completedPomodoros += 1
                bucket.totalFocusSeconds += max(session.durationSeconds, 0)
                qualifyingDays[key] = sessionDayStart
            case .interrupted:
                if session.durationSeconds >= SessionClassifier.minimumInterruptedSeconds {
                    bucket.totalFocusSeconds += session.durationSeconds
                }
            }

            buckets[key] = bucket
        }

        let todayBucket = buckets[todayKey] ?? DayBucket()
        let todayCompleted = todayBucket.completedPomodoros
        let todayFocusSeconds = todayBucket.totalFocusSeconds
        let todayFocusMinutes = todayFocusSeconds / 60
        let dailyGoalProgress = min(max(Double(todayCompleted) / Double(sanitizedGoal), 0.0), 1.0)

        let currentStreak = computeCurrentStreak(
            qualifyingKeys: Set(qualifyingDays.keys),
            todayStart: todayStart,
            calendar: calendar
        )
        let bestStreak = computeBestStreak(
            qualifyingDays: qualifyingDays,
            calendar: calendar
        )

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.calendar = calendar
        weekdayFormatter.timeZone = calendar.timeZone
        weekdayFormatter.locale = calendar.locale ?? .current
        weekdayFormatter.dateFormat = "EEE"

        let lastSevenDays: [DaySummary] = (0..<7).reversed().compactMap { daysAgo in
            guard let rawDate = calendar.date(byAdding: .day, value: -daysAgo, to: todayStart) else {
                return nil
            }
            let dayStart = calendar.startOfDay(for: rawDate)
            let key = dayKey(for: dayStart, calendar: calendar)
            let bucket = buckets[key] ?? DayBucket()
            return DaySummary(
                dayStart: dayStart,
                label: weekdayFormatter.string(from: dayStart),
                completedPomodoros: bucket.completedPomodoros,
                focusMinutes: bucket.totalFocusSeconds / 60,
                totalFocusSeconds: bucket.totalFocusSeconds
            )
        }

        return HistoryStats(
            todayCompletedPomodoros: todayCompleted,
            todayFocusSeconds: todayFocusSeconds,
            todayFocusMinutes: todayFocusMinutes,
            dailyGoalPomodoros: sanitizedGoal,
            dailyGoalProgress: dailyGoalProgress,
            currentStreak: currentStreak,
            bestStreak: bestStreak,
            lastSevenDays: lastSevenDays
        )
    }

    private static func dayKey(for date: Date, calendar: Calendar) -> DayKey {
        let components = calendar.dateComponents([.era, .year, .month, .day], from: date)
        return DayKey(
            era: components.era ?? 1,
            year: components.year ?? 0,
            month: components.month ?? 0,
            day: components.day ?? 0
        )
    }

    private static func computeCurrentStreak(
        qualifyingKeys: Set<DayKey>,
        todayStart: Date,
        calendar: Calendar
    ) -> Int {
        let todayKey = dayKey(for: todayStart, calendar: calendar)
        var cursor: Date?

        if qualifyingKeys.contains(todayKey) {
            cursor = todayStart
        } else if let rawYesterday = calendar.date(byAdding: .day, value: -1, to: todayStart) {
            let yesterdayStart = calendar.startOfDay(for: rawYesterday)
            if qualifyingKeys.contains(dayKey(for: yesterdayStart, calendar: calendar)) {
                cursor = yesterdayStart
            }
        }

        var streak = 0
        while let currentDay = cursor {
            let key = dayKey(for: currentDay, calendar: calendar)
            guard qualifyingKeys.contains(key) else {
                break
            }
            streak += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: currentDay).map {
                calendar.startOfDay(for: $0)
            }
        }
        return streak
    }

    private static func computeBestStreak(
        qualifyingDays: [DayKey: Date],
        calendar: Calendar
    ) -> Int {
        let sortedDays = qualifyingDays.sorted { $0.value < $1.value }
        var best = 0
        var running = 0
        var previousDate: Date?

        for (key, date) in sortedDays {
            if let previous = previousDate,
               let rawExpectedNext = calendar.date(byAdding: .day, value: 1, to: previous) {
                let expectedNext = calendar.startOfDay(for: rawExpectedNext)
                if dayKey(for: expectedNext, calendar: calendar) == key {
                    running += 1
                } else {
                    running = 1
                }
            } else {
                running = 1
            }

            previousDate = date
            if running > best {
                best = running
            }
        }

        return best
    }
}
