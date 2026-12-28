import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class LaunchAtLoginService {
    private static let moveToApplicationsMessage =
        "Move Chrono.app to /Applications to enable Launch at Login."

    private(set) var isEnabled: Bool = false
    private(set) var statusMessage: String?

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    private var isInApplicationsFolder: Bool {
        isBundledApp && Bundle.main.bundleURL.path.hasPrefix("/Applications/")
    }

    init() {
        refresh()
    }

    func refresh() {
        guard isBundledApp else {
            isEnabled = false
            statusMessage = Self.moveToApplicationsMessage
            return
        }

        switch SMAppService.mainApp.status {
        case .enabled:
            isEnabled = true
            statusMessage = nil
        case .requiresApproval:
            isEnabled = false
            statusMessage = "Approve Chrono in System Settings > General > Login Items."
        case .notFound:
            isEnabled = false
            statusMessage = isInApplicationsFolder
                ? "Launch at Login is unavailable for this build."
                : Self.moveToApplicationsMessage
        case .notRegistered:
            isEnabled = false
            statusMessage = isInApplicationsFolder ? nil : Self.moveToApplicationsMessage
        @unknown default:
            isEnabled = false
            statusMessage = "Unable to determine Launch at Login status."
        }
    }

    func setEnabled(_ enabled: Bool) {
        guard isBundledApp else {
            isEnabled = false
            statusMessage = Self.moveToApplicationsMessage
            return
        }

        if enabled && !isInApplicationsFolder {
            isEnabled = false
            statusMessage = Self.moveToApplicationsMessage
            return
        }

        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            isEnabled = (SMAppService.mainApp.status == .enabled)
            if enabled && !isInApplicationsFolder {
                statusMessage = Self.moveToApplicationsMessage
            } else {
                statusMessage = enabled
                    ? "Could not enable Launch at Login: \(error.localizedDescription)"
                    : "Could not disable Launch at Login: \(error.localizedDescription)"
            }
        }
    }
}
