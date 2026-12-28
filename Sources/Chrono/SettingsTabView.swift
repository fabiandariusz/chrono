import ChronoCore
import SwiftUI

struct SettingsTabView: View {
    let appState: AppState

    private var settings: AppSettings {
        appState.settings
    }

    private var presetBinding: Binding<TimerPreset> {
        Binding(
            get: { appState.settings.activePreset },
            set: { appState.applyPreset($0) }
        )
    }

    private var focusMinutesBinding: Binding<Int> {
        Binding(
            get: { appState.settings.focusMinutes },
            set: { newValue in appState.updateSettings { $0.focusMinutes = newValue } }
        )
    }

    private var shortBreakMinutesBinding: Binding<Int> {
        Binding(
            get: { appState.settings.shortBreakMinutes },
            set: { newValue in appState.updateSettings { $0.shortBreakMinutes = newValue } }
        )
    }

    private var longBreakMinutesBinding: Binding<Int> {
        Binding(
            get: { appState.settings.longBreakMinutes },
            set: { newValue in appState.updateSettings { $0.longBreakMinutes = newValue } }
        )
    }

    private var sessionsPerLongBreakBinding: Binding<Int> {
        Binding(
            get: { appState.settings.sessionsPerLongBreak },
            set: { newValue in appState.updateSettings { $0.sessionsPerLongBreak = newValue } }
        )
    }

    private var mascotBinding: Binding<MascotType> {
        Binding(
            get: { appState.settings.mascot },
            set: { newValue in appState.updateSettings { $0.mascot = newValue } }
        )
    }

    private var accentModeBinding: Binding<AccentMode> {
        Binding(
            get: { appState.settings.accentMode },
            set: { newValue in appState.updateSettings { $0.accentMode = newValue } }
        )
    }

    private var tickSoundBinding: Binding<TickSound> {
        Binding(
            get: { appState.settings.tickSound },
            set: { newValue in appState.updateSettings { $0.tickSound = newValue } }
        )
    }

    private var tickVolumeBinding: Binding<Double> {
        Binding(
            get: { appState.settings.tickVolume },
            set: { newValue in appState.updateSettings { $0.tickVolume = newValue } }
        )
    }

    private var tickDuringBreaksBinding: Binding<Bool> {
        Binding(
            get: { appState.settings.tickDuringBreaks },
            set: { newValue in appState.updateSettings { $0.tickDuringBreaks = newValue } }
        )
    }

    private var completionChimeBinding: Binding<ChimeSound> {
        Binding(
            get: { appState.settings.completionChime },
            set: { newValue in appState.updateSettings { $0.completionChime = newValue } }
        )
    }

    private var chimeVolumeBinding: Binding<Double> {
        Binding(
            get: { appState.settings.chimeVolume },
            set: { newValue in appState.updateSettings { $0.chimeVolume = newValue } }
        )
    }

    private var autoStartBreaksBinding: Binding<Bool> {
        Binding(
            get: { appState.settings.autoStartBreaks },
            set: { newValue in appState.updateSettings { $0.autoStartBreaks = newValue } }
        )
    }

    private var autoStartFocusBinding: Binding<Bool> {
        Binding(
            get: { appState.settings.autoStartFocus },
            set: { newValue in appState.updateSettings { $0.autoStartFocus = newValue } }
        )
    }

    private var showMenuBarCountdownBinding: Binding<Bool> {
        Binding(
            get: { appState.settings.showMenuBarCountdown },
            set: { newValue in appState.updateSettings { $0.showMenuBarCountdown = newValue } }
        )
    }

    private var globalHotkeyEnabledBinding: Binding<Bool> {
        Binding(
            get: { appState.settings.globalHotkeyEnabled },
            set: { newValue in appState.updateSettings { $0.globalHotkeyEnabled = newValue } }
        )
    }

