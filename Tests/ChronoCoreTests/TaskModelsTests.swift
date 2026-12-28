import ChronoCore
import Foundation
import XCTest

final class TaskModelsTests: XCTestCase {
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

    private func makeTempDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("chrono-task-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func testTaskCreationTrimmingRejectionAndEstimateClamping() {
        var tasks: [TaskItem] = []
        let createdAt = utcDate(2026, 12, 28, 10, 0, 0)

        // Empty and whitespace-only titles are rejected.
        XCTAssertNil(TaskManager.addTask(title: "", estimatedPomodoros: 3, to: &tasks, now: createdAt))
        XCTAssertNil(TaskManager.addTask(title: "   \t\n  ", estimatedPomodoros: 2, to: &tasks, now: createdAt))
        XCTAssertTrue(tasks.isEmpty)

        // Titles are trimmed and estimates are clamped to 1...20.
        let lowID = UUID()
        let lowTask = TaskManager.addTask(
            title: "  Write docs \n",
            estimatedPomodoros: 0,
            to: &tasks,
            now: createdAt,
            id: lowID
        )
        XCTAssertEqual(lowTask?.id, lowID)
        XCTAssertEqual(lowTask?.title, "Write docs")
        XCTAssertEqual(lowTask?.estimatedPomodoros, 1)
        XCTAssertEqual(lowTask?.completedPomodoros, 0)
        XCTAssertEqual(lowTask?.isCompleted, false)
        XCTAssertEqual(lowTask?.createdAt, createdAt)
        XCTAssertNil(lowTask?.completedAt)
        XCTAssertEqual(lowTask?.progressText, "0/1")
        XCTAssertEqual(lowTask?.isEstimateMet, false)
        XCTAssertEqual(lowTask?.isOverrun, false)

        let negativeEstimate = TaskManager.addTask(
            title: "Draft outline",
            estimatedPomodoros: -5,
            to: &tasks,
            now: createdAt
        )
        XCTAssertEqual(negativeEstimate?.estimatedPomodoros, 1)

        let highTask = TaskManager.addTask(
            title: "Deep refactor",
            estimatedPomodoros: 25,
            to: &tasks,
            now: createdAt
        )
        XCTAssertEqual(highTask?.estimatedPomodoros, 20)
        XCTAssertEqual(highTask?.progressText, "0/20")

        // Boundary values stay unchanged.
        let minTask = TaskManager.addTask(title: "Quick fix", estimatedPomodoros: 1, to: &tasks, now: createdAt)
        let maxTask = TaskManager.addTask(title: "Major release", estimatedPomodoros: 20, to: &tasks, now: createdAt)
        XCTAssertEqual(minTask?.estimatedPomodoros, 1)
        XCTAssertEqual(maxTask?.estimatedPomodoros, 20)

        // Direct TaskItem init clamps both estimate and completed count.
        let directItem = TaskItem(
            title: "Clamped",
            estimatedPomodoros: 99,
            completedPomodoros: -4,
            createdAt: createdAt
        )
        XCTAssertEqual(directItem.estimatedPomodoros, 20)
        XCTAssertEqual(directItem.completedPomodoros, 0)
        XCTAssertEqual(directItem.progressText, "0/20")

        let directLow = TaskItem(
            title: "Clamped low",
            estimatedPomodoros: 0,
            completedPomodoros: 2,
            createdAt: createdAt
        )
        XCTAssertEqual(directLow.estimatedPomodoros, 1)
        XCTAssertEqual(directLow.completedPomodoros, 2)
        XCTAssertTrue(directLow.isOverrun)
    }

