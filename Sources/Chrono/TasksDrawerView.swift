import ChronoCore
import SwiftUI

struct TasksDrawerView: View {
    let tasks: [TaskItem]
    let activeTaskID: UUID?
    let accentColor: Color
    @Binding var isExpanded: Bool
    let onAddTask: (_ title: String, _ estimatedPomodoros: Int) -> Void
    let onSelectTask: (UUID?) -> Void
    let onToggleComplete: (UUID) -> Void
    let onEditTask: (_ id: UUID, _ title: String, _ estimatedPomodoros: Int) -> Void
    let onDeleteTask: (UUID) -> Void
    let onClearCompleted: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var newTaskTitle = ""
    @State private var newTaskEstimate = TaskManager.minEstimate
    @State private var isDoneExpanded = false
    @State private var editingTaskID: UUID?
    @State private var editTitle = ""
    @State private var editEstimate = TaskManager.minEstimate

    init(
        tasks: [TaskItem],
        activeTaskID: UUID?,
        accentColor: Color,
        isExpanded: Binding<Bool>,
        onAddTask: @escaping (_ title: String, _ estimatedPomodoros: Int) -> Void,
        onSelectTask: @escaping (UUID?) -> Void,
        onToggleComplete: @escaping (UUID) -> Void,
        onEditTask: @escaping (_ id: UUID, _ title: String, _ estimatedPomodoros: Int) -> Void,
        onDeleteTask: @escaping (UUID) -> Void,
        onClearCompleted: @escaping () -> Void
    ) {
        self.tasks = tasks
        self.activeTaskID = activeTaskID
        self.accentColor = accentColor
        self._isExpanded = isExpanded
        self.onAddTask = onAddTask
        self.onSelectTask = onSelectTask
        self.onToggleComplete = onToggleComplete
        self.onEditTask = onEditTask
        self.onDeleteTask = onDeleteTask
        self.onClearCompleted = onClearCompleted
    }

    private var activeTasks: [TaskItem] {
        tasks.filter { !$0.isCompleted }
    }

    private var completedTasks: [TaskItem] {
        tasks.filter { $0.isCompleted }
    }

