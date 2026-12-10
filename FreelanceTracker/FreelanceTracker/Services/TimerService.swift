import Foundation
import SwiftData
import UserNotifications

/// Управляет таймером задач. Таймер всегда привязан к конкретной задаче.
/// Пауза закрывает текущую TimeEntry, продолжение создаёт новую — история не мутирует.
@Observable
final class TimerService {
    @ObservationIgnored private let context: ModelContext

    /// Активная запись (таймер тикает).
    private(set) var activeEntry: TimeEntry?
    /// Задача на паузе (если таймер приостановлен).
    private(set) var pausedTask: ProjectTask?
    /// Сумма закрытых записей текущей сессии (до паузы).
    private(set) var sessionTotal: TimeInterval = 0

    private let reminderNotificationID = "timerReminder"

    init(context: ModelContext) {
        self.context = context
        restoreActiveEntry()
    }

    // MARK: - Состояние

    var isRunning: Bool { activeEntry != nil }
    var isPaused: Bool { activeEntry == nil && pausedTask != nil }

    /// Задача текущей сессии — активной или на паузе.
    var currentTask: ProjectTask? {
        activeEntry?.task ?? pausedTask
    }

    /// Отображаемое время сессии: сумма закрытых частей + тик активной записи.
    func displayedElapsed(now: Date = Date()) -> TimeInterval {
        guard let entry = activeEntry else { return sessionTotal }
        return sessionTotal + now.timeIntervalSince(entry.start)
    }

    // MARK: - Управление таймером

    /// Запустить таймер на задаче. Активный таймер другой задачи останавливается.
    func start(on task: ProjectTask) {
        stop()
        let entry = TimeEntry(start: Date(), end: nil, source: .timer, comment: nil, isEdited: false)
        entry.task = task
        entry.project = task.project
        context.insert(entry)
        save()
        activeEntry = entry
        pausedTask = nil
        sessionTotal = 0
        scheduleReminderIfNeeded()
    }

    func pause() {
        guard let entry = activeEntry else { return }
        entry.end = Date()
        save()
        sessionTotal += entry.duration
        pausedTask = entry.task
        activeEntry = nil
        cancelReminder()
    }

    func resume() {
        guard let task = pausedTask else { return }
        let entry = TimeEntry(start: Date(), end: nil, source: .timer, comment: nil, isEdited: false)
        entry.task = task
        entry.project = task.project
        context.insert(entry)
        save()
        activeEntry = entry
        pausedTask = nil
        scheduleReminderIfNeeded()
    }

    func stop() {
        if let entry = activeEntry, entry.end == nil {
            entry.end = Date()
            save()
        }
        activeEntry = nil
        pausedTask = nil
        sessionTotal = 0
        cancelReminder()
    }

    /// Отметка задачи выполненной, когда на ней идёт таймер: останавливаем таймер.
    func handleTaskCompleted(_ task: ProjectTask) {
        if currentTask?.id == task.id {
            stop()
        }
    }

    // MARK: - Восстановление после перезапуска приложения

    private func restoreActiveEntry() {
        let descriptor = FetchDescriptor<TimeEntry>(predicate: #Predicate { $0.end == nil })
        if let open = try? context.fetch(descriptor).first {
            activeEntry = open
        }
    }

    private func save() {
        try? context.save()
    }

    // MARK: - Напоминание о слишком долгом таймере

    private func scheduleReminderIfNeeded() {
        let settings = AppSettings.shared
        guard settings.timerReminderEnabled, settings.timerReminderHours > 0 else { return }
        cancelReminder()
        let content = UNMutableNotificationContent()
        content.title = "Таймер работает уже \(formatHours(settings.timerReminderHours))"
        content.body = "Не забыли остановить таймер на задаче?"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: settings.timerReminderHours * 3600,
            repeats: false
        )
        let request = UNNotificationRequest(identifier: reminderNotificationID, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func cancelReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [reminderNotificationID])
    }

    private func formatHours(_ hours: Double) -> String {
        hours.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(hours)) ч" : String(format: "%.1f ч", hours)
    }
}
