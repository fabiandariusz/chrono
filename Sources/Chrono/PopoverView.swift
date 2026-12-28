import ChronoCore
import SwiftUI

struct PopoverView: View {
    let appState: AppState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var snapshot: TimerSnapshot {
        appState.snapshot
    }

    private var clampedProgress: Double {
        min(max(snapshot.progress, 0), 1)
    }

    private var accentColor: Color {
        switch snapshot.phase {
        case .focus:
            return Color(red: 0.91, green: 0.365, blue: 0.29)
        case .shortBreak:
            return Color(red: 0.298, green: 0.651, blue: 0.478)
        case .longBreak:
            return Color(red: 0.357, green: 0.435, blue: 0.91)
        }
    }

    private var stateCaption: String {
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
        return "\(snapshot.formattedTime) remaining, \(stateCaption), \(percentComplete) percent complete"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 16)
                .padding(.horizontal, 20)

            Spacer(minLength: 14)

            progressRing

            Spacer(minLength: 18)

            controls
                .padding(.horizontal, 20)

            Spacer(minLength: 16)

            Divider()

            footer
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
        }
        .frame(width: 280, height: 360)
        .background(.ultraThinMaterial)
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Chrono")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.primary)

            Spacer()

            Text(snapshot.phase.displayName)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(accentColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(accentColor.opacity(0.14), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(accentColor.opacity(0.28), lineWidth: 0.5)
                )
                .accessibilityLabel("Current phase: \(snapshot.phase.displayName)")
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

            VStack(spacing: 4) {
                Text(snapshot.formattedTime)
                    .font(.system(size: 42, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: snapshot.formattedTime)

                Text(stateCaption)
                    .font(.system(.caption, design: .rounded).weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 176, height: 176)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(snapshot.phase.displayName) timer")
        .accessibilityValue(countdownAccessibilityValue)
    }

    private var controls: some View {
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
    }

    private var footer: some View {
        HStack {
            Spacer()

            Button {
                appState.quit()
            } label: {
                HStack(spacing: 4) {
                    Text("Quit Chrono")
                    Text("⌘Q")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.tertiary)
                }
                .font(.system(.caption, design: .rounded))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .keyboardShortcut("q", modifiers: .command)
            .accessibilityLabel("Quit Chrono")
            .accessibilityHint("Closes the Chrono menu bar app")
        }
    }
}
