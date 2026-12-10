import Foundation
import SwiftData

@Model
final class TimeEntry {
    @Attribute(.unique) var id: UUID
    var start: Date
    var end: Date?
    var source: TimeEntrySource
    var comment: String?
    var isEdited: Bool

    var project: Project?
    var task: ProjectTask?

    /// Закрытая запись: end - start. Активная (таймер идёт): время от start до текущего момента.
    var duration: TimeInterval {
        (end ?? Date()).timeIntervalSince(start)
    }

    var isActive: Bool { end == nil }

    init(
        start: Date,
        end: Date? = nil,
        source: TimeEntrySource = .manual,
        comment: String? = nil,
        isEdited: Bool = false
    ) {
        self.id = UUID()
        self.start = start
        self.end = end
        self.source = source
        self.comment = comment
        self.isEdited = isEdited
    }
}
