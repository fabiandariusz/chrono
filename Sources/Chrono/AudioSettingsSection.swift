import ChronoCore
import SwiftUI

struct AudioSettingsSection: View {
    @Binding var tickSound: TickSound
    @Binding var tickVolume: Double
    @Binding var tickDuringBreaks: Bool
    @Binding var completionChime: ChimeSound
    @Binding var chimeVolume: Double
    let onPreviewTick: () -> Void
    let onPreviewChime: () -> Void

    private var tickPercent: Int {
        Int((clamped(tickVolume) * 100.0).rounded())
    }

    private var chimePercent: Int {
        Int((clamped(chimeVolume) * 100.0).rounded())
    }

    private var canPreviewTick: Bool {
        tickSound != .silent && clamped(tickVolume) > 0.0
    }

    private var canPreviewChime: Bool {
        completionChime != .silent && clamped(chimeVolume) > 0.0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Audio")
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Tick sound")
                        .font(.system(.subheadline, design: .rounded))

                    HStack(spacing: 8) {
                        Picker("Tick sound", selection: $tickSound) {
                            ForEach(TickSound.allCases) { sound in
                                Text(sound.displayName).tag(sound)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel("Tick sound")

                        previewButton(
                            accessibilityLabel: "Preview tick sound",
                            isEnabled: canPreviewTick,
                            action: onPreviewTick
                        )
                    }
                }

                volumeRow(
                    title: "Tick volume",
                    percent: tickPercent,
                    value: $tickVolume
                )

                HStack(spacing: 8) {
                    Text("Tick during breaks")
                        .font(.system(.subheadline, design: .rounded))
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Toggle("Tick during breaks", isOn: $tickDuringBreaks)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .accessibilityLabel("Tick during breaks")
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Completion chime")
                        .font(.system(.subheadline, design: .rounded))

                    HStack(spacing: 8) {
                        Picker("Completion chime", selection: $completionChime) {
                            ForEach(ChimeSound.allCases) { sound in
                                Text(sound.displayName).tag(sound)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel("Completion chime")

                        previewButton(
                            accessibilityLabel: "Preview completion chime",
                            isEnabled: canPreviewChime,
                            action: onPreviewChime
                        )
                    }
                }

                volumeRow(
                    title: "Chime volume",
                    percent: chimePercent,
                    value: $chimeVolume
                )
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

    private func volumeRow(
        title: String,
        percent: Int,
        value: Binding<Double>
    ) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 82, alignment: .leading)
                .lineLimit(1)

            Slider(value: value, in: 0.0...1.0)
                .controlSize(.small)
                .accessibilityLabel(title)
                .accessibilityValue("\(percent) percent")

            Text("\(percent)%")
                .font(.system(.caption, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }

    private func previewButton(
        accessibilityLabel: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label("Preview", systemImage: "play.fill")
                .font(.system(.caption, design: .rounded).weight(.medium))
                .labelStyle(.titleAndIcon)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .disabled(!isEnabled)
        .help(accessibilityLabel)
        .accessibilityLabel(accessibilityLabel)
    }

    private func clamped(_ value: Double) -> Double {
        guard value.isFinite else { return 0.0 }
        return min(max(value, 0.0), 1.0)
    }
}
