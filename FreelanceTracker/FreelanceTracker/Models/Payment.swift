import Foundation
import SwiftData

@Model
final class Payment {
    @Attribute(.unique) var id: UUID
    var amount: Decimal
    var currency: String
    var date: Date
    var status: PaymentStatus
    var receiptImagePath: String?
    var note: String?

    var project: Project?

    /// Статус с автоматическим определением просрочки:
    /// запланированная оплата с прошедшей датой считается просроченной.
    var effectiveStatus: PaymentStatus {
        if status == .planned && date < Date() {
            return .overdue
        }
        return status
    }

    init(
        amount: Decimal,
        currency: String = "RUB",
        date: Date = Date(),
        status: PaymentStatus = .planned,
        receiptImagePath: String? = nil,
        note: String? = nil
    ) {
        self.id = UUID()
        self.amount = amount
        self.currency = currency
        self.date = date
        self.status = status
        self.receiptImagePath = receiptImagePath
        self.note = note
    }
}
