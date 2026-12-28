import Foundation

public enum MascotState: Sendable, Equatable {
    case idle
    case focusing(progress: Double)
    case paused(progress: Double)
    case resting(TimerPhase)
    case celebrating

    public static func clampedProgress(_ value: Double) -> Double {
        guard value.isFinite else { return 0.0 }
        let clamped = min(max(value, 0.0), 1.0)
        return clamped == 0.0 ? 0.0 : clamped
    }

    public static func state(
        from snapshot: TimerSnapshot,
        isCelebrating: Bool = false
    ) -> MascotState {
        if isCelebrating {
            return .celebrating
        }

        switch snapshot.state {
        case .idle:
            return .idle
        case .paused:
            return .paused(progress: clampedProgress(snapshot.progress))
        case .running:
            switch snapshot.phase {
            case .focus:
                return .focusing(progress: clampedProgress(snapshot.progress))
            case .shortBreak, .longBreak:
                return .resting(snapshot.phase)
            }
        }
    }

    public static func accessibilityDescription(
        mascot: MascotType,
        state: MascotState
    ) -> String {
        let name = mascot.displayName
        switch state {
        case .idle:
            return "\(name) ready to focus"
        case .focusing(let progress):
            let percent = Int((clampedProgress(progress) * 100.0).rounded())
            return "\(name) focusing, \(percent) percent complete"
        case .paused(let progress):
            let percent = Int((clampedProgress(progress) * 100.0).rounded())
            return "\(name) paused, \(percent) percent complete"
        case .resting(let phase):
            switch phase {
            case .shortBreak:
                return "\(name) resting during short break"
            case .longBreak:
                return "\(name) resting during long break"
            case .focus:
                return "\(name) resting"
            }
        case .celebrating:
            return "\(name) celebrating completion"
        }
    }
}
