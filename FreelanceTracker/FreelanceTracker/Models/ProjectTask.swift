import Foundation
import SwiftData

@Model
final class ProjectTask {
    @Attribute(.unique) var id: UUID
    var title: String
    var notes: String?
    var isDone: Bool
    var priority: TaskPriority
    var dueDate: Date?
    var createdAt: Date

    var project: Project?

    @Relationship(deleteRule: .cascade, inverse: \TimeEntry.task)
    var timeEntries: [TimeEntry]

    init(
        title: String,
        notes: String? = nil,
        isDone: Bool = false,
        priority: TaskPriority = .medium,
        dueDate: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id = UUID()
        self.title = title
        self.notes = notes
        self.isDone = isDone
        self.priority = priority
        self.dueDate = dueDate
        self.createdAt = createdAt
        self.timeEntries = []
    }
}
