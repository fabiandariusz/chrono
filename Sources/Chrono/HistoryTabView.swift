import SwiftUI

struct HistoryTabView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(.secondary)

            Text("Session History")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.primary)

            Text("Daily goals, streaks, 7-day charts, and recent sessions are coming in the next update.")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 220)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Session History. Daily goals, streaks, 7-day charts, and recent sessions are coming in the next update.")
    }
}