    func testEditTaskTitleAndEstimate() {
        var tasks: [TaskItem] = []
        let createdAt = utcDate(2026, 12, 28, 10, 15, 0)
        guard let task = TaskManager.addTask(title: "Original", estimatedPomodoros: 3, to: &tasks, now: createdAt) else {
            return XCTFail("Expected task creation to succeed")
        }
        tasks[0].completedPomodoros = 2

        // Trim and valid update preserves progress and metadata.
        TaskManager.updateTask(id: task.id, title: "  Updated title  ", estimatedPomodoros: 4, in: &tasks)
        XCTAssertEqual(tasks[0].title, "Updated title")
        XCTAssertEqual(tasks[0].estimatedPomodoros, 4)
        XCTAssertEqual(tasks[0].completedPomodoros, 2)
        XCTAssertEqual(tasks[0].createdAt, createdAt)
        XCTAssertFalse(tasks[0].isCompleted)
        XCTAssertNil(tasks[0].completedAt)

        // Estimate clamping on edit.
        TaskManager.updateTask(id: task.id, title: "Lower bound", estimatedPomodoros: -2, in: &tasks)
        XCTAssertEqual(tasks[0].estimatedPomodoros, 1)
        XCTAssertTrue(tasks[0].isOverrun)

        TaskManager.updateTask(id: task.id, title: "Upper bound", estimatedPomodoros: 50, in: &tasks)
        XCTAssertEqual(tasks[0].estimatedPomodoros, 20)
        XCTAssertFalse(tasks[0].isOverrun)

        // Empty or whitespace-only title is ignored without altering estimate.
        TaskManager.updateTask(id: task.id, title: "   \n", estimatedPomodoros: 7, in: &tasks)
        XCTAssertEqual(tasks[0].title, "Upper bound")
        XCTAssertEqual(tasks[0].estimatedPomodoros, 20)

        // Unknown task ID is a no-op.
        TaskManager.updateTask(id: UUID(), title: "Ghost", estimatedPomodoros: 5, in: &tasks)
        XCTAssertEqual(tasks.count, 1)
        XCTAssertEqual(tasks[0].title, "Upper bound")
    }

    func testActiveTaskFocusIncrementEstimateMetAndOverrun() {
        var tasks: [TaskItem] = []
        guard let task = TaskManager.addTask(title: "Ship feature", estimatedPomodoros: 4, to: &tasks) else {
            return XCTFail("Expected task creation to succeed")
        }
        var activeTaskID: UUID? = task.id

        for expected in 1...3 {
            TaskManager.recordCompletedFocus(forActiveTaskID: activeTaskID, in: &tasks)
            XCTAssertEqual(tasks[0].completedPomodoros, expected)
            XCTAssertEqual(tasks[0].progressText, "\(expected)/4")
            XCTAssertFalse(tasks[0].isEstimateMet)
            XCTAssertFalse(tasks[0].isOverrun)
            XCTAssertFalse(tasks[0].isCompleted)
            XCTAssertEqual(activeTaskID, task.id)
        }

        // At 4/4, estimate is met but task stays incomplete and active.
        TaskManager.recordCompletedFocus(forActiveTaskID: activeTaskID, in: &tasks)
        XCTAssertEqual(tasks[0].completedPomodoros, 4)
        XCTAssertEqual(tasks[0].progressText, "4/4")
        XCTAssertTrue(tasks[0].isEstimateMet)
        XCTAssertFalse(tasks[0].isOverrun)
        XCTAssertFalse(tasks[0].isCompleted)
        XCTAssertEqual(activeTaskID, task.id)

        // Continuing past estimate tracks overruns honestly (5/4, 6/4).
        TaskManager.recordCompletedFocus(forActiveTaskID: activeTaskID, in: &tasks)
        XCTAssertEqual(tasks[0].completedPomodoros, 5)
        XCTAssertEqual(tasks[0].progressText, "5/4")
        XCTAssertFalse(tasks[0].isEstimateMet)
        XCTAssertTrue(tasks[0].isOverrun)
        XCTAssertFalse(tasks[0].isCompleted)
        XCTAssertEqual(activeTaskID, task.id)

        TaskManager.recordCompletedFocus(forActiveTaskID: activeTaskID, in: &tasks)
        XCTAssertEqual(tasks[0].progressText, "6/4")
        XCTAssertTrue(tasks[0].isOverrun)
    }

