import Foundation
import SwiftData

/// Экспорт и импорт полной резервной копии данных в JSON.
/// Decimal сериализуется строкой — без потери точности.
enum BackupService {

    // MARK: - DTO

    struct BackupDTO: Codable {
        var version: Int = 1
        var exportedAt: Date
        var projects: [ProjectDTO]
    }

    struct ProjectDTO: Codable {
        var name: String
        var clientName: String?
        var colorHex: String
        var status: String
        var ratePerHour: String?
        var currency: String
        var createdAt: Date
        var tasks: [TaskDTO]
        var payments: [PaymentDTO]
        var documents: [DocumentDTO]
    }

    struct TaskDTO: Codable {
        var title: String
        var notes: String?
        var isDone: Bool
        var priority: String
        var dueDate: Date?
        var createdAt: Date
        var timeEntries: [TimeEntryDTO]
    }

    struct TimeEntryDTO: Codable {
        var start: Date
        var end: Date?
        var source: String
        var comment: String?
        var isEdited: Bool
    }

    struct PaymentDTO: Codable {
        var amount: String
        var currency: String
        var date: Date
        var status: String
        var note: String?
    }

    struct DocumentDTO: Codable {
        var title: String
        var kind: String
        var filePath: String
        var fileSize: Int
        var addedAt: Date
        var tags: [String]
    }

    // MARK: - Экспорт

    /// Собрать все данные из контекста и записать JSON во временный файл. Возвращает URL файла.
    static func exportJSON(context: ModelContext) throws -> URL {
        let projects = try context.fetch(FetchDescriptor<Project>()).map(makeDTO)
        let dto = BackupDTO(exportedAt: Date(), projects: projects)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(dto)

        let stamp = DateFormatter.backupStamp.string(from: Date())
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("freelance-backup-\(stamp).json")
        try data.write(to: url)
        return url
    }

    // MARK: - Импорт

    /// Заменить все данные содержимым бэкапа. Возвращает число импортированных проектов.
    @discardableResult
    static func importJSON(from url: URL, context: ModelContext) throws -> Int {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let dto = try decoder.decode(BackupDTO.self, from: data)

        try clearAll(context: context)

        for projectDTO in dto.projects {
            let project = Project(
                name: projectDTO.name,
                clientName: projectDTO.clientName,
                colorHex: projectDTO.colorHex,
                status: ProjectStatus(rawValue: projectDTO.status) ?? .active,
                ratePerHour: projectDTO.ratePerHour.flatMap { Decimal(string: $0) },
                currency: projectDTO.currency,
                createdAt: projectDTO.createdAt
            )
            context.insert(project)

            for taskDTO in projectDTO.tasks {
                let task = ProjectTask(
                    title: taskDTO.title,
                    notes: taskDTO.notes,
                    isDone: taskDTO.isDone,
                    priority: TaskPriority(rawValue: taskDTO.priority) ?? .medium,
                    dueDate: taskDTO.dueDate,
                    createdAt: taskDTO.createdAt
                )
                task.project = project
                context.insert(task)

                for entryDTO in taskDTO.timeEntries {
                    let entry = TimeEntry(
                        start: entryDTO.start,
                        end: entryDTO.end,
                        source: TimeEntrySource(rawValue: entryDTO.source) ?? .manual,
                        comment: entryDTO.comment,
                        isEdited: entryDTO.isEdited
                    )
                    entry.task = task
                    entry.project = project
                    context.insert(entry)
                }
            }

            for paymentDTO in projectDTO.payments {
                let payment = Payment(
                    amount: Decimal(string: paymentDTO.amount) ?? 0,
                    currency: paymentDTO.currency,
                    date: paymentDTO.date,
                    status: PaymentStatus(rawValue: paymentDTO.status) ?? .planned,
                    note: paymentDTO.note
                )
                payment.project = project
                context.insert(payment)
            }

            for documentDTO in projectDTO.documents {
                let document = DocumentItem(
                    title: documentDTO.title,
                    kind: DocumentKind(rawValue: documentDTO.kind) ?? .other,
                    filePath: documentDTO.filePath,
                    fileSize: documentDTO.fileSize,
                    addedAt: documentDTO.addedAt,
                    tags: documentDTO.tags
                )
                document.project = project
                context.insert(document)
            }
        }

        try context.save()
        return dto.projects.count
    }

    /// Полный сброс данных приложения.
    static func clearAll(context: ModelContext) throws {
        try context.fetch(FetchDescriptor<Project>()).forEach(context.delete)
        try context.save()
    }

    // MARK: - Внутренние helpers

    private static func makeDTO(from project: Project) -> ProjectDTO {
        ProjectDTO(
            name: project.name,
            clientName: project.clientName,
            colorHex: project.colorHex,
            status: project.status.rawValue,
            ratePerHour: project.ratePerHour.map { "\($0)" },
            currency: project.currency,
            createdAt: project.createdAt,
            tasks: project.tasks.map { task in
                TaskDTO(
                    title: task.title,
                    notes: task.notes,
                    isDone: task.isDone,
                    priority: task.priority.rawValue,
                    dueDate: task.dueDate,
                    createdAt: task.createdAt,
                    timeEntries: task.timeEntries.map { entry in
                        TimeEntryDTO(
                            start: entry.start,
                            end: entry.end,
                            source: entry.source.rawValue,
                            comment: entry.comment,
                            isEdited: entry.isEdited
                        )
                    }
                )
            },
            payments: project.payments.map { payment in
                PaymentDTO(
                    amount: "\(payment.amount)",
                    currency: payment.currency,
                    date: payment.date,
                    status: payment.status.rawValue,
                    note: payment.note
                )
            },
            documents: project.documents.map { document in
                DocumentDTO(
                    title: document.title,
                    kind: document.kind.rawValue,
                    filePath: document.filePath,
                    fileSize: document.fileSize,
                    addedAt: document.addedAt,
                    tags: document.tags
                )
            }
        )
    }
}

extension DateFormatter {
    static let backupStamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmm"
        return formatter
    }()
}
