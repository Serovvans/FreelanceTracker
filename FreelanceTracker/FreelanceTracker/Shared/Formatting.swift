import Foundation
import SwiftUI

// MARK: - Время

/// "2 ч 15 мин" / "45 мин" / "30 сек"
func formatDuration(_ seconds: TimeInterval) -> String {
    let total = Int(seconds)
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    if hours > 0 {
        return minutes > 0 ? "\(hours) ч \(minutes) мин" : "\(hours) ч"
    }
    if minutes > 0 {
        return "\(minutes) мин"
    }
    return "\(total) сек"
}

/// "HH:MM:SS" для тикающего таймера
func formatTimer(_ seconds: TimeInterval) -> String {
    let total = Int(seconds)
    return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
}

/// "12.03.2026 14:30"
func formatDateTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "dd.MM.yyyy HH:mm"
    return formatter.string(from: date)
}

/// "HH:mm"
func formatTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm"
    return formatter.string(from: date)
}

// MARK: - Деньги

func currencySymbol(for code: String) -> String {
    switch code {
    case "RUB": return "₽"
    case "USD": return "$"
    case "EUR": return "€"
    case "KZT": return "₸"
    case "BYN": return "Br"
    case "GBP": return "£"
    default: return code
    }
}

func formatMoney(_ amount: Decimal, currency: String) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 2
    formatter.minimumFractionDigits = 0
    formatter.groupingSeparator = " "
    let value = formatter.string(from: amount as NSDecimalNumber) ?? "0"
    return "\(value) \(currencySymbol(for: currency))"
}

// MARK: - Цвета

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: Double
        switch hex.count {
        case 6:
            r = Double((int >> 16) & 0xFF) / 255
            g = Double((int >> 8) & 0xFF) / 255
            b = Double(int & 0xFF) / 255
        default:
            r = 0.5; g = 0.5; b = 0.5
        }
        self.init(red: r, green: g, blue: b)
    }
}

/// Палитра цветов для проектов.
enum ProjectPalette {
    static let all: [String] = [
        "#2D9CDB", "#27AE60", "#F2994A", "#EB5757",
        "#9B51E0", "#F2C94C", "#56CCF2", "#6FCF97",
        "#BB6BD9", "#4F4F4F"
    ]
}
