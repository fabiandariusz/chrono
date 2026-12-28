import ChronoCore
import XCTest

private final class TestClock {
    var currentDate: Date

    init(start: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        self.currentDate = start
    }

    func advance(by seconds: TimeInterval) {
        currentDate = currentDate.addingTimeInterval(seconds)
    }
}

private struct TransitionRecord: Equatable {
    let from: TimerPhase
    let to: TimerPhase
    let completed: Bool
    let elapsedSeconds: Int
    let plannedSeconds: Int
}

final class TimerEngineTests: XCTestCase {
    func testInitialIdleStateAndDurationClamping() {
        let clock = TestClock()
        let engine = TimerEngine(now: { clock.currentDate })

        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.totalSeconds, 25 * 60)
        XCTAssertEqual(engine.completedInCycle, 0)
        XCTAssertEqual(engine.sessionsPerLongBreak, 4)

        let snapshot = engine.snapshot()
        XCTAssertEqual(snapshot.phase, .focus)
        XCTAssertEqual(snapshot.state, .idle)
        XCTAssertEqual(snapshot.totalSeconds, 25 * 60)
        XCTAssertEqual(snapshot.remainingSeconds, 25 * 60)
        XCTAssertEqual(snapshot.progress, 0.0)
        XCTAssertEqual(snapshot.formattedTime, "25:00")
        XCTAssertNil(snapshot.menuBarText)
        XCTAssertEqual(snapshot.completedInCycle, 0)
        XCTAssertEqual(snapshot.sessionsPerLongBreak, 4)

        let zeroEngine = TimerEngine(focusDurationSeconds: 0, now: { clock.currentDate })
        XCTAssertEqual(zeroEngine.totalSeconds, 1)
        XCTAssertEqual(zeroEngine.snapshot().formattedTime, "00:01")

        let negativeEngine = TimerEngine(focusDurationSeconds: -42, now: { clock.currentDate })
        XCTAssertEqual(negativeEngine.totalSeconds, 1)
        XCTAssertEqual(negativeEngine.snapshot().formattedTime, "00:01")

