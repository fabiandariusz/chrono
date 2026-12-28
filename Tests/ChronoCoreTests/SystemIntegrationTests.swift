import ChronoCore
import Foundation
import XCTest

private final class SystemTestClock {
    var currentDate: Date

    init(start: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        self.currentDate = start
    }

    func advance(by seconds: TimeInterval) {
        currentDate = currentDate.addingTimeInterval(seconds)
    }
}

final class SystemIntegrationTests: XCTestCase {
    func testSleepAutoPausePreservesRemainingTimeAndResumesAccurately() {
        let clock = SystemTestClock()
        let engine = TimerEngine(focusDurationSeconds: 25 * 60, now: { clock.currentDate })

        var completedPhases: [TimerPhase] = []
        engine.onPhaseComplete = { completedPhases.append($0) }

        engine.start()
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.snapshot().formattedTime, "25:00")

        // Run for 10 minutes before Mac enters sleep.
        clock.advance(by: 10 * 60)
        XCTAssertEqual(engine.remainingSeconds(), 15 * 60)
        XCTAssertEqual(engine.snapshot().formattedTime, "15:00")

        // Sleep event pauses the timer.
        engine.pause()
        XCTAssertEqual(engine.state, .paused)
        XCTAssertEqual(engine.remainingSeconds(), 15 * 60)
        XCTAssertEqual(engine.snapshot().formattedTime, "15:00")

