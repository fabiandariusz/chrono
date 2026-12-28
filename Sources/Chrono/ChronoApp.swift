import ChronoCore
import SwiftUI

@main
struct ChronoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(appState: appState)
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)
    }

    private var menuBarLabel: some View {
        HStack(spacing: 4) {
            Image(systemName: "timer")
                .renderingMode(.template)
            if let text = appState.snapshot.menuBarText {
                Text(text)
                    .font(.system(.body, design: .rounded).monospacedDigit())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(menuBarAccessibilityLabel)
    }

    private var menuBarAccessibilityLabel: String {
        let phase = appState.snapshot.phase.displayName
        switch appState.snapshot.state {
        case .idle:
            return "Chrono, \(phase) timer ready"
        case .running:
            return "Chrono, \(phase), \(appState.snapshot.formattedTime) remaining"
        case .paused:
            return "Chrono, \(phase) paused, \(appState.snapshot.formattedTime) remaining"
        }
    }
}
