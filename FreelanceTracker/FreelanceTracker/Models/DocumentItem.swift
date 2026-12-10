import Foundation
import SwiftData

@Model
final class DocumentItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var kind: DocumentKind
    var filePath: String
    var fileSize: Int
    var addedAt: Date
    var tags: [String]

    var project: Project?

    init(
        title: String,
        kind: DocumentKind = .other,
        filePath: String,
        fileSize: Int = 0,
        addedAt: Date = Date(),
        tags: [String] = []
    ) {
        self.id = UUID()
        self.title = title
        self.kind = kind
        self.filePath = filePath
        self.fileSize = fileSize
        self.addedAt = addedAt
        self.tags = tags
    }
}