    func testRecordCompletedFocusNoOpsAndInterruptedSessionUntouched() {
        var tasks: [TaskItem] = []
        let endedAt = utcDate(2026, 12, 28, 14, 0, 0)
        guard let openTask = TaskManager.addTask(title: "Review PR", estimatedPomodoros: 2, to: &tasks),
              let doneTask = TaskManager.addTask(title: "Triage bugs", estimatedPomodoros: 1, to: &tasks) else {
            return XCTFail("Expected task creation to succeed")
        }

        var activeTaskID: UUID? = doneTask.id
        TaskManager.toggleCompleted(id: doneTask.id, in: &tasks, activeTaskID: &activeTaskID, now: endedAt)
        XCTAssertNil(activeTaskID)

        // nil, unknown, and completed task IDs are no-ops.
        TaskManager.recordCompletedFocus(forActiveTaskID: nil, in: &tasks)
        TaskManager.recordCompletedFocus(forActiveTaskID: UUID(), in: &tasks)
        TaskManager.recordCompletedFocus(forActiveTaskID: doneTask.id, in: &tasks)
        XCTAssertEqual(tasks[0].completedPomodoros, 0)
        XCTAssertEqual(tasks[1].completedPomodoros, 0)

        // Interrupted focus session logs as interrupted without incrementing completedPomodoros.
        let snapshot = TaskManager.activeTaskSnapshot(for: openTask.id, in: tasks)
        let interrupted = SessionClassifier.record(
            from: .focus,
            completed: false,
            elapsedSeconds: 300,
            plannedDurationSeconds: 1500,
            endedAt: endedAt,
            taskID: snapshot?.id,
            taskTitleSnapshot: snapshot?.title
        )
        XCTAssertEqual(interrupted?.outcome, .interrupted)
        XCTAssertEqual(interrupted?.taskID, openTask.id)
        XCTAssertEqual(interrupted?.taskTitleSnapshot, "Review PR")
        if interrupted?.outcome == .completed {
            TaskManager.recordCompletedFocus(forActiveTaskID: openTask.id, in: &tasks)
        }
        XCTAssertEqual(tasks[0].completedPomodoros, 0)

        // Completed break phase does not log or increment focus progress.
        let breakSession = SessionClassifier.record(
            from: .shortBreak,
            completed: true,
            elapsedSeconds: 300,
            plannedDurationSeconds: 300,
            endedAt: endedAt,
            taskID: snapshot?.id,
            taskTitleSnapshot: snapshot?.title
        )
        XCTAssertNil(breakSession)
        if breakSession?.outcome == .completed {
            TaskManager.recordCompletedFocus(forActiveTaskID: openTask.id, in: &tasks)
        }
        XCTAssertEqual(tasks[0].completedPomodoros, 0)
    }

    func testToggleCompletedPreservesOverrunAndManagesActiveTask() {
        var tasks: [TaskItem] = []
        let completedAt = utcDate(2026, 12, 28, 16, 0, 0)
        guard let overrunTask = TaskManager.addTask(title: "Debug leak", estimatedPomodoros: 4, to: &tasks),
              let exactTask = TaskManager.addTask(title: "Write tests", estimatedPomodoros: 2, to: &tasks) else {
            return XCTFail("Expected task creation to succeed")
        }

        tasks[0].completedPomodoros = 5
        tasks[1].completedPomodoros = 2

        var activeTaskID: UUID? = overrunTask.id

        // Checking off a non-active task leaves activeTaskID unchanged.
        TaskManager.toggleCompleted(id: exactTask.id, in: &tasks, activeTaskID: &activeTaskID, now: completedAt)
        XCTAssertTrue(tasks[1].isCompleted)
        XCTAssertEqual(tasks[1].completedAt, completedAt)
        XCTAssertFalse(tasks[1].isEstimateMet)
        XCTAssertEqual(activeTaskID, overrunTask.id)

        // Checking off the active task clears activeTaskID and preserves 5/4 overrun.
        TaskManager.toggleCompleted(id: overrunTask.id, in: &tasks, activeTaskID: &activeTaskID, now: completedAt)
        XCTAssertTrue(tasks[0].isCompleted)
        XCTAssertEqual(tasks[0].completedAt, completedAt)
        XCTAssertEqual(tasks[0].progressText, "5/4")
        XCTAssertTrue(tasks[0].isOverrun)
        XCTAssertNil(activeTaskID)

        // Unchecking restores incomplete state, clears completedAt, and preserves counts.
        TaskManager.toggleCompleted(id: overrunTask.id, in: &tasks, activeTaskID: &activeTaskID, now: completedAt)
        XCTAssertFalse(tasks[0].isCompleted)
        XCTAssertNil(tasks[0].completedAt)
        XCTAssertEqual(tasks[0].progressText, "5/4")
        XCTAssertTrue(tasks[0].isOverrun)
        XCTAssertNil(activeTaskID)

        TaskManager.toggleCompleted(id: exactTask.id, in: &tasks, activeTaskID: &activeTaskID, now: completedAt)
        XCTAssertFalse(tasks[1].isCompleted)
        XCTAssertNil(tasks[1].completedAt)
        XCTAssertTrue(tasks[1].isEstimateMet)
    }

