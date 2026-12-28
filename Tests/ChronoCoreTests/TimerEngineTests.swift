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

final class TimerEngineTests: XCTestCase {
    func testInitialIdleStateAndDurationClamping() {
        let clock = TestClock()
        let engine = TimerEngine(now: { clock.currentDate })

        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.totalSeconds, 25 * 60)

        let snapshot = engine.snapshot()
        XCTAssertEqual(snapshot.phase, .focus)
        XCTAssertEqual(snapshot.state, .idle)
        XCTAssertEqual(snapshot.totalSeconds, 25 * 60)
        XCTAssertEqual(snapshot.remainingSeconds, 25 * 60)
        XCTAssertEqual(snapshot.progress, 0.0)
        XCTAssertEqual(snapshot.formattedTime, "25:00")
        XCTAssertNil(snapshot.menuBarText)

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
        XCTAssertEqual(engine.state, .idle)

        // Calling start() while paused resumes from paused remaining time.
        engine.start()
        clock.advance(by: 40)
        engine.pause()
        XCTAssertEqual(engine.remainingSeconds(), 60)
        clock.advance(by: 300)
        engine.start()
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.remainingSeconds(), 60)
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

    func testStopResetsToIdleAndClearsMenuBarText() {
        let clock = TestClock()
        let engine = TimerEngine(focusDurationSeconds: 1500, now: { clock.currentDate })

        engine.start()
        clock.advance(by: 300)
        XCTAssertEqual(engine.remainingSeconds(), 1200)
        XCTAssertEqual(engine.snapshot().menuBarText, "20:00")

        engine.stop()
        let stoppedFromRunning = engine.snapshot()
        XCTAssertEqual(stoppedFromRunning.state, .idle)
        XCTAssertEqual(stoppedFromRunning.remainingSeconds, 1500)
        XCTAssertEqual(stoppedFromRunning.progress, 0.0)
        XCTAssertEqual(stoppedFromRunning.formattedTime, "25:00")
        XCTAssertNil(stoppedFromRunning.menuBarText)

        engine.start()
        clock.advance(by: 60)
        engine.pause()
        engine.stop()
        let stoppedFromPaused = engine.snapshot()
        XCTAssertEqual(stoppedFromPaused.state, .idle)
        XCTAssertEqual(stoppedFromPaused.remainingSeconds, 1500)
        XCTAssertEqual(stoppedFromPaused.progress, 0.0)
        XCTAssertNil(stoppedFromPaused.menuBarText)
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
        XCTAssertEqual(engine.state, .idle)
        XCTAssertEqual(engine.remainingSeconds(), 10)
        XCTAssertNil(engine.snapshot().menuBarText)
        XCTAssertEqual(snapshotDuringCallback?.state, .idle)
        XCTAssertNil(snapshotDuringCallback?.menuBarText)

        // Repeated ticks after completion must not re-fire the callback.
        clock.advance(by: 100)
        engine.tick()
        engine.tick()
        engine.tick()
        XCTAssertEqual(completedPhases, [.focus])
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