    private var trimmedNewTaskTitle: String {
        newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedEditTitle: String {
        editTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            headerButton

            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    addTaskRow

                    if activeTasks.isEmpty {
                        emptyState
                    } else {
                        VStack(spacing: 6) {
                            ForEach(activeTasks) { task in
                                if editingTaskID == task.id {
                                    editTaskRow(task)
                                } else {
                                    activeTaskRow(task)
                                }
                            }
                        }
                    }

                    if !completedTasks.isEmpty {
                        Divider()
                            .padding(.top, 2)
                        doneSection
                    }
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
    }

    private var headerButton: some View {
        let openCount = activeTasks.count
        let hasActiveSelection = activeTaskID.flatMap { selectedID in
            activeTasks.contains(where: { $0.id == selectedID }) ? selectedID : nil
        } != nil

        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                Text("Tasks")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)

                Text("\(openCount)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(hasActiveSelection ? accentColor : .secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(
                        hasActiveSelection ? accentColor.opacity(0.14) : Color.primary.opacity(0.08),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                hasActiveSelection ? accentColor.opacity(0.28) : Color.primary.opacity(0.10),
                                lineWidth: 0.5
                            )
                    )

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Tasks")
        .accessibilityValue("\(openCount) open \(taskWord(openCount)), \(isExpanded ? "expanded" : "collapsed")")
        .accessibilityHint(isExpanded ? "Collapses the tasks drawer" : "Expands the tasks drawer")
    }

    private var addTaskRow: some View {
        HStack(spacing: 6) {
            TextField("Add optional task...", text: $newTaskTitle)
                .textFieldStyle(.roundedBorder)
                .font(.system(.caption, design: .rounded))
                .onSubmit {
                    submitNewTask()
                }
                .accessibilityLabel("New task title")

            Text("\(newTaskEstimate)p")
                .font(.system(.caption2, design: .rounded).weight(.medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 24, alignment: .trailing)
                .accessibilityHidden(true)

            Stepper(value: $newTaskEstimate, in: TaskManager.minEstimate...TaskManager.maxEstimate) {
                EmptyView()
            }
            .labelsHidden()
            .controlSize(.small)
            .accessibilityLabel("Estimated Pomodoros")
            .accessibilityValue("\(newTaskEstimate) \(pomodoroWord(newTaskEstimate))")

            Button {
                submitNewTask()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.borderedProminent)
            .tint(accentColor)
            .controlSize(.small)
            .disabled(trimmedNewTaskTitle.isEmpty)
            .help("Add task")
            .accessibilityLabel("Add task")
            .accessibilityHint("Adds a task estimated at \(newTaskEstimate) \(pomodoroWord(newTaskEstimate))")
        }
    }

    private var emptyState: some View {
        Text("Optional — add a task to estimate Pomodoros")
            .font(.system(.caption2, design: .rounded))
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .accessibilityLabel("No open tasks. Optional — add a task to estimate Pomodoros.")
    }

    private func activeTaskRow(_ task: TaskItem) -> some View {
        let isSelected = activeTaskID == task.id

        return HStack(spacing: 6) {
            Button {
                onToggleComplete(task.id)
            } label: {
                Image(systemName: "circle")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(task.isEstimateMet ? Theme.sage : .secondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Mark task complete")
            .accessibilityLabel("Complete \(task.title)")
            .accessibilityHint("Marks this task done and keeps its recorded Pomodoro count")

            Button {
                onSelectTask(isSelected ? nil : task.id)
            } label: {
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .font(.system(.caption, design: .rounded).weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        if task.isEstimateMet {
                            Text("Estimate met · Check off when done")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.sage)
                                .lineLimit(1)
                        } else if task.isOverrun {
                            Text("Over estimate")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.coral)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    progressPill(for: task)
                        .fixedSize()
                        .layoutPriority(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(selectionAccessibilityLabel(for: task, isSelected: isSelected))
            .accessibilityHint(isSelected ? "Deselects this active task" : "Selects this task for the active focus session")

            Button {
                beginEditing(task)
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Edit task")
            .accessibilityLabel("Edit \(task.title)")

            Button {
                onDeleteTask(task.id)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Delete task")
            .accessibilityLabel("Delete \(task.title)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            isSelected ? accentColor.opacity(0.12) : Color.primary.opacity(0.03),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(
                    isSelected ? accentColor.opacity(0.45) : Color.primary.opacity(0.06),
                    lineWidth: isSelected ? 1 : 0.5
                )
        )
    }

    private func editTaskRow(_ task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Task title", text: $editTitle)
                .textFieldStyle(.roundedBorder)
                .font(.system(.caption, design: .rounded))
                .onSubmit {
                    saveEdit(for: task)
                }
                .accessibilityLabel("Edit task title")

            HStack(spacing: 6) {
                Text("\(editEstimate)p")
                    .font(.system(.caption2, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 24, alignment: .trailing)
                    .accessibilityHidden(true)

                Stepper(value: $editEstimate, in: TaskManager.minEstimate...TaskManager.maxEstimate) {
                    EmptyView()
                }
                .labelsHidden()
                .controlSize(.small)
                .accessibilityLabel("Edit estimated Pomodoros")
                .accessibilityValue("\(editEstimate) \(pomodoroWord(editEstimate))")

                Spacer(minLength: 4)

                Button("Cancel") {
                    cancelEditing()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("Cancel editing")

                Button("Save") {
                    saveEdit(for: task)
                }
                .buttonStyle(.borderedProminent)
                .tint(accentColor)
                .controlSize(.small)
                .disabled(trimmedEditTitle.isEmpty)
                .accessibilityLabel("Save task changes")
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.primary.opacity(0.04),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(accentColor.opacity(0.35), lineWidth: 0.75)
        )
    }

    private var doneSection: some View {
        let count = completedTasks.count

        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
                    isDoneExpanded.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isDoneExpanded ? 90 : 0))

                    Text("Done (\(count))")
                        .font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Completed tasks")
            .accessibilityValue("\(count) done, \(isDoneExpanded ? "expanded" : "collapsed")")
            .accessibilityHint(isDoneExpanded ? "Collapses completed tasks" : "Expands completed tasks")

            if isDoneExpanded {
                VStack(spacing: 4) {
                    ForEach(completedTasks) { task in
                        completedTaskRow(task)
                    }
                }

                HStack {
                    Spacer()

                    Button("Clear Completed") {
                        onClearCompleted()
                    }
                    .buttonStyle(.plain)
                    .font(.system(.caption2, design: .rounded).weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Clear completed tasks")
                    .accessibilityHint("Removes all completed tasks from the list")
                }
                .padding(.top, 2)
            }
        }
    }

    private func completedTaskRow(_ task: TaskItem) -> some View {
        HStack(spacing: 6) {
            Button {
                onToggleComplete(task.id)
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Theme.sage)
                    .frame(width: 20, height: 20)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Restore task")
            .accessibilityLabel("Restore \(task.title)")
            .accessibilityHint("Marks this task incomplete again")

            Text(task.title)
                .font(.system(.caption, design: .rounded))
                .strikethrough()
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Spacer(minLength: 4)

            progressPill(for: task)
                .fixedSize()
                .layoutPriority(1)

            Button {
                onDeleteTask(task.id)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Delete task")
            .accessibilityLabel("Delete \(task.title)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func progressPill(for task: TaskItem) -> some View {
        let foreground: Color
        let background: Color
        let border: Color

        if task.isOverrun {
            foreground = Theme.coral
            background = Theme.coral.opacity(0.14)
            border = Theme.coral.opacity(0.32)
        } else if task.isEstimateMet {
            foreground = Theme.sage
            background = Theme.sage.opacity(0.14)
            border = Theme.sage.opacity(0.30)
        } else {
            foreground = .secondary
            background = Color.primary.opacity(0.08)
            border = Color.primary.opacity(0.12)
        }

        return Text(task.progressText)
            .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(foreground)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(background, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(border, lineWidth: 0.5)
            )
            .accessibilityLabel("\(task.completedPomodoros) of \(task.estimatedPomodoros) \(pomodoroWord(task.estimatedPomodoros))")
    }

    private func submitNewTask() {
        let trimmed = trimmedNewTaskTitle
        guard !trimmed.isEmpty else { return }

        onAddTask(trimmed, newTaskEstimate)
        newTaskTitle = ""
        newTaskEstimate = TaskManager.minEstimate
    }

    private func beginEditing(_ task: TaskItem) {
        editingTaskID = task.id
        editTitle = task.title
        editEstimate = task.estimatedPomodoros
    }

    private func cancelEditing() {
        editingTaskID = nil
        editTitle = ""
        editEstimate = TaskManager.minEstimate
    }

    private func saveEdit(for task: TaskItem) {
        let trimmed = trimmedEditTitle
        guard !trimmed.isEmpty else { return }

        onEditTask(task.id, trimmed, editEstimate)
        cancelEditing()
    }

    private func selectionAccessibilityLabel(for task: TaskItem, isSelected: Bool) -> String {
        var parts: [String] = [task.title]
        if isSelected {
            parts.append("active")
        }
        parts.append("\(task.completedPomodoros) of \(task.estimatedPomodoros) \(pomodoroWord(task.estimatedPomodoros))")
        if task.isEstimateMet {
            parts.append("estimate met, check off when done")
        } else if task.isOverrun {
            parts.append("over estimate")
        }
        return parts.joined(separator: ", ")
    }

    private func taskWord(_ count: Int) -> String {
        count == 1 ? "task" : "tasks"
    }

    private func pomodoroWord(_ count: Int) -> String {
        count == 1 ? "pomodoro" : "pomodoros"
    }
}