    private var globalHotkeyShortcutBinding: Binding<HotkeyShortcut> {
        Binding(
            get: { appState.settings.globalHotkey },
            set: { newValue in appState.updateSettings { $0.globalHotkey = newValue } }
        )
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                settingsSection("Quick Preset") {
                    HStack {
                        Text("Preset")
                            .font(.system(.subheadline, design: .rounded))

                        Spacer()

                        Picker("Preset", selection: presetBinding) {
                            ForEach(TimerPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel("Timer preset")
                    }

                    HStack {
                        Text("\(settings.focusMinutes) / \(settings.shortBreakMinutes) / \(settings.longBreakMinutes) min • \(settings.sessionsPerLongBreak) sessions")
                            .font(.system(.caption2, design: .rounded).monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                }

                settingsSection("Durations") {
                    durationRow(
                        title: "Focus",
                        value: settings.focusMinutes,
                        unit: " min",
                        accessibilityUnit: "minutes",
                        range: 1...180,
                        binding: focusMinutesBinding
                    )
                    Divider()
                    durationRow(
                        title: "Short Break",
                        value: settings.shortBreakMinutes,
                        unit: " min",
                        accessibilityUnit: "minutes",
                        range: 1...60,
                        binding: shortBreakMinutesBinding
                    )
                    Divider()
                    durationRow(
                        title: "Long Break",
                        value: settings.longBreakMinutes,
                        unit: " min",
                        accessibilityUnit: "minutes",
                        range: 1...90,
                        binding: longBreakMinutesBinding
                    )
                    Divider()
                    durationRow(
                        title: "Sessions per Long Break",
                        value: settings.sessionsPerLongBreak,
                        unit: "",
                        accessibilityUnit: "sessions",
                        range: 1...12,
                        binding: sessionsPerLongBreakBinding
                    )
                }

                MascotSettingsSection(
                    mascot: mascotBinding,
                    accentMode: accentModeBinding
                )

                AudioSettingsSection(
                    tickSound: tickSoundBinding,
                    tickVolume: tickVolumeBinding,
                    tickDuringBreaks: tickDuringBreaksBinding,
                    completionChime: completionChimeBinding,
                    chimeVolume: chimeVolumeBinding,
                    onPreviewTick: { appState.previewTick() },
                    onPreviewChime: { appState.previewChime() }
                )

                settingsSection("Behavior") {
                    toggleRow("Auto-start breaks", isOn: autoStartBreaksBinding)
                    Divider()
                    toggleRow("Auto-start focus", isOn: autoStartFocusBinding)
                    Divider()
                    toggleRow("Show countdown in menu bar", isOn: showMenuBarCountdownBinding)
                }

                SystemSettingsSection(
                    launchAtLogin: appState.launchAtLoginService,
                    hotkeyEnabled: globalHotkeyEnabledBinding,
                    hotkeyShortcut: globalHotkeyShortcutBinding,
                    hotkeyError: appState.hotkeyError,
                    notificationStatus: appState.notificationService.authorizationStatusLabel,
                    onRequestNotifications: { appState.requestNotificationPermission() }
                )

                Text("Duration changes apply immediately when idle, or on the next phase.")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private func settingsSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 8) {
                content()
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

    private func durationRow(
        title: String,
        value: Int,
        unit: String,
        accessibilityUnit: String,
        range: ClosedRange<Int>,
        binding: Binding<Int>
    ) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(.subheadline, design: .rounded))
                .lineLimit(1)

            Spacer(minLength: 4)

            Text("\(value)\(unit)")
                .font(.system(.subheadline, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)

            Stepper(value: binding, in: range) {
                EmptyView()
            }
            .labelsHidden()
            .controlSize(.small)
            .accessibilityLabel(title)
            .accessibilityValue("\(value) \(accessibilityUnit)")
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(.subheadline, design: .rounded))
                .lineLimit(1)

            Spacer(minLength: 4)

            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel(title)
        }
    }
}