    func testDeleteTaskAndClearCompleted() {
        var tasks: [TaskItem] = []
        let now = utcDate(2026, 12, 28, 12, 0, 0)
        guard let first = TaskManager.addTask(title: "First", estimatedPomodoros: 2, to: &tasks, now: now),
              let second = TaskManager.addTask(title: "Second", estimatedPomodoros: 3, to: &tasks, now: now),
              let third = TaskManager.addTask(title: "Third", estimatedPomodoros: 1, to: &tasks, now: now) else {
            return XCTFail("Expected task creation to succeed")
        }

        var activeTaskID: UUID? = second.id

        // Deleting a non-active task preserves activeTaskID.
        TaskManager.deleteTask(id: first.id, in: &tasks, activeTaskID: &activeTaskID)
        XCTAssertEqual(tasks.map(\.id), [second.id, third.id])
        XCTAssertEqual(activeTaskID, second.id)

        // Deleting the active task clears activeTaskID.
        TaskManager.deleteTask(id: second.id, in: &tasks, activeTaskID: &activeTaskID)
        XCTAssertEqual(tasks.map(\.id), [third.id])
        XCTAssertNil(activeTaskID)

        // clearCompleted removes only completed tasks.
        guard let fourth = TaskManager.addTask(title: "Fourth", estimatedPomodoros: 2, to: &tasks, now: now) else {
            return XCTFail("Expected task creation to succeed")
        }
        var dummyActive: UUID? = nil
        TaskManager.toggleCompleted(id: third.id, in: &tasks, activeTaskID: &dummyActive, now: now)
        TaskManager.clearCompleted(from: &tasks)
        XCTAssertEqual(tasks.map(\.id), [fourth.id])
    }

    func testActiveTaskSnapshotPreservedAfterTaskDeletion() {
        var tasks: [TaskItem] = []
        let now = utcDate(2026, 12, 28, 15, 30, 0)
        guard let task = TaskManager.addTask(title: "Prepare demo", estimatedPomodoros: 2, to: &tasks, now: now) else {
            return XCTFail("Expected task creation to succeed")
        }
        var activeTaskID: UUID? = task.id

        let snapshot = TaskManager.activeTaskSnapshot(for: activeTaskID, in: tasks)
        XCTAssertEqual(snapshot?.id, task.id)
        XCTAssertEqual(snapshot?.title, "Prepare demo")

        XCTAssertNil(TaskManager.activeTaskSnapshot(for: nil, in: tasks))
        XCTAssertNil(TaskManager.activeTaskSnapshot(for: UUID(), in: tasks))

        TaskManager.recordCompletedFocus(forActiveTaskID: activeTaskID, in: &tasks)
        let session = SessionClassifier.record(
            from: .focus,
            completed: true,
            elapsedSeconds: 1500,
            plannedDurationSeconds: 1500,
            endedAt: now,
            taskID: snapshot?.id,
            taskTitleSnapshot: snapshot?.title
        )

        // Completing or deleting the task does not invalidate already-captured session history.
        TaskManager.deleteTask(id: task.id, in: &tasks, activeTaskID: &activeTaskID)
        XCTAssertTrue(tasks.isEmpty)
        XCTAssertNil(activeTaskID)
        XCTAssertNil(TaskManager.activeTaskSnapshot(for: task.id, in: tasks))
        XCTAssertEqual(session?.taskID, task.id)
        XCTAssertEqual(session?.taskTitleSnapshot, "Prepare demo")

        // Completed tasks return nil from activeTaskSnapshot.
        guard let completedTask = TaskManager.addTask(title: "Archived", estimatedPomodoros: 1, to: &tasks, now: now) else {
            return XCTFail("Expected task creation to succeed")
        }
        var unusedActive: UUID? = completedTask.id
        TaskManager.toggleCompleted(id: completedTask.id, in: &tasks, activeTaskID: &unusedActive, now: now)
        XCTAssertNil(TaskManager.activeTaskSnapshot(for: completedTask.id, in: tasks))
    }

