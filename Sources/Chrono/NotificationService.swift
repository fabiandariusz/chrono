import ChronoCore
import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class NotificationService {
    private static let unbundledStatusLabel = "Unavailable (requires .app bundle)"

    private(set) var authorizationStatusLabel: String

    @ObservationIgnored
    // UNUserNotificationCenter holds a weak reference to its delegate, so this owner must retain it.
    // swiftlint:disable:next weak_delegate
    private let presentationDelegate = NotificationPresentationDelegate()

    @ObservationIgnored
    // Boolean flag whose name ends in "Delegate"; triggers SwiftLint's name-based rule.
    // swiftlint:disable:next weak_delegate
    private var hasConfiguredDelegate = false

    @ObservationIgnored
    private var hasAttemptedPermissionRequest = false

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    init() {
        if Bundle.main.bundleURL.pathExtension == "app" {
            self.authorizationStatusLabel = "Not enabled"
        } else {
            self.authorizationStatusLabel = Self.unbundledStatusLabel
        }
    }

    func requestPermissionIfNeeded() {
        guard isBundledApp else {
            authorizationStatusLabel = Self.unbundledStatusLabel
            return
        }

        configureDelegateIfNeeded()

        Task { [weak self] in
            guard let self else { return }
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()

            if settings.authorizationStatus == .notDetermined && !self.hasAttemptedPermissionRequest {
                self.hasAttemptedPermissionRequest = true
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }

            await self.refreshStatus()
        }
    }

    func refreshStatus() async {
        guard isBundledApp else {
            authorizationStatusLabel = Self.unbundledStatusLabel
            return
        }

        configureDelegateIfNeeded()
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatusLabel = Self.statusLabel(for: settings.authorizationStatus)
    }

    func notifyPhaseComplete(
        completed: TimerPhase,
        next: TimerPhase,
        nextDurationMinutes: Int
    ) {
        guard isBundledApp else { return }

        configureDelegateIfNeeded()
        let minutes = max(1, nextDurationMinutes)
        let title = "\(completed.displayName) complete"
        let body: String
        switch next {
        case .focus:
            body = "Time for a \(minutes)-minute focus session."
        case .shortBreak, .longBreak:
            body = "Time for a \(minutes)-minute \(next.displayName.lowercased())."
        }

        Task {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized ||
                    settings.authorizationStatus == .provisional else {
                return
            }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: "chrono.phase.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            try? await center.add(request)
        }
    }

    private func configureDelegateIfNeeded() {
        guard isBundledApp, !hasConfiguredDelegate else { return }
        let center = UNUserNotificationCenter.current()
        if center.delegate == nil {
            center.delegate = presentationDelegate
        }
        hasConfiguredDelegate = true
    }

    private static func statusLabel(for status: UNAuthorizationStatus) -> String {
        switch status {
        case .authorized:
            return "Enabled"
        case .provisional:
            return "Provisional"
        case .denied:
            return "Denied in System Settings"
        case .notDetermined:
            return "Not enabled"
        @unknown default:
            return "Unknown"
        }
    }
}

private final class NotificationPresentationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