        // Mac sleeps for 2 hours; remaining time stays frozen and phase does not complete.
        clock.advance(by: 2 * 60 * 60)
        engine.tick()
        XCTAssertEqual(engine.state, .paused)
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.remainingSeconds(), 15 * 60)
        XCTAssertEqual(engine.snapshot().formattedTime, "15:00")
        XCTAssertTrue(completedPhases.isEmpty)

        // Resume after wake and verify accurate continuation from 15:00.
        engine.resume()
        XCTAssertEqual(engine.state, .running)
        XCTAssertEqual(engine.remainingSeconds(), 15 * 60)
        XCTAssertEqual(engine.snapshot().formattedTime, "15:00")

        clock.advance(by: 5 * 60)
        XCTAssertEqual(engine.remainingSeconds(), 10 * 60)
        XCTAssertEqual(engine.snapshot().formattedTime, "10:00")

        clock.advance(by: 10 * 60)
        engine.tick()
        XCTAssertEqual(completedPhases, [.focus])
        XCTAssertEqual(engine.phase, .shortBreak)
        XCTAssertEqual(engine.state, .idle)
    }

    func testHotkeyShortcutCodableAndJSONPersistenceRoundTrip() throws {
        let customShortcut = HotkeyShortcut(
            keyCode: 35,
            modifiers: HotkeyFormatter.carbonModifiers(
                command: true,
                option: false,
                control: false,
                shift: true
            )
        )

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let defaultData = try encoder.encode(HotkeyShortcut.default)
        let decodedDefault = try decoder.decode(HotkeyShortcut.self, from: defaultData)
        XCTAssertEqual(decodedDefault, HotkeyShortcut(keyCode: 49, modifiers: 6144))

        let customData = try encoder.encode(customShortcut)
        let decodedCustom = try decoder.decode(HotkeyShortcut.self, from: customData)
        XCTAssertEqual(decodedCustom, customShortcut)

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChronoSysTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let shortcutURL = tempDir.appendingPathComponent("hotkey.json")
        let fallbackResult = JSONPersistence.loadResult(
            HotkeyShortcut.self,
            from: shortcutURL,
            default: .default
        )
        XCTAssertTrue(fallbackResult.usedFallback)
        XCTAssertNil(fallbackResult.error)
        XCTAssertEqual(fallbackResult.value, .default)

        try JSONPersistence.save(customShortcut, to: shortcutURL)
        let loadedShortcut = JSONPersistence.loadResult(
            HotkeyShortcut.self,
            from: shortcutURL,
            default: .default
        )
        XCTAssertFalse(loadedShortcut.usedFallback)
        XCTAssertNil(loadedShortcut.error)
        XCTAssertEqual(loadedShortcut.value, customShortcut)

        let settingsURL = tempDir.appendingPathComponent("settings.json")
        let settings = AppSettings(
            globalHotkeyEnabled: false,
            globalHotkey: customShortcut
        )
        try JSONPersistence.save(settings, to: settingsURL)
        let loadedSettings = JSONPersistence.load(
            AppSettings.self,
            from: settingsURL,
            default: AppSettings()
        )
        XCTAssertFalse(loadedSettings.globalHotkeyEnabled)
        XCTAssertEqual(loadedSettings.globalHotkey, customShortcut)
    }

    func testHotkeyFormatterDisplayStringCarbonModifiersAndValidation() {
        XCTAssertEqual(HotkeyModifiers.cmdKey, 256)
        XCTAssertEqual(HotkeyModifiers.shiftKey, 512)
        XCTAssertEqual(HotkeyModifiers.optionKey, 2048)
        XCTAssertEqual(HotkeyModifiers.controlKey, 4096)

        XCTAssertEqual(
            HotkeyFormatter.carbonModifiers(command: false, option: false, control: false, shift: false),
            0
        )
        XCTAssertEqual(
            HotkeyFormatter.carbonModifiers(command: true, option: false, control: false, shift: false),
            256
        )
        XCTAssertEqual(
            HotkeyFormatter.carbonModifiers(command: false, option: true, control: false, shift: false),
            2048
        )
        XCTAssertEqual(
            HotkeyFormatter.carbonModifiers(command: false, option: false, control: true, shift: false),
            4096
        )
        XCTAssertEqual(
            HotkeyFormatter.carbonModifiers(command: false, option: false, control: false, shift: true),
            512
        )
        XCTAssertEqual(
            HotkeyFormatter.carbonModifiers(command: false, option: true, control: true, shift: false),
            HotkeyShortcut.default.modifiers
        )
        XCTAssertEqual(
            HotkeyFormatter.carbonModifiers(command: true, option: true, control: true, shift: true),
            6912
        )

        // Display strings follow canonical macOS modifier symbol order (⌃⌥⇧⌘).
        XCTAssertEqual(HotkeyFormatter.displayString(for: .default), "⌃⌥Space")
        XCTAssertEqual(HotkeyShortcut.default.displayString, "⌃⌥Space")

        let cmdShiftP = HotkeyShortcut(
            keyCode: 35,
            modifiers: HotkeyFormatter.carbonModifiers(
                command: true,
                option: false,
                control: false,
                shift: true
            )
        )
        XCTAssertEqual(HotkeyFormatter.displayString(for: cmdShiftP), "⇧⌘P")

        let allModsF1 = HotkeyShortcut(
            keyCode: 122,
            modifiers: HotkeyFormatter.carbonModifiers(
                command: true,
                option: true,
                control: true,
                shift: true
            )
        )
        XCTAssertEqual(HotkeyFormatter.displayString(for: allModsF1), "⌃⌥⇧⌘F1")

        // Key labels cover Space, Return, A–Z, 0–9, F1–F12, and fallback.
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 49), "Space")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 36), "Return")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 0), "A")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 46), "M")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 6), "Z")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 29), "0")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 18), "1")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 25), "9")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 122), "F1")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 111), "F12")
        XCTAssertEqual(HotkeyFormatter.keyLabel(for: 200), "Key 200")

        let letterCodes: [UInt32] = [
            0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46,
            45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6
        ]
        XCTAssertEqual(Set(letterCodes.map(HotkeyFormatter.keyLabel(for:))).count, 26)

        let digitCodes: [UInt32] = [29, 18, 19, 20, 21, 23, 22, 26, 28, 25]
        XCTAssertEqual(digitCodes.map(HotkeyFormatter.keyLabel(for:)), ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"])

        let functionCodes: [UInt32] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
        XCTAssertEqual(functionCodes.map(HotkeyFormatter.keyLabel(for:)), (1...12).map { "F\($0)" })

        // Validation requires at least one of Command, Option, or Control.
        XCTAssertFalse(HotkeyFormatter.isValid(HotkeyShortcut(keyCode: 35, modifiers: 0)))
        XCTAssertFalse(HotkeyFormatter.isValid(HotkeyShortcut(keyCode: 35, modifiers: HotkeyModifiers.shiftKey)))
        XCTAssertFalse(HotkeyFormatter.isValid(HotkeyShortcut(keyCode: 35, modifiers: 1024)))
        XCTAssertFalse(HotkeyShortcut(keyCode: 49, modifiers: HotkeyModifiers.shiftKey).isValid)

        XCTAssertTrue(HotkeyFormatter.isValid(HotkeyShortcut(keyCode: 35, modifiers: HotkeyModifiers.cmdKey)))
        XCTAssertTrue(HotkeyFormatter.isValid(HotkeyShortcut(keyCode: 35, modifiers: HotkeyModifiers.optionKey)))
        XCTAssertTrue(HotkeyFormatter.isValid(HotkeyShortcut(keyCode: 35, modifiers: HotkeyModifiers.controlKey)))
        XCTAssertTrue(HotkeyFormatter.isValid(cmdShiftP))
        XCTAssertTrue(HotkeyShortcut.default.isValid)
    }
}
