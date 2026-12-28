import Foundation

public enum TimerPreset: String, Codable, Sendable, CaseIterable, Identifiable {
    case classic
    case deepWork
    case ultradian
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .classic:
            return "Classic"
        case .deepWork:
            return "Deep Work"
        case .ultradian:
            return "Ultradian"
        case .custom:
            return "Custom"
        }
    }

    public var focusMinutes: Int? {
        switch self {
        case .classic:
            return 25
        case .deepWork:
            return 50
        case .ultradian:
            return 90
        case .custom:
            return nil
        }
    }

    public var shortBreakMinutes: Int? {
        switch self {
        case .classic:
            return 5
        case .deepWork:
            return 10
        case .ultradian:
            return 20
        case .custom:
            return nil
        }
    }

    public var longBreakMinutes: Int? {
        switch self {
        case .classic:
            return 15
        case .deepWork:
            return 20
        case .ultradian:
            return 30
        case .custom:
            return nil
        }
    }

    public var defaultSessionsPerLongBreak: Int? {
        switch self {
        case .classic, .deepWork, .ultradian:
            return 4
        case .custom:
            return nil
        }
    }
}

public enum TickSound: String, Codable, Sendable, CaseIterable, Identifiable {
    case mechanicalClock
    case woodenMetronome
    case softTactileClick
    case vintageKitchenTimer
    case gentleWaterDrop
    case silent

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .mechanicalClock:
            return "Mechanical Clock"
        case .woodenMetronome:
            return "Wooden Metronome"
        case .softTactileClick:
            return "Soft Tactile Click"
        case .vintageKitchenTimer:
            return "Vintage Kitchen Timer"
        case .gentleWaterDrop:
            return "Gentle Water Drop"
        case .silent:
            return "Silent"
        }
    }
}

public enum ChimeSound: String, Codable, Sendable, CaseIterable, Identifiable {
    case classicBell
    case softChime
    case warmMarimba
    case silent

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .classicBell:
            return "Classic Bell"
        case .softChime:
            return "Soft Chime"
        case .warmMarimba:
            return "Warm Marimba"
        case .silent:
            return "Silent"
        }
    }
}

public enum MascotType: String, Codable, Sendable, CaseIterable, Identifiable {
    case cat
    case sprout
    case owl
    case tomato

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .cat:
            return "Cat"
        case .sprout:
            return "Sprout"
        case .owl:
            return "Owl"
        case .tomato:
            return "Tomato"
        }
    }
}

public enum AccentMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case followPhase
    case coral
    case sage
    case indigo
    case amber
    case teal

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .followPhase:
            return "Follow Phase"
        case .coral:
            return "Coral"
        case .sage:
            return "Sage"
        case .indigo:
            return "Indigo"
        case .amber:
            return "Amber"
        case .teal:
            return "Teal"
        }
    }
}

public struct HotkeyShortcut: Codable, Sendable, Equatable {
    public var keyCode: UInt32
    public var modifiers: UInt32

    /// Default global shortcut: Control + Option + Space (controlKey | optionKey = 0x1000 | 0x0800 = 6144).
    public static let `default` = HotkeyShortcut(keyCode: 49, modifiers: 6144)

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

public struct CodablePoint: Codable, Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct AppSettings: Codable, Sendable, Equatable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var focusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    public var sessionsPerLongBreak: Int
    public var autoStartBreaks: Bool
    public var autoStartFocus: Bool
    public var tickSound: TickSound
    public var tickVolume: Double
    public var tickDuringBreaks: Bool
    public var completionChime: ChimeSound
    public var chimeVolume: Double
    public var mascot: MascotType
    public var accentMode: AccentMode
    public var dailyGoalPomodoros: Int
    public var showMenuBarCountdown: Bool
    public var activeTaskID: UUID?
    public var tasksDrawerExpanded: Bool
    public var floatingWidgetOrigin: CodablePoint?
    public var globalHotkeyEnabled: Bool
    public var globalHotkey: HotkeyShortcut

