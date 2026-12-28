import SwiftUI

struct HistoryTabView: View {
    let appState: AppState

    var body: some View {
        HistoryContentView(
            sessions: appState.sessions,
            dailyGoalPomodoros: appState.settings.dailyGoalPomodoros,
            accentColor: appState.accentColor,
            onUpdateDailyGoal: { goal in
                appState.updateDailyGoal(goal)
            }
        )
    }
}
