import Foundation

/// Агрегация времени по записям TimeEntry с обрезкой по границам периода.
/// Итог по проекту = сумма всех записей по всем задачам проекта.
/// Используется модулями «Учёт времени за период» и «Статистика» (Диана).
enum TimeReportService {

    // MARK: - Публичный интерфейс

    /// Суммарное время по проекту за период [from, to). Границы могут быть nil (без ограничений).
    static func totalTime(project: Project, from: Date? = nil, to: Date? = nil, now: Date = Date()) -> TimeInterval {
        project.timeEntries.reduce(0) { acc, entry in
            acc + clippedDuration(of: entry, from: from, to: to, now: now)
        }
    }

    /// Суммарное время по задаче за период.
    static func totalTime(task: ProjectTask, from: Date? = nil, to: Date? = nil, now: Date = Date()) -> TimeInterval {
        task.timeEntries.reduce(0) { acc, entry in
            acc + clippedDuration(of: entry, from: from, to: to, now: now)
        }
    }

    /// Разбивка по задачам проекта: (задача, секунды), отсортировано по убыванию времени.
    static func perTaskBreakdown(project: Project, from: Date? = nil, to: Date? = nil, now: Date = Date()) -> [(task: ProjectTask, duration: TimeInterval)] {
        project.tasks
            .map { ($0, totalTime(task: $0, from: from, to: to, now: now)) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
    }

    /// Разбивка по дням: (начало дня, секунды), отсортировано по возрастанию даты.
    static func perDayBreakdown(project: Project, from: Date? = nil, to: Date? = nil, now: Date = Date()) -> [(day: Date, duration: TimeInterval)] {
        var byDay: [Date: TimeInterval] = [:]
        let calendar = Calendar.current
        for entry in project.timeEntries {
            guard let clipped = clippedRange(of: entry, from: from, to: to, now: now) else { continue }
            let day = calendar.startOfDay(for: clipped.start)
            byDay[day, default: 0] += clipped.duration
        }
        return byDay
            .map { (day: $0.key, duration: $0.value) }
            .sorted { $0.day < $1.day }
    }

    // MARK: - Внутренние helpers

    /// Пересечение записи с периодом; активная запись (end == nil) трактуется как «до now».
    static func clippedRange(of entry: TimeEntry, from: Date?, to: Date?, now: Date) -> (start: Date, end: Date, duration: TimeInterval)? {
        let entryStart = max(entry.start, from ?? .distantPast)
        let entryEnd = min(entry.end ?? now, to ?? .distantFuture)
        guard entryEnd > entryStart else { return nil }
        return (entryStart, entryEnd, entryEnd.timeIntervalSince(entryStart))
    }

    static func clippedDuration(of entry: TimeEntry, from: Date?, to: Date?, now: Date) -> TimeInterval {
        clippedRange(of: entry, from: from, to: to, now: now)?.duration ?? 0
    }
}
