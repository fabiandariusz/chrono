import ChronoCore
import SwiftUI

struct PopoverView: View {
    let appState: AppState

    private var snapshot: TimerSnapshot {
        appState.snapshot
    }

    private var accentColor: Color {
        appState.accentColor
    }

    private var selectedTabBinding: Binding<PopoverTab> {
        Binding(
            get: { appState.selectedTab },
            set: { appState.selectedTab = $0 }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 14)
                .padding(.horizontal, 18)

            Picker("Section", selection: selectedTabBinding) {
                ForEach(PopoverTab.allCases) { tab in
                    Text(tab.displayName).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.top, 10)
            .padding(.bottom, 10)
            .padding(.horizontal, 18)
            .accessibilityLabel("Popover section")

            Divider()

            Group {
                switch appState.selectedTab {
                case .timer:
                    TimerTabView(appState: appState)
                case .history:
                    HistoryTabView(appState: appState)
                case .settings:
                    SettingsTabView(appState: appState)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            footer
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
        }
        .frame(width: 330, height: 540)
        .background(.ultraThinMaterial)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Text("Chrono")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.primary)

            Spacer()

            Button {
                appState.toggleFloatingWidget()
            } label: {
                Image(systemName: "pip.enter")
                    .font(.system(.body, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Toggle floating mini-widget")
            .accessibilityLabel("Toggle floating mini-widget")
            .accessibilityHint("Shows or hides the always-on-top mini timer")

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
