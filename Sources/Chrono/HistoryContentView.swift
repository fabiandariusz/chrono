import ChronoCore
import Foundation
import SwiftUI

struct HistoryContentView: View {
    let sessions: [PomodoroSession]
    let dailyGoalPomodoros: Int
    let accentColor: Color
    let onUpdateDailyGoal: (Int) -> Void

    private var dailyGoalBinding: Binding<Int> {
        Binding(
            get: { min(max(dailyGoalPomodoros, 1), 50) },
            set: { newValue in
                onUpdateDailyGoal(min(max(newValue, 1), 50))
            }
        )
    }

    private var sortedSessions: [PomodoroSession] {
        sessions.sorted { $0.endedAt > $1.endedAt }
    }

    var body: some View {
        let now = Date()
        let calendar = Calendar.current
        let stats = StatsAggregator.compute(
            sessions: sessions,
            dailyGoalPomodoros: dailyGoalPomodoros,
            now: now,
            calendar: calendar
        )
        let recent = sortedSessions

        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                todayCard(stats: stats)
                streaksStrip(stats: stats)
                weeklyChartCard(stats: stats, now: now, calendar: calendar)
                recentSessionsSection(recent, now: now, calendar: calendar)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private func todayCard(stats: HistoryStats) -> some View {
        let progressColor = stats.dailyGoalProgress >= 1.0 ? Theme.sage : accentColor
        let goalPercent = Int((stats.dailyGoalProgress * 100).rounded())

        return sectionContainer("Today") {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(stats.todayCompletedPomodoros)")
                        .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(.primary)
                    Text("Completed")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()
                    .frame(height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(stats.todayFocusMinutes)m")
                        .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(.primary)
                    Text("Focus Time")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                "Today: \(stats.todayCompletedPomodoros) completed \(pomodoroWord(stats.todayCompletedPomodoros)), \(stats.todayFocusMinutes) focus \(minuteWord(stats.todayFocusMinutes)), \(goalPercent) percent of daily goal"
            )

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))

                    if stats.dailyGoalProgress > 0 {
                        Capsule()
                            .fill(progressColor)
                            .frame(width: max(0, proxy.size.width * CGFloat(stats.dailyGoalProgress)))
                    }
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)

            HStack(spacing: 6) {
                Text("Daily Goal: \(stats.todayCompletedPomodoros)/\(stats.dailyGoalPomodoros)")
                    .font(.system(.caption, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Stepper(value: dailyGoalBinding, in: 1...50) {
                    EmptyView()
                }
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("Daily Pomodoro goal")
                .accessibilityValue("\(stats.dailyGoalPomodoros) \(pomodoroWord(stats.dailyGoalPomodoros))")
            }
        }
    }

    private func streaksStrip(stats: HistoryStats) -> some View {
        HStack(spacing: 8) {
            streakCard(
                title: "Current Streak",
                days: stats.currentStreak,
                systemImage: "flame.fill",
                iconColor: stats.currentStreak > 0 ? Theme.coral : .secondary
            )
            streakCard(
                title: "Best Streak",
                days: stats.bestStreak,
                systemImage: "trophy.fill",
                iconColor: stats.bestStreak > 0 ? Theme.indigo : .secondary
            )
        }
    }

