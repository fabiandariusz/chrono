import ChronoCore
import SwiftUI

struct TimerTabView: View {
    let appState: AppState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var snapshot: TimerSnapshot {
        appState.snapshot
    }

    private var clampedProgress: Double {
        min(max(snapshot.progress, 0), 1)
    }

    private var accentColor: Color {
        appState.accentColor
    }

    private var stateCaption: String {
        if appState.isCelebrating {
            return "Complete!"
        }
        switch snapshot.state {
        case .idle:
            return "Ready"
        case .running:
            return snapshot.phase == .focus ? "Focusing" : "On Break"
        case .paused:
            return "Paused"
        }
    }

    private var primaryButtonTitle: String {
        switch snapshot.state {
        case .idle:
            return "Start"
        case .running:
            return "Pause"
        case .paused:
            return "Resume"
        }
    }

    private var primaryButtonSymbol: String {
        snapshot.state == .running ? "pause.fill" : "play.fill"
    }

    private var primaryButtonAccessibilityHint: String {
        switch snapshot.state {
        case .idle:
            return "Starts the \(snapshot.phase.displayName.lowercased()) countdown"
        case .running:
            return "Pauses the countdown"
        case .paused:
            return "Resumes the countdown"
        }
    }

    private var countdownAccessibilityValue: String {
        let percentComplete = Int((clampedProgress * 100).rounded())
        let mascotDescription = MascotState.accessibilityDescription(
            mascot: appState.settings.mascot,
            state: appState.mascotState
        )
        return "\(snapshot.formattedTime) remaining, \(stateCaption), \(percentComplete) percent complete, \(mascotDescription)"
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            progressRing

            cycleDots
                .padding(.top, 14)

            Spacer(minLength: 16)

            controls
                .padding(.horizontal, 20)

            Spacer(minLength: 14)
        }
    }

    private var progressRing: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: 10)

            Circle()
                .trim(from: 0, to: CGFloat(clampedProgress))
                .stroke(
                    accentColor,
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .opacity(clampedProgress > 0 ? 1 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: clampedProgress)

            VStack(spacing: 2) {
                MascotView(
                    mascot: appState.settings.mascot,
                    state: appState.mascotState,
                    accentColor: accentColor,
                    size: 78
                )

                Text(snapshot.formattedTime)
                    .font(.system(size: 32, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: snapshot.formattedTime)

                Text(stateCaption)
                    .font(.system(.caption, design: .rounded).weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 196, height: 196)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(snapshot.phase.displayName) timer")
        .accessibilityValue(countdownAccessibilityValue)
    }

    private var cycleDots: some View {
        let total = max(1, snapshot.sessionsPerLongBreak)
        let filled = min(max(snapshot.completedInCycle, 0), total)

        return HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < filled ? accentColor : Color.primary.opacity(0.14))
                    .frame(width: 8, height: 8)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                index < filled ? Color.clear : Color.primary.opacity(0.18),
                                lineWidth: 0.5
                            )
                    )
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: filled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cycle progress")
        .accessibilityValue("\(filled) of \(total) focus sessions completed before long break")
    }

    private var controls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    appState.toggleStartPause()
                } label: {
                    Label(primaryButtonTitle, systemImage: primaryButtonSymbol)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 20)
                }
                .buttonStyle(.borderedProminent)
                .tint(accentColor)
                .controlSize(.large)
                .accessibilityLabel(primaryButtonTitle)
                .accessibilityHint(primaryButtonAccessibilityHint)

                Button {
                    appState.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(.body, weight: .semibold))
                        .frame(minWidth: 20, minHeight: 20)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(snapshot.state == .idle)
                .help("Stop and reset")
                .accessibilityLabel("Stop and reset")
                .accessibilityHint("Resets the timer to its full duration")
            }

            HStack(spacing: 8) {
                Button {
                    appState.extendFiveMinutes()
                } label: {
                    Label("+5 min", systemImage: "plus.circle")
                        .font(.system(.caption, design: .rounded).weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 16)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(snapshot.state == .idle)
                .help("Add 5 minutes to the current phase")
                .accessibilityLabel("Add 5 minutes")
                .accessibilityHint("Extends the active timer by 5 minutes")

                Button {
                    appState.skipPhase()
                } label: {
                    Label("Skip", systemImage: "forward.end.fill")
                        .font(.system(.caption, design: .rounded).weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 16)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Skip to the next phase")
                .accessibilityLabel("Skip phase")
                .accessibilityHint("Advances to the next phase without counting a completed focus session")
            }
        }
    }
}
