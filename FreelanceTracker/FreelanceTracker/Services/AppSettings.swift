import Foundation
import UserNotifications

/// Настройки приложения (вкладка «Настройки»). Хранятся в UserDefaults.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    static let supportedCurrencies = ["RUB", "USD", "EUR", "KZT", "BYN", "GBP"]

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let defaultCurrency = "defaultCurrency"
        static let timerReminderEnabled = "timerReminderEnabled"
        static let timerReminderHours = "timerReminderHours"
    }

    /// Валюта по умолчанию для новых проектов.
    var defaultCurrency: String {
        didSet { defaults.set(defaultCurrency, forKey: Keys.defaultCurrency) }
    }

    /// Напоминать, если таймер работает дольше порога.
    var timerReminderEnabled: Bool {
        didSet {
            defaults.set(timerReminderEnabled, forKey: Keys.timerReminderEnabled)
            if timerReminderEnabled {
                AppSettings.requestNotificationAuthorization()
            }
        }
    }

    /// Порог напоминания о таймере, в часах.
    var timerReminderHours: Double {
        didSet { defaults.set(timerReminderHours, forKey: Keys.timerReminderHours) }
    }

    private init() {
        let defaults = self.defaults
        self.defaultCurrency = defaults.string(forKey: Keys.defaultCurrency) ?? "RUB"
        self.timerReminderEnabled = defaults.bool(forKey: Keys.timerReminderEnabled)
        let hours = defaults.double(forKey: Keys.timerReminderHours)
        self.timerReminderHours = hours > 0 ? hours : 4
    }

    static func requestNotificationAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}
