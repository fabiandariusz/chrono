import ChronoCore
import XCTest

final class MascotModelsTests: XCTestCase {
    private func makeSnapshot(
        phase: TimerPhase = .focus,
        state: TimerRunState = .idle,
        totalSeconds: Int = 1500,
        remainingSeconds: Int = 1500,
        progress: Double = 0.0,
        formattedTime: String = "25:00",
        menuBarText: String? = nil
    ) -> TimerSnapshot {
        TimerSnapshot(
            phase: phase,
            state: state,
            totalSeconds: totalSeconds,
            remainingSeconds: remainingSeconds,
            progress: progress,
            formattedTime: formattedTime,
            menuBarText: menuBarText
        )
    }

    func testStateMappingIdle() {
        XCTAssertEqual(MascotState.state(from: makeSnapshot(phase: .focus, state: .idle)), .idle)
        XCTAssertEqual(MascotState.state(from: makeSnapshot(phase: .shortBreak, state: .idle)), .idle)
        XCTAssertEqual(MascotState.state(from: makeSnapshot(phase: .longBreak, state: .idle)), .idle)
    }

    func testStateMappingRunningFocusProgress() {
        let start = makeSnapshot(phase: .focus, state: .running, progress: 0.0, formattedTime: "25:00", menuBarText: "25:00")
        let midpoint = makeSnapshot(phase: .focus, state: .running, progress: 0.5, formattedTime: "12:30", menuBarText: "12:30")
        let complete = makeSnapshot(phase: .focus, state: .running, progress: 1.0, formattedTime: "00:00", menuBarText: "00:00")

        XCTAssertEqual(MascotState.state(from: start), .focusing(progress: 0.0))
        XCTAssertEqual(MascotState.state(from: midpoint), .focusing(progress: 0.5))
        XCTAssertEqual(MascotState.state(from: complete), .focusing(progress: 1.0))
    }

    func testStateMappingPaused() {
        let pausedFocus = makeSnapshot(phase: .focus, state: .paused, progress: 0.4, formattedTime: "15:00", menuBarText: "15:00")
        let pausedBreak = makeSnapshot(phase: .shortBreak, state: .paused, progress: 0.25, formattedTime: "03:45", menuBarText: "03:45")

        XCTAssertEqual(MascotState.state(from: pausedFocus), .paused(progress: 0.4))
        XCTAssertEqual(MascotState.state(from: pausedBreak), .paused(progress: 0.25))
    }

    func testStateMappingRunningBreaks() {
        let shortBreak = makeSnapshot(phase: .shortBreak, state: .running, totalSeconds: 300, remainingSeconds: 180, progress: 0.4, formattedTime: "03:00", menuBarText: "03:00")
        let longBreak = makeSnapshot(phase: .longBreak, state: .running, totalSeconds: 900, remainingSeconds: 600, progress: 0.33, formattedTime: "10:00", menuBarText: "10:00")

        XCTAssertEqual(MascotState.state(from: shortBreak), .resting(.shortBreak))
        XCTAssertEqual(MascotState.state(from: longBreak), .resting(.longBreak))
    }

    func testCelebratingOverridesEveryState() {
        let snapshots = [
            makeSnapshot(phase: .focus, state: .idle),
            makeSnapshot(phase: .focus, state: .running, progress: 0.72),
            makeSnapshot(phase: .focus, state: .paused, progress: 0.3),
            makeSnapshot(phase: .shortBreak, state: .running, progress: 0.5),
            makeSnapshot(phase: .longBreak, state: .running, progress: 0.8)
        ]

        for snapshot in snapshots {
            XCTAssertEqual(MascotState.state(from: snapshot, isCelebrating: true), .celebrating)
        }
    }

    func testClampedProgress() {
        XCTAssertEqual(MascotState.clampedProgress(-0.2), 0.0)
        XCTAssertEqual(MascotState.clampedProgress(-0.0), 0.0)
        XCTAssertEqual(MascotState.clampedProgress(0.0), 0.0)
        XCTAssertEqual(MascotState.clampedProgress(0.63), 0.63)
        XCTAssertEqual(MascotState.clampedProgress(1.0), 1.0)
        XCTAssertEqual(MascotState.clampedProgress(1.5), 1.0)
        XCTAssertEqual(MascotState.clampedProgress(.nan), 0.0)
        XCTAssertEqual(MascotState.clampedProgress(.infinity), 0.0)
        XCTAssertEqual(MascotState.clampedProgress(-.infinity), 0.0)
    }

    func testAccessibilityDescriptions() {
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .sprout, state: .idle),
            "Sprout ready to focus"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .sprout, state: .focusing(progress: 0.596)),
            "Sprout focusing, 60 percent complete"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .tomato, state: .focusing(progress: 0.0)),
            "Tomato focusing, 0 percent complete"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .cat, state: .paused(progress: 0.424)),
            "Cat paused, 42 percent complete"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .cat, state: .resting(.shortBreak)),
            "Cat resting during short break"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .owl, state: .resting(.longBreak)),
            "Owl resting during long break"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .owl, state: .celebrating),
            "Owl celebrating completion"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .tomato, state: .resting(.focus)),
            "Tomato resting"
        )
    }

    func testAccessibilityDescriptionsClampOutOfRangeProgressSafely() {
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .sprout, state: .focusing(progress: .nan)),
            "Sprout focusing, 0 percent complete"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .cat, state: .focusing(progress: 1.8)),
            "Cat focusing, 100 percent complete"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .owl, state: .paused(progress: -.infinity)),
            "Owl paused, 0 percent complete"
        )
        XCTAssertEqual(
            MascotState.accessibilityDescription(mascot: .tomato, state: .paused(progress: -0.5)),
            "Tomato paused, 0 percent complete"
        )
    }
}
