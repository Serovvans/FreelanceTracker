import Foundation
import SwiftData

@Model
final class Project {
    @Attribute(.unique) var id: UUID
    var name: String
    var clientName: String?
    var colorHex: String
    var status: ProjectStatus
    var ratePerHour: Decimal?
    var currency: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \ProjectTask.project)
    var tasks: [ProjectTask]

    @Relationship(deleteRule: .cascade, inverse: \TimeEntry.project)
    var timeEntries: [TimeEntry]

    @Relationship(deleteRule: .cascade, inverse: \Payment.project)
    var payments: [Payment]

    @Relationship(deleteRule: .cascade, inverse: \DocumentItem.project)
    var documents: [DocumentItem]

    init(
        name: String,
        clientName: String? = nil,
        colorHex: String = "#2D9CDB",
        status: ProjectStatus = .active,
        ratePerHour: Decimal? = nil,
        currency: String = "RUB",
        createdAt: Date = Date()
    ) {
        self.id = UUID()
        self.name = name
        self.clientName = clientName
        self.colorHex = colorHex
        self.status = status
        self.ratePerHour = ratePerHour
        self.currency = currency
        self.createdAt = createdAt
        self.tasks = []
        self.timeEntries = []
        self.payments = []
        self.documents = []
    }
}
