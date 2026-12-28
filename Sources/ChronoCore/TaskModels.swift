import Foundation

public struct TaskItem: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public var estimatedPomodoros: Int
    public var completedPomodoros: Int
    public var isCompleted: Bool
    public let createdAt: Date
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        estimatedPomodoros: Int = 1,
        completedPomodoros: Int = 0,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.estimatedPomodoros = TaskManager.clampEstimate(estimatedPomodoros)
        self.completedPomodoros = max(0, completedPomodoros)
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.completedAt = completedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case estimatedPomodoros
        case completedPomodoros
        case isCompleted
        case createdAt
        case completedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(UUID.self, forKey: .id)
        let title = try container.decode(String.self, forKey: .title)
        let estimatedPomodoros = try container.decodeIfPresent(Int.self, forKey: .estimatedPomodoros) ?? TaskManager.minEstimate
        let completedPomodoros = try container.decodeIfPresent(Int.self, forKey: .completedPomodoros) ?? 0
        let isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        let createdAt = try container.decode(Date.self, forKey: .createdAt)
        let completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)

        self.init(
            id: id,
            title: title,
            estimatedPomodoros: estimatedPomodoros,
            completedPomodoros: completedPomodoros,
            isCompleted: isCompleted,
            createdAt: createdAt,
            completedAt: completedAt
        )
    }

    public var isEstimateMet: Bool {
        !isCompleted && completedPomodoros == estimatedPomodoros
    }

    public var isOverrun: Bool {
        completedPomodoros > estimatedPomodoros
    }

    public var progressText: String {
        "\(completedPomodoros)/\(estimatedPomodoros)"
    }
}

public enum TaskManager {
    public static let minEstimate = 1
    public static let maxEstimate = 20

    public static func defaultTasksURL() -> URL {
        JSONPersistence.defaultSupportDirectory().appendingPathComponent("tasks.json")
    }

    @discardableResult
    public static func addTask(
        title: String,
        estimatedPomodoros: Int = 1,
        to tasks: inout [TaskItem],
        now: Date = Date(),
        id: UUID = UUID()
    ) -> TaskItem? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        let task = TaskItem(
            id: id,
            title: trimmed,
            estimatedPomodoros: clampEstimate(estimatedPomodoros),
            completedPomodoros: 0,
            isCompleted: false,
            createdAt: now,
            completedAt: nil
        )
        tasks.append(task)
        return task
    }

    public static func updateTask(
        id: UUID,
        title: String,
        estimatedPomodoros: Int,
        in tasks: inout [TaskItem]
    ) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = tasks.firstIndex(where: { $0.id == id }) else {
            return
        }

        tasks[index].title = trimmed
        tasks[index].estimatedPomodoros = clampEstimate(estimatedPomodoros)
    }

    public static func toggleCompleted(
        id: UUID,
        in tasks: inout [TaskItem],
        activeTaskID: inout UUID?,
        now: Date = Date()
    ) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else {
            return
        }

        tasks[index].isCompleted.toggle()
        if tasks[index].isCompleted {
            tasks[index].completedAt = now
            if activeTaskID == id {
                activeTaskID = nil
            }
        } else {
            tasks[index].completedAt = nil
        }
    }

    public static func deleteTask(
        id: UUID,
        in tasks: inout [TaskItem],
        activeTaskID: inout UUID?
    ) {
        tasks.removeAll { $0.id == id }
        if activeTaskID == id {
            activeTaskID = nil
        }
    }

    public static func clearCompleted(from tasks: inout [TaskItem]) {
        tasks.removeAll { $0.isCompleted }
    }

    public static func recordCompletedFocus(
        forActiveTaskID activeTaskID: UUID?,
        in tasks: inout [TaskItem]
    ) {
        guard let activeTaskID,
              let index = tasks.firstIndex(where: { $0.id == activeTaskID }),
              !tasks[index].isCompleted else {
            return
        }

        tasks[index].completedPomodoros += 1
    }

    public static func activeTaskSnapshot(
        for activeTaskID: UUID?,
        in tasks: [TaskItem]
    ) -> (id: UUID, title: String)? {
        guard let activeTaskID,
              let task = tasks.first(where: { $0.id == activeTaskID && !$0.isCompleted }) else {
            return nil
        }

        return (id: task.id, title: task.title)
    }

    static func clampEstimate(_ value: Int) -> Int {
        min(max(value, minEstimate), maxEstimate)
    }
}
