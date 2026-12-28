import ChronoCore
import Foundation
import XCTest

final class StatsAndHistoryTests: XCTestCase {
    private func makeUTCCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    private func utcDate(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 12,
        _ minute: Int = 0,
        _ second: Int = 0
    ) -> Date {
        let calendar = makeUTCCalendar()
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        components.timeZone = TimeZone(secondsFromGMT: 0)
        return calendar.date(from: components)!
    }

    private func makeSession(
        outcome: SessionOutcome,
        durationSeconds: Int,
        plannedDurationSeconds: Int = 1500,
        endedAt: Date,
        taskID: UUID? = nil,
        taskTitleSnapshot: String? = nil,
        id: UUID = UUID()
    ) -> PomodoroSession {
        PomodoroSession(
            id: id,
            startedAt: endedAt.addingTimeInterval(-Double(durationSeconds)),
            endedAt: endedAt,
            durationSeconds: durationSeconds,
            plannedDurationSeconds: plannedDurationSeconds,
            outcome: outcome,
            taskID: taskID,
            taskTitleSnapshot: taskTitleSnapshot
        )
    }

    func testSessionClassifierEarlyStopAndPhaseRules() {
        let endedAt = utcDate(2026, 12, 28, 15, 30, 0)
        let taskID = UUID()
        let sessionID = UUID()

        // Short focus interruptions (< 60s) are discarded.
        XCTAssertNil(SessionClassifier.record(
            from: .focus,
            completed: false,
            elapsedSeconds: 0,
            plannedDurationSeconds: 1500,
            endedAt: endedAt
        ))
        XCTAssertNil(SessionClassifier.record(
            from: .focus,
            completed: false,
            elapsedSeconds: 59,
            plannedDurationSeconds: 1500,
            endedAt: endedAt
        ))
        XCTAssertNil(SessionClassifier.record(
            from: .focus,
            completed: false,
            elapsedSeconds: -5,
            plannedDurationSeconds: 1500,
            endedAt: endedAt
        ))

        // Exactly 60s focus interruption is logged as interrupted.
        let thresholdSession = SessionClassifier.record(
            from: .focus,
            completed: false,
            elapsedSeconds: 60,
            plannedDurationSeconds: 1500,
            endedAt: endedAt,
            taskID: taskID,
            taskTitleSnapshot: "Write specs",
            id: sessionID
        )
        XCTAssertEqual(thresholdSession?.id, sessionID)
        XCTAssertEqual(thresholdSession?.outcome, .interrupted)
        XCTAssertEqual(thresholdSession?.durationSeconds, 60)
        XCTAssertEqual(thresholdSession?.plannedDurationSeconds, 1500)
        XCTAssertEqual(thresholdSession?.endedAt, endedAt)
        XCTAssertEqual(thresholdSession?.startedAt, endedAt.addingTimeInterval(-60))
        XCTAssertEqual(thresholdSession?.taskID, taskID)
        XCTAssertEqual(thresholdSession?.taskTitleSnapshot, "Write specs")

        // > 60s focus interruption is logged as interrupted.
        let longerInterrupted = SessionClassifier.record(
            from: .focus,
            completed: false,
            elapsedSeconds: 252,
            plannedDurationSeconds: 1500,
            endedAt: endedAt
        )
        XCTAssertEqual(longerInterrupted?.outcome, .interrupted)
        XCTAssertEqual(longerInterrupted?.durationSeconds, 252)
        XCTAssertEqual(longerInterrupted?.startedAt, endedAt.addingTimeInterval(-252))

        // Completed focus session is logged as completed.
        let completedSession = SessionClassifier.record(
            from: .focus,
            completed: true,
            elapsedSeconds: 1500,
            plannedDurationSeconds: 1500,
            endedAt: endedAt,
            taskID: taskID,
            taskTitleSnapshot: "Ship Issue #5"
        )
        XCTAssertEqual(completedSession?.outcome, .completed)
        XCTAssertEqual(completedSession?.durationSeconds, 1500)
        XCTAssertEqual(completedSession?.startedAt, endedAt.addingTimeInterval(-1500))
        XCTAssertEqual(completedSession?.taskID, taskID)
        XCTAssertEqual(completedSession?.taskTitleSnapshot, "Ship Issue #5")

        // Completed focus session clamps zero elapsed seconds to at least 1s.
        let zeroElapsedCompleted = SessionClassifier.record(
            from: .focus,
            completed: true,
            elapsedSeconds: 0,
            plannedDurationSeconds: 1500,
            endedAt: endedAt
        )
        XCTAssertEqual(zeroElapsedCompleted?.outcome, .completed)
        XCTAssertEqual(zeroElapsedCompleted?.durationSeconds, 1)
        XCTAssertEqual(zeroElapsedCompleted?.startedAt, endedAt.addingTimeInterval(-1))

        // Breaks are never logged regardless of completion state or elapsed duration.
        for breakPhase in [TimerPhase.shortBreak, .longBreak] {
            for completed in [false, true] {
                for elapsed in [0, 60, 300, 900] {
                    XCTAssertNil(SessionClassifier.record(
                        from: breakPhase,
                        completed: completed,
                        elapsedSeconds: elapsed,
                        plannedDurationSeconds: 300,
                        endedAt: endedAt
                    ))
                }
            }
        }
    }