    func testJSONPersistenceRoundTripClampingAndCorruptFallback() throws {
        let tempDirectory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tempDirectory) }
        let tasksURL = tempDirectory.appendingPathComponent("tasks.json")

        // Missing file falls back without error.
        let missingResult = JSONPersistence.loadResult([TaskItem].self, from: tasksURL, default: [])
        XCTAssertEqual(missingResult.value, [])
        XCTAssertTrue(missingResult.usedFallback)
        XCTAssertNil(missingResult.error)

        let createdAt = utcDate(2026, 12, 28, 9, 0, 0)
        let completedAt = utcDate(2026, 12, 28, 11, 30, 0)
        let openItem = TaskItem(
            id: UUID(),
            title: "Build task drawer",
            estimatedPomodoros: 4,
            completedPomodoros: 5,
            isCompleted: false,
            createdAt: createdAt,
            completedAt: nil
        )
        let doneItem = TaskItem(
            id: UUID(),
            title: "Verify edge cases",
            estimatedPomodoros: 2,
            completedPomodoros: 2,
            isCompleted: true,
            createdAt: createdAt,
            completedAt: completedAt
        )

        try JSONPersistence.save([openItem, doneItem], to: tasksURL)
        let loadedResult = JSONPersistence.loadResult([TaskItem].self, from: tasksURL, default: [])
        XCTAssertEqual(loadedResult.value, [openItem, doneItem])
        XCTAssertFalse(loadedResult.usedFallback)
        XCTAssertNil(loadedResult.error)

        // Decoding out-of-range JSON values clamps estimate to 1...20 and completed count to >= 0.
        let clampedID = UUID()
        let outOfRangeJSON = """
        [
          {
            "id": "\(clampedID.uuidString)",
            "title": "Out of range",
            "estimatedPomodoros": 42,
            "completedPomodoros": -3,
            "isCompleted": false,
            "createdAt": "2026-12-28T09:00:00Z"
          }
        ]
        """
        try Data(outOfRangeJSON.utf8).write(to: tasksURL, options: .atomic)
        let clampedLoaded = JSONPersistence.load([TaskItem].self, from: tasksURL, default: [])
        XCTAssertEqual(clampedLoaded.count, 1)
        XCTAssertEqual(clampedLoaded[0].id, clampedID)
        XCTAssertEqual(clampedLoaded[0].estimatedPomodoros, 20)
        XCTAssertEqual(clampedLoaded[0].completedPomodoros, 0)

        // Corrupt JSON falls back gracefully with decode error.
        try Data("{not valid json".utf8).write(to: tasksURL, options: .atomic)
        let corruptResult = JSONPersistence.loadResult([TaskItem].self, from: tasksURL, default: [])
        XCTAssertEqual(corruptResult.value, [])
        XCTAssertTrue(corruptResult.usedFallback)
        XCTAssertNotNil(corruptResult.error)
        XCTAssertEqual(JSONPersistence.load([TaskItem].self, from: tasksURL, default: []), [])
    }
}
