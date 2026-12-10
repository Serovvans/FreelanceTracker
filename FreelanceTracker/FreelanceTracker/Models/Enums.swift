import Foundation

enum ProjectStatus: String, Codable, CaseIterable, Identifiable {
    case active, paused, completed, archived

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: return "Активный"
        case .paused: return "Приостановлен"
        case .completed: return "Завершён"
        case .archived: return "В архиве"
        }
    }
}

enum TaskPriority: String, Codable, CaseIterable, Identifiable {
    case low, medium, high

    var id: String { rawValue }

    var title: String {
        switch self {
        case .low: return "Низкий"
        case .medium: return "Средний"
        case .high: return "Высокий"
        }
    }

    var sortOrder: Int {
        switch self {
        case .high: return 0
        case .medium: return 1
        case .low: return 2
        }
    }
}

enum TimeEntrySource: String, Codable, CaseIterable {
    case timer, manual

    var title: String {
        switch self {
        case .timer: return "Таймер"
        case .manual: return "Вручную"
        }
    }
}

enum PaymentStatus: String, Codable, CaseIterable, Identifiable {
    case planned, paid, overdue

    var id: String { rawValue }

    var title: String {
        switch self {
        case .planned: return "Ожидается"
        case .paid: return "Получена"
        case .overdue: return "Просрочена"
        }
    }
}

enum DocumentKind: String, Codable, CaseIterable, Identifiable {
    case contract, act, specification, reference, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .contract: return "Договор"
        case .act: return "Акт"
        case .specification: return "Спецификация"
        case .reference: return "Справка"
        case .other: return "Другое"
        }
    }
}
