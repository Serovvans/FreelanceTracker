import SwiftUI
import SwiftData
import PhotosUI
import UIKit

/// Список оплат проекта: суммы, статусы, миниатюры чеков.
struct PaymentsView: View {
    @Environment(\.modelContext) private var context

    let project: Project

    @State private var showingAdd = false

    private var payments: [Payment] {
        project.payments.sorted { $0.date > $1.date }
    }

    /// Суммы по статусам в валюте проекта.
    private func sum(for status: PaymentStatus) -> Decimal {
        payments.filter { $0.effectiveStatus == status }.reduce(Decimal(0)) { $0 + $1.amount }
    }

    var body: some View {
        List {
            Section {
                SummaryRow(title: "Получено", amount: sum(for: .paid), currency: project.currency, color: .green)
                SummaryRow(title: "Ожидается", amount: sum(for: .planned), currency: project.currency, color: .orange)
                SummaryRow(title: "Просрочено", amount: sum(for: .overdue), currency: project.currency, color: .red)
            } header: {
                Text("Итоги")
            }

            Section {
                if payments.isEmpty {
                    Text("Оплат пока нет — добавьте первую, чтобы следить за расчётами с заказчиком.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(payments) { payment in
                        NavigationLink {
                            PaymentFormView(project: project, paymentToEdit: payment)
                        } label: {
                            PaymentRow(payment: payment)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                delete(payment)
                            } label: {
                                Label("Удалить", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            if payment.status == .planned {
                                Button {
                                    payment.status = .paid
                                    try? context.save()
                                } label: {
                                    Label("Получена", systemImage: "checkmark.circle")
                                }
                                .tint(.green)
                            }
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Оплаты")
                    Spacer()
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel("Новая оплата")
                }
            }
        }
        .navigationTitle("Оплаты и чеки")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingAdd) {
            NavigationStack {
                PaymentFormView(project: project)
            }
        }
    }

    private func delete(_ payment: Payment) {
        if let path = payment.receiptImagePath {
            AttachmentsStore.delete(relativePath: path)
        }
        context.delete(payment)
        try? context.save()
    }
}

/// Строка итога по статусу оплат.
private struct SummaryRow: View {
    let title: String
    let amount: Decimal
    let currency: String
    let color: Color

    var body: some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(title)
            Spacer()
            Text(formatMoney(amount, currency: currency))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

/// Строка оплаты: сумма, дата, статус, миниатюра чека.
private struct PaymentRow: View {
    let payment: Payment

    var body: some View {
        HStack(spacing: 12) {
            if let path = payment.receiptImagePath,
               let url = AttachmentsStore.absoluteURL(for: path),
               let data = try? Data(contentsOf: url),
               let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityLabel("Фото чека")
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(formatMoney(payment.amount, currency: payment.currency))
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 6) {
                    Text(payment.date.formatted(date: .numeric, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    PaymentStatusBadge(status: payment.effectiveStatus)
                }
                if let note = payment.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.vertical, 2)
    }
}

/// Бейдж статуса оплаты.
struct PaymentStatusBadge: View {
    let status: PaymentStatus

    var body: some View {
        Text(status.title)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(badgeColor.opacity(0.15), in: Capsule())
            .foregroundStyle(badgeColor)
    }

    private var badgeColor: Color {
        switch status {
        case .planned: return .orange
        case .paid: return .green
        case .overdue: return .red
        }
    }
}

/// Форма добавления / редактирования оплаты с фото чека.
struct PaymentFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let project: Project
    var paymentToEdit: Payment? = nil

    @State private var amountText: String = ""
    @State private var currency: String = "RUB"
    @State private var date = Date()
    @State private var status: PaymentStatus = .planned
    @State private var note: String = ""
    @State private var photoItem: PhotosPickerItem? = nil
    @State private var receiptData: Data? = nil
    @State private var showingReceipt = false

    private var isEditing: Bool { paymentToEdit != nil }

    private var parsedAmount: Decimal? {
        let normalized = amountText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard !normalized.isEmpty, let value = Decimal(string: normalized), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool { parsedAmount != nil }

    /// Текущий чек: новое фото или сохранённый файл.
    private var receiptImage: UIImage? {
        if let data = receiptData, let image = UIImage(data: data) {
            return image
        }
        guard let path = paymentToEdit?.receiptImagePath,
              let url = AttachmentsStore.absoluteURL(for: path),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    var body: some View {
        Form {
            Section("Сумма") {
                TextField("Сумма", text: $amountText)
                    .keyboardType(.decimalPad)
                    .accessibilityIdentifier("paymentAmountField")
                Picker("Валюта", selection: $currency) {
                    ForEach(AppSettings.supportedCurrencies, id: \.self) { code in
                        Text("\(code) \(currencySymbol(for: code))").tag(code)
                    }
                }
                DatePicker("Дата", selection: $date, displayedComponents: [.date])
                Picker("Статус", selection: $status) {
                    ForEach(PaymentStatus.allCases) { status in
                        Text(status.title).tag(status)
                    }
                }
                TextField("Назначение платежа", text: $note)
            }

            Section("Чек") {
                if let image = receiptImage {
                    Button {
                        showingReceipt = true
                    } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Открыть чек")

                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Заменить фото", systemImage: "photo")
                    }

                    Button(role: .destructive) {
                        receiptData = nil
                        photoItem = nil
                        if let payment = paymentToEdit, let path = payment.receiptImagePath {
                            AttachmentsStore.delete(relativePath: path)
                            payment.receiptImagePath = nil
                        }
                    } label: {
                        Label("Удалить фото", systemImage: "trash")
                    }
                } else {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Добавить фото чека", systemImage: "camera")
                    }
                }
            }
        }
        .navigationTitle(isEditing ? "Оплата" : "Новая оплата")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Сохранить") { save() }
                    .disabled(!canSave)
                    .accessibilityIdentifier("savePaymentButton")
            }
        }
        .onAppear {
            if let payment = paymentToEdit {
                amountText = "\(payment.amount)"
                currency = payment.currency
                date = payment.date
                status = payment.status
                note = payment.note ?? ""
            } else {
                currency = project.currency
            }
        }
        .onChange(of: photoItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self) {
                    receiptData = data
                }
            }
        }
        .sheet(isPresented: $showingReceipt) {
            if let image = receiptImage {
                ReceiptViewer(image: image)
            }
        }
    }

    private func save() {
        guard let amount = parsedAmount else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespaces)

        let payment: Payment
        if let existing = paymentToEdit {
            payment = existing
            payment.amount = amount
            payment.currency = currency
            payment.date = date
            payment.status = status
            payment.note = trimmedNote.isEmpty ? nil : trimmedNote
        } else {
            let newPayment = Payment(
                amount: amount,
                currency: currency,
                date: date,
                status: status,
                note: trimmedNote.isEmpty ? nil : trimmedNote
            )
            newPayment.project = project
            context.insert(newPayment)
            payment = newPayment
        }

        if let data = receiptData {
            if let oldPath = payment.receiptImagePath {
                AttachmentsStore.delete(relativePath: oldPath)
            }
            payment.receiptImagePath = try? AttachmentsStore.saveReceipt(imageData: data)
        }
        try? context.save()
        dismiss()
    }
}

/// Полноэкранный просмотр чека.
struct ReceiptViewer: View {
    @Environment(\.dismiss) private var dismiss

    let image: UIImage

    var body: some View {
        NavigationStack {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .padding()
            .navigationTitle("Чек")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