    private func streakCard(
        title: String,
        days: Int,
        systemImage: String,
        iconColor: Color
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(iconColor)

            VStack(alignment: .leading, spacing: 1) {
                Text("\(days) \(dayWord(days))")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(title)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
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
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(days) \(dayWord(days))")
    }

    private func weeklyChartCard(
        stats: HistoryStats,
        now: Date,
        calendar: Calendar
    ) -> some View {
        let maxCount = max(stats.lastSevenDays.map(\.completedPomodoros).max() ?? 0, 1)
        let weeklyTotal = stats.lastSevenDays.reduce(0) { $0 + $1.completedPomodoros }

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Last 7 Days")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(weeklyTotal) done")
                    .font(.system(.caption2, design: .rounded).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 4)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(stats.lastSevenDays) { day in
                    let isToday = calendar.isDate(day.dayStart, inSameDayAs: now)
                    chartBar(for: day, maxCount: maxCount, isToday: isToday)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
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

    private func chartBar(
        for day: DaySummary,
        maxCount: Int,
        isToday: Bool
    ) -> some View {
        let barAreaHeight: CGFloat = 54
        let filledHeight: CGFloat = day.completedPomodoros > 0
            ? max(8, CGFloat(day.completedPomodoros) / CGFloat(maxCount) * barAreaHeight)
            : 4
        let fillColor: Color = {
            if day.completedPomodoros == 0 {
                return Color.primary.opacity(0.10)
            }
            return isToday ? accentColor : accentColor.opacity(0.65)
        }()

        return VStack(spacing: 4) {
            Text(day.completedPomodoros > 0 ? "\(day.completedPomodoros)" : " ")
                .font(.system(size: 10, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(isToday ? .primary : .secondary)
                .frame(height: 12)

            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
                    .frame(width: 18, height: barAreaHeight)

                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(fillColor)
                    .frame(width: 18, height: filledHeight)
            }

            Text(day.label)
                .font(.system(size: 10, weight: isToday ? .semibold : .regular, design: .rounded))
                .foregroundStyle(isToday ? .primary : .secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(day.label): \(day.completedPomodoros) completed \(pomodoroWord(day.completedPomodoros)), \(day.focusMinutes) focus \(minuteWord(day.focusMinutes))"
        )
    }

    private func recentSessionsSection(
        _ recent: [PomodoroSession],
        now: Date,
        calendar: Calendar
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent Sessions")
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            if recent.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "clock.badge.checkmark")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(.tertiary)

                    Text("No sessions yet")
                        .font(.system(.subheadline, design: .rounded).weight(.medium))
                        .foregroundStyle(.secondary)

                    Text("Completed focus sessions and stops after 1 minute appear here.")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 18)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .background(
                    Color.primary.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                )
                .accessibilityElement(children: .combine)
                .accessibilityLabel("No sessions yet. Completed focus sessions and stops after 1 minute appear here.")
            } else {
                LazyVStack(spacing: 6) {
                    ForEach(recent) { session in
                        sessionRow(session, now: now, calendar: calendar)
                    }
                }
            }
        }
    }

    private func sessionRow(
        _ session: PomodoroSession,
        now: Date,
        calendar: Calendar
    ) -> some View {
        let timestamp = formattedTimestamp(session.endedAt, now: now, calendar: calendar)
        let duration = formattedDuration(seconds: session.durationSeconds)
        let isCompleted = session.outcome == .completed
        let pillColor: Color = isCompleted ? Theme.sage : .secondary
        let taskTitle = session.taskTitleSnapshot.flatMap { $0.isEmpty ? nil : $0 }

        var accessibilitySummary = "\(timestamp), \(duration), \(session.outcome.displayName)"
        if let taskTitle {
            accessibilitySummary += ", task \(taskTitle)"
        }

        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(timestamp)
                    .font(.system(.caption, design: .rounded).weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let taskTitle {
                    Text(taskTitle)
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Text(duration)
                    .font(.system(.caption, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(session.outcome.displayName)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(pillColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        isCompleted ? Theme.sage.opacity(0.14) : Color.primary.opacity(0.08),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isCompleted ? Theme.sage.opacity(0.28) : Color.primary.opacity(0.12),
                                lineWidth: 0.5
                            )
                    )
                    .lineLimit(1)
            }
            .fixedSize()
            .layoutPriority(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.primary.opacity(0.05),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private func sectionContainer<Content: View>(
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

    private func formattedTimestamp(_ date: Date, now: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = .current

        if calendar.isDate(date, inSameDayAs: now) {
            formatter.dateStyle = .none
            formatter.timeStyle = .short
            return "Today, \(formatter.string(from: date))"
        }

        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            formatter.dateStyle = .none
            formatter.timeStyle = .short
            return "Yesterday, \(formatter.string(from: date))"
        }

        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        formatter.setLocalizedDateFormatFromTemplate(sameYear ? "MMMdjm" : "MMMdyjm")
        return formatter.string(from: date)
    }

    private func formattedDuration(seconds: Int) -> String {
        let clamped = max(seconds, 0)
        if clamped < 60 {
            return "\(clamped)s"
        }
        let minutes = clamped / 60
        let remainder = clamped % 60
        if remainder == 0 {
            return "\(minutes)m"
        }
        return "\(minutes)m \(remainder)s"
    }

    private func dayWord(_ count: Int) -> String {
        count == 1 ? "day" : "days"
    }

    private func pomodoroWord(_ count: Int) -> String {
        count == 1 ? "pomodoro" : "pomodoros"
    }

    private func minuteWord(_ count: Int) -> String {
        count == 1 ? "minute" : "minutes"
    }
}
