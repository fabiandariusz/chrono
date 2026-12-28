import ChronoCore
import SwiftUI

enum Theme {
    static let coral = Color(red: 0.91, green: 0.365, blue: 0.29)
    static let sage = Color(red: 0.298, green: 0.651, blue: 0.478)
    static let indigo = Color(red: 0.357, green: 0.435, blue: 0.910)

    static func accentColor(for phase: TimerPhase) -> Color {
        switch phase {
        case .focus:
            return coral
        case .shortBreak:
            return sage
        case .longBreak:
            return indigo
        }
    }

    static func accentColor(for phase: TimerPhase, mode: AccentMode) -> Color {
        MascotSettingsSection.accentColor(for: phase, mode: mode)
    }
}
