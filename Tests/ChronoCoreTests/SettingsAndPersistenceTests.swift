import ChronoCore
import Foundation
import XCTest

final class SettingsAndPersistenceTests: XCTestCase {
    func testDefaultSettingsAndSchemaVersion() {
        let settings = AppSettings()

        XCTAssertEqual(settings.schemaVersion, AppSettings.currentSchemaVersion)
        XCTAssertEqual(AppSettings.currentSchemaVersion, 1)
        XCTAssertEqual(settings.focusMinutes, 25)
        XCTAssertEqual(settings.shortBreakMinutes, 5)
        XCTAssertEqual(settings.longBreakMinutes, 15)
        XCTAssertEqual(settings.sessionsPerLongBreak, 4)
        XCTAssertFalse(settings.autoStartBreaks)
        XCTAssertFalse(settings.autoStartFocus)
        XCTAssertEqual(settings.tickSound, .mechanicalClock)
        XCTAssertEqual(settings.tickVolume, 0.6)
        XCTAssertFalse(settings.tickDuringBreaks)
        XCTAssertEqual(settings.completionChime, .classicBell)
        XCTAssertEqual(settings.chimeVolume, 0.8)
        XCTAssertEqual(settings.mascot, .sprout)
        XCTAssertEqual(settings.accentMode, .followPhase)
        XCTAssertEqual(settings.dailyGoalPomodoros, 8)
        XCTAssertTrue(settings.showMenuBarCountdown)
        XCTAssertNil(settings.activeTaskID)
        XCTAssertTrue(settings.tasksDrawerExpanded)
        XCTAssertNil(settings.floatingWidgetOrigin)
        XCTAssertTrue(settings.globalHotkeyEnabled)
        XCTAssertEqual(settings.globalHotkey, HotkeyShortcut(keyCode: 49, modifiers: 6144))
        XCTAssertEqual(settings.activePreset, .classic)

        XCTAssertTrue(TickSound.allCases.allSatisfy { !$0.displayName.isEmpty })
        XCTAssertTrue(ChimeSound.allCases.allSatisfy { !$0.displayName.isEmpty })
        XCTAssertTrue(MascotType.allCases.allSatisfy { !$0.displayName.isEmpty })
        XCTAssertTrue(AccentMode.allCases.allSatisfy { !$0.displayName.isEmpty })
        XCTAssertTrue(TimerPreset.allCases.allSatisfy { !$0.displayName.isEmpty })
    }

    func testPresetsApplyAndDetectCustom() {
        var settings = AppSettings()
        XCTAssertEqual(settings.activePreset, .classic)

        settings.sessionsPerLongBreak = 3
        settings.applyPreset(.deepWork)
        XCTAssertEqual(settings.focusMinutes, 50)
        XCTAssertEqual(settings.shortBreakMinutes, 10)
        XCTAssertEqual(settings.longBreakMinutes, 20)
        XCTAssertEqual(settings.sessionsPerLongBreak, 3)
        XCTAssertEqual(settings.activePreset, .deepWork)

        settings.applyPreset(.ultradian)
        XCTAssertEqual(settings.focusMinutes, 90)
        XCTAssertEqual(settings.shortBreakMinutes, 20)
        XCTAssertEqual(settings.longBreakMinutes, 30)
        XCTAssertEqual(settings.sessionsPerLongBreak, 3)
        XCTAssertEqual(settings.activePreset, .ultradian)

        settings.focusMinutes = 42
        XCTAssertEqual(settings.activePreset, .custom)

        settings.applyPreset(.custom)
        XCTAssertEqual(settings.focusMinutes, 42)
        XCTAssertEqual(settings.shortBreakMinutes, 20)
        XCTAssertEqual(settings.longBreakMinutes, 30)

        XCTAssertEqual(TimerPreset.classic.defaultSessionsPerLongBreak, 4)
        XCTAssertNil(TimerPreset.custom.focusMinutes)
        XCTAssertNil(TimerPreset.custom.shortBreakMinutes)
        XCTAssertNil(TimerPreset.custom.longBreakMinutes)
        XCTAssertNil(TimerPreset.custom.defaultSessionsPerLongBreak)
    }

    func testClampBounds() {
        var low = AppSettings(
            focusMinutes: 0,
            shortBreakMinutes: -5,
            longBreakMinutes: 0,
            sessionsPerLongBreak: 0,
            tickVolume: -1.5,
            chimeVolume: .nan,
            dailyGoalPomodoros: -2
        )
        low.clamp()
        XCTAssertEqual(low.focusMinutes, 1)
        XCTAssertEqual(low.shortBreakMinutes, 1)
        XCTAssertEqual(low.longBreakMinutes, 1)
        XCTAssertEqual(low.sessionsPerLongBreak, 1)
        XCTAssertEqual(low.tickVolume, 0.0)
        XCTAssertEqual(low.chimeVolume, 0.0)
        XCTAssertEqual(low.dailyGoalPomodoros, 1)

        var high = AppSettings(
            focusMinutes: 500,
            shortBreakMinutes: 99,
            longBreakMinutes: 120,
            sessionsPerLongBreak: 25,
            tickVolume: 2.5,
            chimeVolume: 1.1,
            dailyGoalPomodoros: 100
        )
        high.clamp()
        XCTAssertEqual(high.focusMinutes, 180)
        XCTAssertEqual(high.shortBreakMinutes, 60)
        XCTAssertEqual(high.longBreakMinutes, 90)
        XCTAssertEqual(high.sessionsPerLongBreak, 12)
        XCTAssertEqual(high.tickVolume, 1.0)
        XCTAssertEqual(high.chimeVolume, 1.0)
        XCTAssertEqual(high.dailyGoalPomodoros, 50)
    }