    public init(
        schemaVersion: Int = AppSettings.currentSchemaVersion,
        focusMinutes: Int = 25,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        sessionsPerLongBreak: Int = 4,
        autoStartBreaks: Bool = false,
        autoStartFocus: Bool = false,
        tickSound: TickSound = .mechanicalClock,
        tickVolume: Double = 0.6,
        tickDuringBreaks: Bool = false,
        completionChime: ChimeSound = .classicBell,
        chimeVolume: Double = 0.8,
        mascot: MascotType = .sprout,
        accentMode: AccentMode = .followPhase,
        dailyGoalPomodoros: Int = 8,
        showMenuBarCountdown: Bool = true,
        activeTaskID: UUID? = nil,
        tasksDrawerExpanded: Bool = true,
        floatingWidgetOrigin: CodablePoint? = nil,
        globalHotkeyEnabled: Bool = true,
        globalHotkey: HotkeyShortcut = .default
    ) {
        self.schemaVersion = schemaVersion
        self.focusMinutes = focusMinutes
        self.shortBreakMinutes = shortBreakMinutes
        self.longBreakMinutes = longBreakMinutes
        self.sessionsPerLongBreak = sessionsPerLongBreak
        self.autoStartBreaks = autoStartBreaks
        self.autoStartFocus = autoStartFocus
        self.tickSound = tickSound
        self.tickVolume = tickVolume
        self.tickDuringBreaks = tickDuringBreaks
        self.completionChime = completionChime
        self.chimeVolume = chimeVolume
        self.mascot = mascot
        self.accentMode = accentMode
        self.dailyGoalPomodoros = dailyGoalPomodoros
        self.showMenuBarCountdown = showMenuBarCountdown
        self.activeTaskID = activeTaskID
        self.tasksDrawerExpanded = tasksDrawerExpanded
        self.floatingWidgetOrigin = floatingWidgetOrigin
        self.globalHotkeyEnabled = globalHotkeyEnabled
        self.globalHotkey = globalHotkey
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case focusMinutes
        case shortBreakMinutes
        case longBreakMinutes
        case sessionsPerLongBreak
        case autoStartBreaks
        case autoStartFocus
        case tickSound
        case tickVolume
        case tickDuringBreaks
        case completionChime
        case chimeVolume
        case mascot
        case accentMode
        case dailyGoalPomodoros
        case showMenuBarCountdown
        case activeTaskID
        case tasksDrawerExpanded
        case floatingWidgetOrigin
        case globalHotkeyEnabled
        case globalHotkey
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()

        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? defaults.schemaVersion
        self.focusMinutes = try container.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? defaults.focusMinutes
        self.shortBreakMinutes = try container.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? defaults.shortBreakMinutes
        self.longBreakMinutes = try container.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? defaults.longBreakMinutes
        self.sessionsPerLongBreak = try container.decodeIfPresent(Int.self, forKey: .sessionsPerLongBreak) ?? defaults.sessionsPerLongBreak
        self.autoStartBreaks = try container.decodeIfPresent(Bool.self, forKey: .autoStartBreaks) ?? defaults.autoStartBreaks
        self.autoStartFocus = try container.decodeIfPresent(Bool.self, forKey: .autoStartFocus) ?? defaults.autoStartFocus
        self.tickSound = try container.decodeIfPresent(TickSound.self, forKey: .tickSound) ?? defaults.tickSound
        self.tickVolume = try container.decodeIfPresent(Double.self, forKey: .tickVolume) ?? defaults.tickVolume
        self.tickDuringBreaks = try container.decodeIfPresent(Bool.self, forKey: .tickDuringBreaks) ?? defaults.tickDuringBreaks
        self.completionChime = try container.decodeIfPresent(ChimeSound.self, forKey: .completionChime) ?? defaults.completionChime
        self.chimeVolume = try container.decodeIfPresent(Double.self, forKey: .chimeVolume) ?? defaults.chimeVolume
        self.mascot = try container.decodeIfPresent(MascotType.self, forKey: .mascot) ?? defaults.mascot
        self.accentMode = try container.decodeIfPresent(AccentMode.self, forKey: .accentMode) ?? defaults.accentMode
        self.dailyGoalPomodoros = try container.decodeIfPresent(Int.self, forKey: .dailyGoalPomodoros) ?? defaults.dailyGoalPomodoros
        self.showMenuBarCountdown = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarCountdown) ?? defaults.showMenuBarCountdown
        self.activeTaskID = try container.decodeIfPresent(UUID.self, forKey: .activeTaskID) ?? defaults.activeTaskID
        self.tasksDrawerExpanded = try container.decodeIfPresent(Bool.self, forKey: .tasksDrawerExpanded) ?? defaults.tasksDrawerExpanded
        self.floatingWidgetOrigin = try container.decodeIfPresent(CodablePoint.self, forKey: .floatingWidgetOrigin) ?? defaults.floatingWidgetOrigin
        self.globalHotkeyEnabled = try container.decodeIfPresent(Bool.self, forKey: .globalHotkeyEnabled) ?? defaults.globalHotkeyEnabled
        self.globalHotkey = try container.decodeIfPresent(HotkeyShortcut.self, forKey: .globalHotkey) ?? defaults.globalHotkey
        self.clamp()
    }

    public mutating func clamp() {
        focusMinutes = Self.clamp(focusMinutes, to: 1...180)
        shortBreakMinutes = Self.clamp(shortBreakMinutes, to: 1...60)
        longBreakMinutes = Self.clamp(longBreakMinutes, to: 1...90)
        sessionsPerLongBreak = Self.clamp(sessionsPerLongBreak, to: 1...12)
        tickVolume = Self.clamp(tickVolume, to: 0.0...1.0)
        chimeVolume = Self.clamp(chimeVolume, to: 0.0...1.0)
        dailyGoalPomodoros = Self.clamp(dailyGoalPomodoros, to: 1...50)
    }

    public var activePreset: TimerPreset {
        for preset in [TimerPreset.classic, .deepWork, .ultradian] {
            if focusMinutes == preset.focusMinutes &&
                shortBreakMinutes == preset.shortBreakMinutes &&
                longBreakMinutes == preset.longBreakMinutes {
                return preset
            }
        }
        return .custom
    }

    public mutating func applyPreset(_ preset: TimerPreset) {
        guard
            let focus = preset.focusMinutes,
            let shortBreak = preset.shortBreakMinutes,
            let longBreak = preset.longBreakMinutes
        else {
            return
        }
        focusMinutes = focus
        shortBreakMinutes = shortBreak
        longBreakMinutes = longBreak
        clamp()
    }

    private static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        guard !value.isNaN else { return range.lowerBound }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}