    func testStatsAggregatorTodayTotalsAndDailyGoalClamping() {
        let calendar = makeUTCCalendar()
        let now = utcDate(2026, 12, 28, 16, 0, 0)

        let sessions = [
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 28, 9, 30, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 28, 10, 30, 0)),
            makeSession(outcome: .interrupted, durationSeconds: 252, endedAt: utcDate(2026, 12, 28, 11, 15, 0)),
            // Sub-60s interrupted session crafted directly must not add focus seconds.
            makeSession(outcome: .interrupted, durationSeconds: 45, endedAt: utcDate(2026, 12, 28, 12, 0, 0))
        ]

        let stats = StatsAggregator.compute(
            sessions: sessions,
            dailyGoalPomodoros: 4,
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(stats.todayCompletedPomodoros, 2)
        XCTAssertEqual(stats.todayFocusSeconds, 3252)
        XCTAssertEqual(stats.todayFocusMinutes, 54)
        XCTAssertEqual(stats.dailyGoalPomodoros, 4)
        XCTAssertEqual(stats.dailyGoalProgress, 0.5, accuracy: 0.0001)

        // Progress clamps at 1.0 when exceeding goal.
        let exceeded = StatsAggregator.compute(
            sessions: sessions,
            dailyGoalPomodoros: 1,
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(exceeded.dailyGoalProgress, 1.0, accuracy: 0.0001)

        // Non-positive daily goal is sanitized to 1 without dividing by zero.
        let empty = StatsAggregator.compute(
            sessions: [],
            dailyGoalPomodoros: 0,
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(empty.dailyGoalPomodoros, 1)
        XCTAssertEqual(empty.dailyGoalProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(empty.todayCompletedPomodoros, 0)
        XCTAssertEqual(empty.todayFocusSeconds, 0)
        XCTAssertEqual(empty.todayFocusMinutes, 0)
        XCTAssertEqual(empty.currentStreak, 0)
        XCTAssertEqual(empty.bestStreak, 0)
        XCTAssertEqual(empty.lastSevenDays.count, 7)
    }

    func testStatsAggregatorStreaksAndInterruptedDayRules() {
        let calendar = makeUTCCalendar()
        let now = utcDate(2026, 12, 28, 18, 0, 0)

        // Active streak ending today (multiple sessions on same day count as 1 day).
        let activeToday = [
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 28, 9, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 28, 11, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 27, 14, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 26, 10, 0))
        ]
        let activeStats = StatsAggregator.compute(sessions: activeToday, dailyGoalPomodoros: 8, now: now, calendar: calendar)
        XCTAssertEqual(activeStats.currentStreak, 3)
        XCTAssertEqual(activeStats.bestStreak, 3)

        // Streak preserved from yesterday when today has 0 completed (even with interrupted session today).
        let preservedFromYesterday = [
            makeSession(outcome: .interrupted, durationSeconds: 180, endedAt: utcDate(2026, 12, 28, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 27, 14, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 26, 10, 0))
        ]
        let preservedStats = StatsAggregator.compute(sessions: preservedFromYesterday, dailyGoalPomodoros: 8, now: now, calendar: calendar)
        XCTAssertEqual(preservedStats.currentStreak, 2)
        XCTAssertEqual(preservedStats.bestStreak, 2)

        // Broken after 1-day gap (both today and yesterday lack completed sessions).
        let brokenAfterGap = [
            makeSession(outcome: .interrupted, durationSeconds: 240, endedAt: utcDate(2026, 12, 27, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 26, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 25, 10, 0))
        ]
        let brokenStats = StatsAggregator.compute(sessions: brokenAfterGap, dailyGoalPomodoros: 8, now: now, calendar: calendar)
        XCTAssertEqual(brokenStats.currentStreak, 0)
        XCTAssertEqual(brokenStats.bestStreak, 2)

        // Interrupted-only day breaks current streak and older runs; all-time best exceeds current.
        let multipleRuns = [
            // Older 4-day run (Dec 8..11)
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 8, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 9, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 10, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 11, 10, 0)),
            // Interrupted-only day (Dec 12) does not extend the 4-day run.
            makeSession(outcome: .interrupted, durationSeconds: 600, endedAt: utcDate(2026, 12, 12, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 13, 10, 0)),
            // Recent run broken by interrupted-only yesterday (Dec 27)
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 25, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 26, 10, 0)),
            makeSession(outcome: .interrupted, durationSeconds: 300, endedAt: utcDate(2026, 12, 27, 10, 0)),
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 28, 10, 0))
        ]
        let multiRunStats = StatsAggregator.compute(sessions: multipleRuns, dailyGoalPomodoros: 8, now: now, calendar: calendar)
        XCTAssertEqual(multiRunStats.currentStreak, 1)
        XCTAssertEqual(multiRunStats.bestStreak, 4)
    }

    func testLastSevenDaysBucketingAndCalendarDayBoundaries() {
        let utcCalendar = makeUTCCalendar()
        let now = utcDate(2026, 12, 28, 1, 0, 0)

        let sessions = [
            // Excluded: 1 second before the 7-day window (Dec 21 23:59:59Z)
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 21, 23, 59, 59)),
            // Included at index 0 (Dec 22 00:00:00Z, Tue)
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 22, 0, 0, 0)),
            // Included at index 5 (Dec 27 23:59:59Z, Sun)
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 27, 23, 59, 59)),
            makeSession(outcome: .interrupted, durationSeconds: 120, endedAt: utcDate(2026, 12, 27, 12, 0, 0)),
            // Included at index 6 (Dec 28 00:00:00Z, Mon)
            makeSession(outcome: .completed, durationSeconds: 1500, endedAt: utcDate(2026, 12, 28, 0, 0, 0))
        ]

        let stats = StatsAggregator.compute(sessions: sessions, dailyGoalPomodoros: 8, now: now, calendar: utcCalendar)
        XCTAssertEqual(stats.lastSevenDays.count, 7)
        XCTAssertEqual(stats.lastSevenDays.map(\.label), ["Tue", "Wed", "Thu", "Fri", "Sat", "Sun", "Mon"])
        XCTAssertEqual(stats.lastSevenDays.first?.dayStart, utcDate(2026, 12, 22, 0, 0, 0))
        XCTAssertEqual(stats.lastSevenDays.last?.dayStart, utcDate(2026, 12, 28, 0, 0, 0))

        XCTAssertEqual(stats.lastSevenDays[0].completedPomodoros, 1)
        XCTAssertEqual(stats.lastSevenDays[0].totalFocusSeconds, 1500)
        XCTAssertEqual(stats.lastSevenDays[0].focusMinutes, 25)

        XCTAssertEqual(stats.lastSevenDays[1].completedPomodoros, 0)
        XCTAssertEqual(stats.lastSevenDays[5].completedPomodoros, 1)
        XCTAssertEqual(stats.lastSevenDays[5].totalFocusSeconds, 1620)
        XCTAssertEqual(stats.lastSevenDays[5].focusMinutes, 27)

        XCTAssertEqual(stats.lastSevenDays[6].completedPomodoros, 1)
        XCTAssertEqual(stats.lastSevenDays[6].totalFocusSeconds, 1500)
        XCTAssertEqual(stats.lastSevenDays[6].focusMinutes, 25)

        // Same UTC instant shifts to the previous local day in UTC-8.
        var pstCalendar = Calendar(identifier: .gregorian)
        pstCalendar.timeZone = TimeZone(secondsFromGMT: -8 * 3600)!
        pstCalendar.locale = Locale(identifier: "en_US_POSIX")
        let pstNow = utcDate(2026, 12, 28, 12, 0, 0) // Dec 28 04:00 PST
        let earlyMorningUTC = makeSession(
            outcome: .completed,
            durationSeconds: 1500,
            endedAt: utcDate(2026, 12, 28, 3, 0, 0) // Dec 27 19:00 PST
        )
        let pstStats = StatsAggregator.compute(
            sessions: [earlyMorningUTC],
            dailyGoalPomodoros: 8,
            now: pstNow,
            calendar: pstCalendar
        )
        XCTAssertEqual(pstStats.todayCompletedPomodoros, 0)
        XCTAssertEqual(pstStats.lastSevenDays[5].completedPomodoros, 1)
        XCTAssertEqual(pstStats.lastSevenDays[6].completedPomodoros, 0)
        XCTAssertEqual(pstStats.currentStreak, 1)
    }

    func testJSONPersistenceRoundTripAndCorruptFallback() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChronoHistoryTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let sessionsURL = tempDir
            .appendingPathComponent("nested", isDirectory: true)
            .appendingPathComponent("sessions.json")

        // Missing file falls back to empty array without error.
        let missing = JSONPersistence.loadResult([PomodoroSession].self, from: sessionsURL, default: [])
        XCTAssertEqual(missing.value, [])
        XCTAssertTrue(missing.usedFallback)
        XCTAssertNil(missing.error)

        let taskID = UUID()
        let sessions = [
            makeSession(
                outcome: .completed,
                durationSeconds: 1500,
                plannedDurationSeconds: 1500,
                endedAt: utcDate(2026, 12, 28, 10, 0, 0),
                taskID: taskID,
                taskTitleSnapshot: "Refactor timer"
            ),
            makeSession(
                outcome: .interrupted,
                durationSeconds: 252,
                plannedDurationSeconds: 1500,
                endedAt: utcDate(2026, 12, 28, 11, 30, 0)
            )
        ]

        try JSONPersistence.save(sessions, to: sessionsURL)
        let loaded = JSONPersistence.loadResult([PomodoroSession].self, from: sessionsURL, default: [])
        XCTAssertEqual(loaded.value, sessions)
        XCTAssertFalse(loaded.usedFallback)
        XCTAssertNil(loaded.error)

        // Corrupt JSON falls back cleanly to empty array and reports decode error.
        try Data("[invalid json".utf8).write(to: sessionsURL, options: .atomic)
        let corrupt = JSONPersistence.loadResult([PomodoroSession].self, from: sessionsURL, default: [])
        XCTAssertEqual(corrupt.value, [])
        XCTAssertTrue(corrupt.usedFallback)
        XCTAssertNotNil(corrupt.error)

        // Default URL points at Chrono/sessions.json.
        let defaultURL = StatsAggregator.defaultSessionsURL()
        XCTAssertEqual(defaultURL.lastPathComponent, "sessions.json")
        XCTAssertEqual(defaultURL.deletingLastPathComponent().lastPathComponent, "Chrono")
    }
}