    func testPartialJSONDecodingFallsBackToDefaults() throws {
        let partialData = Data(#"{"focusMinutes": 45, "tickVolume": 1.8}"#.utf8)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: partialData)

        XCTAssertEqual(decoded.schemaVersion, AppSettings.currentSchemaVersion)
        XCTAssertEqual(decoded.focusMinutes, 45)
        XCTAssertEqual(decoded.shortBreakMinutes, 5)
        XCTAssertEqual(decoded.longBreakMinutes, 15)
        XCTAssertEqual(decoded.sessionsPerLongBreak, 4)
        XCTAssertEqual(decoded.tickVolume, 1.0)
        XCTAssertEqual(decoded.chimeVolume, 0.8)
        XCTAssertEqual(decoded.mascot, .sprout)
        XCTAssertEqual(decoded.globalHotkey, .default)

        let emptyDecoded = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(emptyDecoded, AppSettings())
    }

    func testJSONPersistenceRoundTripMissingAndCorruptFallback() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChronoTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let settingsURL = tempDir
            .appendingPathComponent("nested", isDirectory: true)
            .appendingPathComponent("settings.json")

        let defaultSettings = AppSettings()

        // Missing file falls back gracefully without error.
        let missingResult = JSONPersistence.loadResult(AppSettings.self, from: settingsURL, default: defaultSettings)
        XCTAssertEqual(missingResult.value, defaultSettings)
        XCTAssertTrue(missingResult.usedFallback)
        XCTAssertNil(missingResult.error)
        XCTAssertEqual(JSONPersistence.load(AppSettings.self, from: settingsURL, default: defaultSettings), defaultSettings)

        // Round-trip save creates nested parent directory and preserves every field.
        let taskID = UUID()
        let custom = AppSettings(
            schemaVersion: 1,
            focusMinutes: 50,
            shortBreakMinutes: 10,
            longBreakMinutes: 20,
            sessionsPerLongBreak: 3,
            autoStartBreaks: true,
            autoStartFocus: true,
            tickSound: .woodenMetronome,
            tickVolume: 0.45,
            tickDuringBreaks: true,
            completionChime: .warmMarimba,
            chimeVolume: 0.9,
            mascot: .cat,
            accentMode: .teal,
            dailyGoalPomodoros: 10,
            showMenuBarCountdown: false,
            activeTaskID: taskID,
            tasksDrawerExpanded: false,
            floatingWidgetOrigin: CodablePoint(x: 120.5, y: 840.25),
            globalHotkeyEnabled: false,
            globalHotkey: HotkeyShortcut(keyCode: 35, modifiers: 4096)
        )
        try JSONPersistence.save(custom, to: settingsURL)

        let loadedResult = JSONPersistence.loadResult(AppSettings.self, from: settingsURL, default: defaultSettings)
        XCTAssertEqual(loadedResult.value, custom)
        XCTAssertFalse(loadedResult.usedFallback)
        XCTAssertNil(loadedResult.error)

        // Corrupt JSON falls back gracefully to default and exposes decode error.
        try Data("{not valid json".utf8).write(to: settingsURL, options: .atomic)
        let corruptResult = JSONPersistence.loadResult(AppSettings.self, from: settingsURL, default: defaultSettings)
        XCTAssertEqual(corruptResult.value, defaultSettings)
        XCTAssertTrue(corruptResult.usedFallback)
        XCTAssertNotNil(corruptResult.error)
        XCTAssertEqual(JSONPersistence.load(AppSettings.self, from: settingsURL, default: defaultSettings), defaultSettings)
    }

    func testCycleCalculatorEdgeCases() {
        var calculator = CycleCalculator(sessionsPerLongBreak: 0)
        XCTAssertEqual(calculator.sessionsPerLongBreak, 1)
        XCTAssertEqual(calculator.completedFocusSessionsInCycle, 0)

        XCTAssertEqual(calculator.nextPhase(after: .focus, completed: true), .longBreak)
        XCTAssertEqual(calculator.completedFocusSessionsInCycle, 1)
        XCTAssertEqual(calculator.nextPhase(after: .longBreak, completed: true), .focus)
        XCTAssertEqual(calculator.completedFocusSessionsInCycle, 0)

        calculator.sessionsPerLongBreak = 25
        XCTAssertEqual(calculator.sessionsPerLongBreak, 12)

        XCTAssertEqual(calculator.nextPhase(after: .focus, completed: true), .shortBreak)
        XCTAssertEqual(calculator.completedFocusSessionsInCycle, 1)
        calculator.reset()
        XCTAssertEqual(calculator.completedFocusSessionsInCycle, 0)
    }
}
