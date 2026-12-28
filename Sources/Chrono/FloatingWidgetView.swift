import ChronoCore
import SwiftUI

struct FloatingWidgetView: View {
    let appState: AppState
    let onClose: () -> Void

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let cardSize: CGFloat = 140
    private static let outerSize: CGFloat = 148
    private static let cardCornerRadius: CGFloat = 24
    private static let ringSize: CGFloat = 76
    private static let ringLineWidth: CGFloat = 5
    private static let mascotSize: CGFloat = 54

    private var snapshot: TimerSnapshot {
        appState.snapshot
    }

    private var accentColor: Color {
        appState.accentColor
    }

    private var clampedProgress: Double {
        MascotState.clampedProgress(snapshot.progress)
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

    private var playPauseTitle: String {
        switch snapshot.state {
        case .idle:
            return "Start"
        case .running:
            return "Pause"
        case .paused:
            return "Resume"
        }
    }

    private var playPauseSymbol: String {
        snapshot.state == .running ? "pause.fill" : "play.fill"
    }

    private var playPauseAccessibilityHint: String {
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

    private var hoverAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.16)
    }

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: Self.cardCornerRadius, style: .continuous)

        ZStack {
            restingContent
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(snapshot.phase.displayName) timer")
                .accessibilityValue(countdownAccessibilityValue)

            playPauseOverlay
            closeOverlay
        }
        .frame(width: Self.cardSize, height: Self.cardSize)
        .background {
            ZStack {
                cardShape
                    .fill(.ultraThinMaterial)
                    .shadow(color: Color.black.opacity(0.18), radius: 2, x: 0, y: 1)
                cardShape
                    .fill(accentColor.opacity(0.06))
            }
        }
        .overlay {
            cardShape
                .strokeBorder(accentColor.opacity(isHovering ? 0.55 : 0.34), lineWidth: 1.25)
                .allowsHitTesting(false)
                .animation(hoverAnimation, value: isHovering)
        }
        .contentShape(cardShape)
        .onHover { hovering in
            isHovering = hovering
        }
        .onDisappear {
            isHovering = false
        }
        .frame(width: Self.outerSize, height: Self.outerSize)
    }

    private var restingContent: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.10), lineWidth: Self.ringLineWidth)

                Circle()
                    .trim(from: 0, to: CGFloat(clampedProgress))
                    .stroke(
                        accentColor,
                        style: StrokeStyle(lineWidth: Self.ringLineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .opacity(clampedProgress > 0 ? 1 : 0)
                    .animation(
                        reduceMotion ? nil : .easeInOut(duration: 0.2),
                        value: clampedProgress
                    )

                MascotView(
                    mascot: appState.settings.mascot,
                    state: appState.mascotState,
                    accentColor: accentColor,
                    size: Self.mascotSize
                )
            }
            .frame(width: Self.ringSize, height: Self.ringSize)

            countdownLabel
        }
    }

    private var countdownLabel: some View {
        Text(snapshot.formattedTime)
            .font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 0.15),
                value: snapshot.formattedTime
            )
    }

    private var playPauseOverlay: some View {
        VStack(spacing: 6) {
            ZStack {
                Color.clear
                    .frame(width: Self.ringSize, height: Self.ringSize)
                    .accessibilityHidden(true)

                Button {
                    appState.toggleStartPause()
                } label: {
                    Image(systemName: playPauseSymbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .offset(x: snapshot.state == .running ? 0 : 1)
                        .frame(width: 34, height: 34)
                        .background(accentColor.opacity(0.94), in: Circle())
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75)
                        )
                        .shadow(color: Color.black.opacity(0.22), radius: 3, x: 0, y: 1.5)
                }
                .buttonStyle(.plain)
                .opacity(isHovering ? 1 : 0)
                .scaleEffect(reduceMotion || isHovering ? 1.0 : 0.92)
                .allowsHitTesting(isHovering)
                .animation(hoverAnimation, value: isHovering)
                .help(playPauseTitle)
                .accessibilityLabel(playPauseTitle)
                .accessibilityHint(playPauseAccessibilityHint)
            }
            .frame(width: Self.ringSize, height: Self.ringSize)

            Text(snapshot.formattedTime)
                .font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .hidden()
                .accessibilityHidden(true)
        }
    }

    private var closeOverlay: some View {
        Button {
            isHovering = false
            onClose()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(Color.primary.opacity(0.85))
                .frame(width: 22, height: 22)
                .background(.regularMaterial, in: Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
        .opacity(isHovering ? 1 : 0)
        .allowsHitTesting(isHovering)
        .animation(hoverAnimation, value: isHovering)
        .help("Close floating widget")
        .accessibilityLabel("Close floating widget")
        .accessibilityHint("Hides the floating mini-widget")
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .padding(10)
    }
}
