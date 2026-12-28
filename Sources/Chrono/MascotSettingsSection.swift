import ChronoCore
import SwiftUI

struct MascotSettingsSection: View {
    @Binding var mascot: MascotType
    @Binding var accentMode: AccentMode

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let amber = Color(red: 0.90, green: 0.62, blue: 0.18)
    static let teal = Color(red: 0.18, green: 0.64, blue: 0.66)

    static func accentColor(for phase: TimerPhase, mode: AccentMode) -> Color {
        switch mode {
        case .followPhase:
            return Theme.accentColor(for: phase)
        case .coral:
            return Theme.coral
        case .sage:
            return Theme.sage
        case .indigo:
            return Theme.indigo
        case .amber:
            return amber
        case .teal:
            return teal
        }
    }

    private var previewAccent: Color {
        Self.accentColor(for: .focus, mode: accentMode)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Companion & Theme")
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Mascot")
                        .font(.system(.subheadline, design: .rounded))

                    HStack(spacing: 6) {
                        ForEach(MascotType.allCases) { option in
                            mascotTile(for: option)
                        }
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: mascot)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Accent Color")
                            .font(.system(.subheadline, design: .rounded))

                        Spacer()

                        Text(accentMode.displayName)
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 0) {
                        ForEach(AccentMode.allCases) { mode in
                            accentSwatch(for: mode)
                            if mode != AccentMode.allCases.last {
                                Spacer(minLength: 4)
                            }
                        }
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: accentMode)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color.primary.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
            )
        }
    }

    private func mascotTile(for option: MascotType) -> some View {
        let isSelected = mascot == option
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)

        return Button {
            mascot = option
        } label: {
            VStack(spacing: 3) {
                MascotView(
                    mascot: option,
                    state: .focusing(progress: 0.72),
                    accentColor: previewAccent,
                    size: 40
                )

                Text(option.displayName)
                    .font(.system(.caption2, design: .rounded).weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 2)
            .background(
                isSelected ? previewAccent.opacity(0.14) : Color.primary.opacity(0.03),
                in: shape
            )
            .overlay(
                shape.strokeBorder(
                    isSelected ? previewAccent : Color.primary.opacity(0.08),
                    lineWidth: isSelected ? 1.5 : 0.5
                )
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help("\(option.displayName) mascot")
        .accessibilityLabel("\(option.displayName) mascot")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func accentSwatch(for mode: AccentMode) -> some View {
        let isSelected = accentMode == mode
        let ringColor: Color = mode == .followPhase ? Theme.coral : Self.accentColor(for: .focus, mode: mode)

        return Button {
            accentMode = mode
        } label: {
            ZStack {
                Circle()
                    .strokeBorder(isSelected ? ringColor : Color.clear, lineWidth: 2)
                    .frame(width: 28, height: 28)

                swatchFill(for: mode)
                    .frame(width: 21, height: 21)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                    )

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(color: Color.black.opacity(0.35), radius: 1, x: 0, y: 0.5)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(mode.displayName)
        .accessibilityLabel("\(mode.displayName) accent color")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func swatchFill(for mode: AccentMode) -> some View {
        if mode == .followPhase {
            Circle()
                .fill(
                    AngularGradient(
                        colors: [Theme.coral, Theme.sage, Theme.indigo, Theme.coral],
                        center: .center
                    )
                )
        } else {
            Circle()
                .fill(Self.accentColor(for: .focus, mode: mode))
        }
    }
}
