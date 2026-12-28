import AppKit
import ChronoCore
import SwiftUI

struct SystemSettingsSection: View {
    let launchAtLogin: LaunchAtLoginService
    @Binding var hotkeyEnabled: Bool
    @Binding var hotkeyShortcut: HotkeyShortcut
    let hotkeyError: String?
    let notificationStatus: String
    let onRequestNotifications: () -> Void

    @State private var isRecording = false
    @State private var keyMonitor: Any?
    @State private var recordingHint: String?

    init(
        launchAtLogin: LaunchAtLoginService,
        hotkeyEnabled: Binding<Bool>,
        hotkeyShortcut: Binding<HotkeyShortcut>,
        hotkeyError: String?,
        notificationStatus: String,
        onRequestNotifications: @escaping () -> Void
    ) {
        self.launchAtLogin = launchAtLogin
        self._hotkeyEnabled = hotkeyEnabled
        self._hotkeyShortcut = hotkeyShortcut
        self.hotkeyError = hotkeyError
        self.notificationStatus = notificationStatus
        self.onRequestNotifications = onRequestNotifications
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { launchAtLogin.setEnabled($0) }
        )
    }

    private var showEnableNotificationsButton: Bool {
        let normalized = notificationStatus.lowercased()
        return normalized != "enabled" &&
            normalized != "provisional" &&
            !normalized.contains("unavailable")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("System")
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 8) {
                launchAtLoginRow
                Divider()
                hotkeySection
                Divider()
                notificationsRow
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
        .onAppear {
            launchAtLogin.refresh()
        }
        .onDisappear {
            stopRecording()
        }
        .onChange(of: hotkeyEnabled) { _, isEnabled in
            if !isEnabled {
                stopRecording()
            }
        }
    }

    private var launchAtLoginRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("Launch at Login")
                    .font(.system(.subheadline, design: .rounded))
                    .lineLimit(1)

                Spacer(minLength: 4)

                Toggle("Launch at Login", isOn: launchAtLoginBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .accessibilityLabel("Launch at Login")
            }

            if let message = launchAtLogin.statusMessage {
                Text(message)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var hotkeySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Global Start/Pause")
                    .font(.system(.subheadline, design: .rounded))
                    .lineLimit(1)

                Spacer(minLength: 4)

                Toggle("Global Start/Pause", isOn: $hotkeyEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .accessibilityLabel("Global Start/Pause hotkey")
            }

            HStack(spacing: 6) {
                Text("Shortcut")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 4)

                Text(isRecording ? "Press keys…" : HotkeyFormatter.displayString(for: hotkeyShortcut))
                    .font(.system(.caption, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(isRecording ? Color.accentColor : Color.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        isRecording ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(
                                isRecording ? Color.accentColor.opacity(0.5) : Color.primary.opacity(0.12),
                                lineWidth: 0.5
                            )
                    )
                    .accessibilityLabel(isRecording ? "Recording shortcut" : "Current shortcut \(HotkeyFormatter.displayString(for: hotkeyShortcut))")

                Button(isRecording ? "Cancel" : "Record") {
                    if isRecording {
                        stopRecording()
                    } else {
                        startRecording()
                    }
                }
                .controlSize(.small)
                .disabled(!hotkeyEnabled)
                .accessibilityLabel(isRecording ? "Cancel shortcut recording" : "Record global hotkey")
            }
            .opacity(hotkeyEnabled ? 1.0 : 0.55)

            if isRecording {
                Text(recordingHint ?? "Requires ⌘, ⌥, or ⌃. Press Esc to cancel.")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(recordingHint == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.orange))
                    .fixedSize(horizontal: false, vertical: true)
            } else if let hotkeyError {
                Text(hotkeyError)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var notificationsRow: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Notifications")
                    .font(.system(.subheadline, design: .rounded))
                    .lineLimit(1)

                Text(notificationStatus)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            if showEnableNotificationsButton {
                Button("Enable") {
                    onRequestNotifications()
                }
                .controlSize(.small)
                .accessibilityLabel("Enable notifications")
            }
        }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        recordingHint = nil
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated {
                handleRecordedKeyEvent(event)
            }
        }
    }

    private func stopRecording() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        isRecording = false
        recordingHint = nil
    }

    private func handleRecordedKeyEvent(_ event: NSEvent) -> NSEvent? {
        // Escape cancels recording without changing the stored shortcut.
        if event.keyCode == 53 {
            stopRecording()
            return nil
        }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let modifiers = HotkeyFormatter.carbonModifiers(
            command: flags.contains(.command),
            option: flags.contains(.option),
            control: flags.contains(.control),
            shift: flags.contains(.shift)
        )
        let candidate = HotkeyShortcut(keyCode: UInt32(event.keyCode), modifiers: modifiers)

        guard HotkeyFormatter.isValid(candidate) else {
            recordingHint = "Requires ⌘, ⌥, or ⌃"
            return nil
        }

        hotkeyShortcut = candidate
        stopRecording()
        return nil
    }
}