        XCTAssertEqual(TimerPhase.allCases, [.focus, .shortBreak, .longBreak])
        XCTAssertEqual(TimerPhase.focus.displayName, "Focus")
        XCTAssertEqual(TimerPhase.shortBreak.displayName, "Short Break")
        XCTAssertEqual(TimerPhase.longBreak.displayName, "Long Break")
    }

    func testStartUsesWallClockCountdownWithoutDrift() {
        let clock = TestClock()
        let startDate = clock.currentDate
        let engine = TimerEngine(focusDurationSeconds: 25 * 60, now: { clock.currentDate })

        engine.start()
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.snapshot().menuBarText, "25:00")
        XCTAssertEqual(engine.snapshot().remainingSeconds, 1500)
        XCTAssertEqual(engine.snapshot().progress, 0.0, accuracy: 1e-9)

        // 24:59.1 remaining rounds up via ceil to 25:00 until the second boundary is crossed.
        clock.advance(by: 0.9)
        XCTAssertEqual(engine.remainingSeconds(), 1500)
        XCTAssertEqual(engine.snapshot().formattedTime, "25:00")
        XCTAssertEqual(engine.snapshot().menuBarText, "25:00")

        // Calling start() while already running must be a no-op and not shift endDate.
        engine.start()

        clock.advance(by: 0.1)
        XCTAssertEqual(engine.remainingSeconds(), 1499)
        XCTAssertEqual(engine.snapshot().formattedTime, "24:59")

        // Simulate a large wall-clock jump (e.g. system sleep).
        clock.advance(by: 1249.0)
        let jumpedSnapshot = engine.snapshot()
        XCTAssertEqual(jumpedSnapshot.remainingSeconds, 250)
        XCTAssertEqual(jumpedSnapshot.formattedTime, "04:10")
        XCTAssertEqual(jumpedSnapshot.menuBarText, "04:10")
        XCTAssertEqual(jumpedSnapshot.progress, 1250.0 / 1500.0, accuracy: 1e-9)

        // Explicit snapshot(at:) reads cleanly without mutating engine state.
        let futureSnapshot = engine.snapshot(at: startDate.addingTimeInterval(1499.2))
        XCTAssertEqual(futureSnapshot.remainingSeconds, 1)
        XCTAssertEqual(futureSnapshot.formattedTime, "00:01")
        XCTAssertEqual(engine.remainingSeconds(), 250)
    }

    func testPauseFreezesRemainingAndResumeContinuesAccurately() {
        let clock = TestClock()
        let engine = TimerEngine(focusDurationSeconds: 100, now: { clock.currentDate })

        // Pausing while idle is a no-op.
        engine.pause()
        XCTAssertEqual(engine.state, .idle)

        engine.start()
        clock.advance(by: 24.4)
        XCTAssertEqual(engine.remainingSeconds(), 76)

        engine.pause()
        XCTAssertEqual(engine.state, .paused)
        XCTAssertEqual(engine.remainingSeconds(), 76)
        XCTAssertEqual(engine.snapshot().menuBarText, "01:16")

        // Arbitrary clock jump while paused must not change remaining time or fire completion.
        var didComplete = false
        engine.onPhaseComplete = { _ in didComplete = true }
        clock.advance(by: 3600)
        engine.tick()
        XCTAssertFalse(didComplete)
        XCTAssertEqual(engine.state, .paused)
        XCTAssertEqual(engine.remainingSeconds(), 76)
        XCTAssertEqual(engine.snapshot().menuBarText, "01:16")

        engine.resume()
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.remainingSeconds(), 76)

        // Calling resume() while already running must be a no-op.
        engine.resume()

        clock.advance(by: 75.5)
        XCTAssertEqual(engine.remainingSeconds(), 1)
        XCTAssertEqual(engine.snapshot().formattedTime, "00:01")

        clock.advance(by: 0.1)
        XCTAssertEqual(engine.remainingSeconds(), 0)
        XCTAssertEqual(engine.snapshot().formattedTime, "00:00")
        XCTAssertEqual(engine.snapshot().progress, 1.0, accuracy: 1e-9)

        engine.tick()
        XCTAssertTrue(didComplete)
        XCTAssertEqual(engine.phase, .shortBreak)
        XCTAssertEqual(engine.state, .idle)

        // Calling start() while paused resumes from paused remaining time.
        let resumeEngine = TimerEngine(focusDurationSeconds: 100, now: { clock.currentDate })
        resumeEngine.start()
        clock.advance(by: 40)
        resumeEngine.pause()
        XCTAssertEqual(resumeEngine.remainingSeconds(), 60)
        clock.advance(by: 300)
        resumeEngine.start()
        XCTAssertEqual(resumeEngine.state, .running)
        XCTAssertEqual(resumeEngine.remainingSeconds(), 60)
    }

    func testToggleStartPauseTransitions() {
        let clock = TestClock()
        let engine = TimerEngine(focusDurationSeconds: 1500, now: { clock.currentDate })

        XCTAssertEqual(engine.state, .idle)

        engine.toggleStartPause()
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.snapshot().menuBarText, "25:00")

        clock.advance(by: 10)
        engine.toggleStartPause()
        XCTAssertEqual(engine.state, .paused)
        XCTAssertEqual(engine.remainingSeconds(), 1490)
        XCTAssertEqual(engine.snapshot().menuBarText, "24:50")

        clock.advance(by: 500)
        XCTAssertEqual(engine.remainingSeconds(), 1490)

        engine.toggleStartPause()
        XCTAssertEqual(engine.state, .running)
        clock.advance(by: 5)
        XCTAssertEqual(engine.remainingSeconds(), 1485)
    }

    func testStopResetsCurrentPhaseToIdleWithoutChangingPhase() {
        let clock = TestClock()
        let engine = TimerEngine(focusDurationSeconds: 1500, now: { clock.currentDate })
        var stoppedRecords: [(phase: TimerPhase, elapsed: Int, planned: Int)] = []
        engine.onPhaseStopped = { phase, elapsed, planned in
            stoppedRecords.append((phase, elapsed, planned))
        }

        // Stopping from idle must not fire onPhaseStopped.
        engine.stop()
        XCTAssertTrue(stoppedRecords.isEmpty)

        engine.start()
        clock.advance(by: 300)
        XCTAssertEqual(engine.remainingSeconds(), 1200)
        XCTAssertEqual(engine.snapshot().menuBarText, "20:00")

        engine.stop()
        let stoppedFromRunning = engine.snapshot()
        XCTAssertEqual(stoppedFromRunning.phase, .focus)
        XCTAssertEqual(stoppedFromRunning.state, .idle)
        XCTAssertEqual(stoppedFromRunning.remainingSeconds, 1500)
        XCTAssertEqual(stoppedFromRunning.progress, 0.0)
        XCTAssertEqual(stoppedFromRunning.formattedTime, "25:00")
        XCTAssertNil(stoppedFromRunning.menuBarText)
        XCTAssertEqual(stoppedRecords.count, 1)
        XCTAssertEqual(stoppedRecords[0].phase, .focus)
        XCTAssertEqual(stoppedRecords[0].elapsed, 300)
        XCTAssertEqual(stoppedRecords[0].planned, 1500)

        engine.start()
        clock.advance(by: 60)
        engine.extend(bySeconds: 300)
        engine.pause()
        clock.advance(by: 600)
        engine.stop()
        let stoppedFromPaused = engine.snapshot()
        XCTAssertEqual(stoppedFromPaused.phase, .focus)
        XCTAssertEqual(stoppedFromPaused.state, .idle)
        XCTAssertEqual(stoppedFromPaused.remainingSeconds, 1500)
        XCTAssertEqual(stoppedFromPaused.progress, 0.0)
        XCTAssertNil(stoppedFromPaused.menuBarText)
        XCTAssertEqual(stoppedRecords.count, 2)
        XCTAssertEqual(stoppedRecords[1].phase, .focus)
        XCTAssertEqual(stoppedRecords[1].elapsed, 60)
        XCTAssertEqual(stoppedRecords[1].planned, 1800)

        // Repeated stop while idle must not fire again.
        engine.stop()
        XCTAssertEqual(stoppedRecords.count, 2)
    }

    func testCompletionFiresCallbackExactlyOnce() {
        let clock = TestClock()
        let engine = TimerEngine(focusDurationSeconds: 10, now: { clock.currentDate })
        var completedPhases: [TimerPhase] = []
        var snapshotDuringCallback: TimerSnapshot?

        engine.onPhaseComplete = { phase in
            completedPhases.append(phase)
            snapshotDuringCallback = engine.snapshot()
        }

        engine.start()
        clock.advance(by: 9.9)
        engine.tick()
        XCTAssertTrue(completedPhases.isEmpty)
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.remainingSeconds(), 1)

        clock.advance(by: 0.1)
        engine.tick()
        XCTAssertEqual(completedPhases, [.focus])
        XCTAssertEqual(engine.phase, .shortBreak)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.totalSeconds, 5 * 60)
        XCTAssertEqual(engine.remainingSeconds(), 5 * 60)
        XCTAssertEqual(engine.completedInCycle, 1)
        XCTAssertNil(engine.snapshot().menuBarText)
        XCTAssertEqual(snapshotDuringCallback?.phase, .shortBreak)
        XCTAssertEqual(snapshotDuringCallback?.state, .idle)
        XCTAssertNil(snapshotDuringCallback?.menuBarText)

        // Repeated ticks after completion must not re-fire the callback.
        clock.advance(by: 100)
        engine.tick()
        engine.tick()
        engine.tick()
        XCTAssertEqual(completedPhases, [.focus])
    }

    func testFullCycleProgressionAndResetAfterLongBreak() {
        let clock = TestClock()
        let settings = AppSettings(
            focusMinutes: 1,
            shortBreakMinutes: 1,
            longBreakMinutes: 2,
            sessionsPerLongBreak: 4
        )
        let engine = TimerEngine(settings: settings, now: { clock.currentDate })
        var transitions: [TransitionRecord] = []
        engine.onPhaseTransition = { from, to, completed, elapsed, planned in
            transitions.append(
                TransitionRecord(
                    from: from,
                    to: to,
                    completed: completed,
                    elapsedSeconds: elapsed,
                    plannedSeconds: planned
                )
            )
        }

        for session in 1...3 {
            XCTAssertEqual(engine.phase, .focus)
            engine.start()
            clock.advance(by: 60)
            engine.tick()

            XCTAssertEqual(engine.phase, .shortBreak)
            XCTAssertEqual(engine.state, .idle)
            XCTAssertEqual(engine.completedInCycle, session)
            XCTAssertEqual(engine.totalSeconds, 60)

            engine.start()
            clock.advance(by: 60)
            engine.tick()

            XCTAssertEqual(engine.phase, .focus)
            XCTAssertEqual(engine.state, .idle)
            XCTAssertEqual(engine.completedInCycle, session)
        }

        // 4th completed focus transitions to long break while keeping all 4 cycle dots filled.
        engine.start()
        clock.advance(by: 60)
        engine.tick()
        XCTAssertEqual(engine.phase, .longBreak)
        XCTAssertEqual(engine.completedInCycle, 4)
        XCTAssertEqual(engine.sessionsPerLongBreak, 4)
        XCTAssertEqual(engine.totalSeconds, 120)

        // Completing long break resets cycle counter to 0 and returns to focus.
        engine.start()
        clock.advance(by: 120)
        engine.tick()
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.completedInCycle, 0)
        XCTAssertEqual(engine.totalSeconds, 60)

        XCTAssertEqual(transitions.count, 8)
        XCTAssertEqual(
            transitions[6],
            TransitionRecord(from: .focus, to: .longBreak, completed: true, elapsedSeconds: 60, plannedSeconds: 60)
        )
        XCTAssertEqual(
            transitions[7],
            TransitionRecord(from: .longBreak, to: .focus, completed: true, elapsedSeconds: 120, plannedSeconds: 120)
        )
    }

    func testExtendInRunningAndPausedStatesAndNoOpsWhenIdle() {
        let clock = TestClock()
        let engine = TimerEngine(focusDurationSeconds: 1500, now: { clock.currentDate })
        var recordedTransition: TransitionRecord?
        engine.onPhaseTransition = { from, to, completed, elapsed, planned in
            recordedTransition = TransitionRecord(
                from: from,
                to: to,
                completed: completed,
                elapsedSeconds: elapsed,
                plannedSeconds: planned
            )
        }

        // Extending while idle is a no-op.
        engine.extend()
        XCTAssertEqual(engine.totalSeconds, 1500)
        XCTAssertEqual(engine.remainingSeconds(), 1500)

        engine.start()
        clock.advance(by: 100)
        engine.extend()
        XCTAssertEqual(engine.totalSeconds, 1800)
        XCTAssertEqual(engine.remainingSeconds(), 1700)

        // Non-positive extensions are ignored.
        engine.extend(bySeconds: 0)
        engine.extend(bySeconds: -60)
        XCTAssertEqual(engine.totalSeconds, 1800)
        XCTAssertEqual(engine.remainingSeconds(), 1700)

        engine.pause()
        engine.extend(bySeconds: 300)
        XCTAssertEqual(engine.totalSeconds, 2100)
        XCTAssertEqual(engine.remainingSeconds(), 2000)

        clock.advance(by: 500)
        XCTAssertEqual(engine.remainingSeconds(), 2000)

        engine.resume()
        clock.advance(by: 2000)
        engine.tick()
        XCTAssertEqual(
            recordedTransition,
            TransitionRecord(from: .focus, to: .shortBreak, completed: true, elapsedSeconds: 2100, plannedSeconds: 2100)
        )

        // Stop after extending resets totalSeconds back to configured phase duration.
        engine.start()
        engine.extend()
        XCTAssertEqual(engine.totalSeconds, 600)
        engine.stop()
        XCTAssertEqual(engine.phase, .shortBreak)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.totalSeconds, 300)
    }

    func testSkipPhaseDoesNotIncrementCycleAndReportsElapsed() {
        let clock = TestClock()
        let engine = TimerEngine(settings: AppSettings(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, sessionsPerLongBreak: 1), now: { clock.currentDate })
        var transitions: [TransitionRecord] = []
        var completedCount = 0

        engine.onPhaseComplete = { _ in completedCount += 1 }
        engine.onPhaseTransition = { from, to, completed, elapsed, planned in
            transitions.append(
                TransitionRecord(
                    from: from,
                    to: to,
                    completed: completed,
                    elapsedSeconds: elapsed,
                    plannedSeconds: planned
                )
            )
        }

        engine.start()
        clock.advance(by: 65)
        engine.skipPhase()
        XCTAssertEqual(completedCount, 0)
        XCTAssertEqual(engine.phase, .shortBreak)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.completedInCycle, 0)
        XCTAssertEqual(engine.totalSeconds, 300)

        engine.skipPhase()
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.completedInCycle, 0)

        // Complete 1 focus session with sessionsPerLongBreak == 1 -> enters longBreak.
        engine.start()
        clock.advance(by: 1500)
        engine.tick()
        XCTAssertEqual(completedCount, 1)
        XCTAssertEqual(engine.phase, .longBreak)
        XCTAssertEqual(engine.completedInCycle, 1)

        // Skipping longBreak resets cycle counter to 0 and returns to focus.
        engine.skipPhase()
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.completedInCycle, 0)

        XCTAssertEqual(
            transitions[0],
            TransitionRecord(from: .focus, to: .shortBreak, completed: false, elapsedSeconds: 65, plannedSeconds: 1500)
        )
        XCTAssertEqual(
            transitions[1],
            TransitionRecord(from: .shortBreak, to: .focus, completed: false, elapsedSeconds: 0, plannedSeconds: 300)
        )
        XCTAssertEqual(
            transitions[3],
            TransitionRecord(from: .longBreak, to: .focus, completed: false, elapsedSeconds: 0, plannedSeconds: 900)
        )
    }

    func testAutoStartBreaksAndFocusBehavior() {
        let clock = TestClock()

        // Default off: neither break nor focus auto-starts.
        let manualEngine = TimerEngine(
            settings: AppSettings(focusMinutes: 1, shortBreakMinutes: 1, longBreakMinutes: 1),
            now: { clock.currentDate }
        )
        manualEngine.start()
        clock.advance(by: 60)
        manualEngine.tick()
        XCTAssertEqual(manualEngine.phase, .shortBreak)
        XCTAssertEqual(manualEngine.state, .idle)

        // autoStartBreaks only: focus -> running break, break -> idle focus.
        let autoBreakEngine = TimerEngine(
            settings: AppSettings(focusMinutes: 1, shortBreakMinutes: 1, longBreakMinutes: 1, autoStartBreaks: true, autoStartFocus: false),
            now: { clock.currentDate }
        )
        autoBreakEngine.start()
        clock.advance(by: 60)
        autoBreakEngine.tick()
        XCTAssertEqual(autoBreakEngine.phase, .shortBreak)
        XCTAssertEqual(autoBreakEngine.state, .running)
        XCTAssertEqual(autoBreakEngine.remainingSeconds(), 60)

        clock.advance(by: 60)
        autoBreakEngine.tick()
        XCTAssertEqual(autoBreakEngine.phase, .focus)
        XCTAssertEqual(autoBreakEngine.state, .idle)

        // autoStartFocus only: focus -> idle break, break -> running focus.
        let autoFocusEngine = TimerEngine(
            settings: AppSettings(focusMinutes: 1, shortBreakMinutes: 1, longBreakMinutes: 1, autoStartBreaks: false, autoStartFocus: true),
            now: { clock.currentDate }
        )
        autoFocusEngine.start()
        clock.advance(by: 60)
        autoFocusEngine.tick()
        XCTAssertEqual(autoFocusEngine.phase, .shortBreak)
        XCTAssertEqual(autoFocusEngine.state, .idle)

        autoFocusEngine.start()
        clock.advance(by: 60)
        autoFocusEngine.tick()
        XCTAssertEqual(autoFocusEngine.phase, .focus)
        XCTAssertEqual(autoFocusEngine.state, .running)
        XCTAssertEqual(autoFocusEngine.remainingSeconds(), 60)
    }

    func testApplySettingsUpdatesIdleImmediatelyAndDefersRunningDuration() {
        let clock = TestClock()
        var settings = AppSettings()
        let engine = TimerEngine(settings: settings, now: { clock.currentDate })

        settings.applyPreset(.deepWork)
        settings.sessionsPerLongBreak = 3
        engine.applySettings(settings)
        XCTAssertEqual(engine.totalSeconds, 50 * 60)
        XCTAssertEqual(engine.remainingSeconds(), 50 * 60)
        XCTAssertEqual(engine.sessionsPerLongBreak, 3)

        engine.start()
        clock.advance(by: 60)

        settings.applyPreset(.ultradian)
        settings.sessionsPerLongBreak = 2
        engine.applySettings(settings)
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.totalSeconds, 50 * 60)
        XCTAssertEqual(engine.remainingSeconds(), 49 * 60)
        XCTAssertEqual(engine.sessionsPerLongBreak, 2)

        engine.stop()
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.totalSeconds, 90 * 60)
        XCTAssertEqual(engine.remainingSeconds(), 90 * 60)
    }

    func testMenuBarDisplayTextRespectsShowCountdown() {
        let idleSnapshot = TimerSnapshot(
            phase: .focus,
            state: .idle,
            totalSeconds: 1500,
            remainingSeconds: 1500,
            progress: 0.0,
            formattedTime: "25:00",
            menuBarText: nil
        )
        XCTAssertNil(idleSnapshot.menuBarDisplayText(showCountdown: true))
        XCTAssertNil(idleSnapshot.menuBarDisplayText(showCountdown: false))

        let runningSnapshot = TimerSnapshot(
            phase: .focus,
            state: .running,
            totalSeconds: 1500,
            remainingSeconds: 1499,
            progress: 1.0 / 1500.0,
            formattedTime: "24:59",
            menuBarText: "24:59"
        )
        XCTAssertEqual(runningSnapshot.menuBarDisplayText(showCountdown: true), "24:59")
        XCTAssertNil(runningSnapshot.menuBarDisplayText(showCountdown: false))

        let pausedSnapshot = TimerSnapshot(
            phase: .shortBreak,
            state: .paused,
            totalSeconds: 300,
            remainingSeconds: 120,
            progress: 0.6,
            formattedTime: "02:00",
            menuBarText: "02:00"
        )
        XCTAssertEqual(pausedSnapshot.menuBarDisplayText(showCountdown: true), "02:00")
        XCTAssertNil(pausedSnapshot.menuBarDisplayText(showCountdown: false))
    }

    func testProgressClampingAndFormatMMSSEdgeCases() {
        XCTAssertEqual(TimerEngine.formatMMSS(0), "00:00")
        XCTAssertEqual(TimerEngine.formatMMSS(59), "00:59")
        XCTAssertEqual(TimerEngine.formatMMSS(60), "01:00")
        XCTAssertEqual(TimerEngine.formatMMSS(249), "04:09")
        XCTAssertEqual(TimerEngine.formatMMSS(1500), "25:00")
        XCTAssertEqual(TimerEngine.formatMMSS(5400), "90:00")
        XCTAssertEqual(TimerEngine.formatMMSS(10800), "180:00")
        XCTAssertEqual(TimerEngine.formatMMSS(-5), "00:00")

        let clock = TestClock()
        let startDate = clock.currentDate
        let engine = TimerEngine(focusDurationSeconds: 100, now: { clock.currentDate })
        engine.start()

        let beforeStart = engine.snapshot(at: startDate.addingTimeInterval(-50))
        XCTAssertEqual(beforeStart.progress, 0.0)
        XCTAssertEqual(beforeStart.remainingSeconds, 100)

        let afterEnd = engine.snapshot(at: startDate.addingTimeInterval(2000))
        XCTAssertEqual(afterEnd.progress, 1.0)
        XCTAssertEqual(afterEnd.remainingSeconds, 0)
        XCTAssertEqual(afterEnd.formattedTime, "00:00")

        let lowClamped = TimerSnapshot(
            phase: .focus,
            state: .running,
            totalSeconds: 100,
            remainingSeconds: 100,
            progress: -0.5,
            formattedTime: "01:40",
            menuBarText: "01:40"
        )
        XCTAssertEqual(lowClamped.progress, 0.0)

        let highClamped = TimerSnapshot(
            phase: .focus,
            state: .running,
            totalSeconds: 100,
            remainingSeconds: 0,
            progress: 1.5,
            formattedTime: "00:00",
            menuBarText: "00:00"
        )
        XCTAssertEqual(highClamped.progress, 1.0)

        let nanClamped = TimerSnapshot(
            phase: .focus,
            state: .running,
            totalSeconds: 100,
            remainingSeconds: 100,
            progress: .nan,
            formattedTime: "01:40",
            menuBarText: "01:40"
        )
        XCTAssertEqual(nanClamped.progress, 0.0)
    }
}
