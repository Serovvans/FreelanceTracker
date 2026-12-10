import SwiftUI
import SwiftData
import Charts

/// Дашборд статистики: заработок, время, эффективная ставка, графики и разрезы по проектам и оплатам.
/// Данные не хранит — использует TimeReportService (время) и модели Payment (суммы).
struct StatisticsView: View {
    @Query(sort: \Project.createdAt) private var projects: [Project]
    @Query(sort: \Payment.date) private var payments: [Payment]

    @State private var period: ReportPeriod = .month
    @State private var customFrom = Calendar.current.date(byAdding: .day, value: -29, to: Date()) ?? Date()
    @State private var customTo = Date()

    private var range: (from: Date?, to: Date?) {
        period.range(customFrom: customFrom, customTo: customTo)
    }

    // MARK: - Время

    private var totalTime: TimeInterval {
        projects.reduce(0) {
            $0 + TimeReportService.totalTime(project: $1, from: range.from, to: range.to)
        }
    }

    private var perDay: [(day: Date, duration: TimeInterval)] {
        var byDay: [Date: TimeInterval] = [:]
        for project in projects {
            for item in TimeReportService.perDayBreakdown(project: project, from: range.from, to: range.to) {
                byDay[item.day, default: 0] += item.duration
            }
        }
        return byDay.map { (day: $0.key, duration: $0.value) }.sorted { $0.day < $1.day }
    }

    private var perProject: [(project: Project, duration: TimeInterval)] {
        projects
            .map { ($0, TimeReportService.totalTime(project: $0, from: range.from, to: range.to)) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
    }

    // MARK: - Оплаты

    /// Оплаты, попадающие в период по дате.
    private var paymentsInPeriod: [Payment] {
        payments.filter { payment in
            let from = range.from ?? .distantPast
            let to = range.to ?? .distantFuture
            return payment.date >= from && payment.date < to
        }
    }

    /// Суммы по валютам: получено за период.
    private var receivedByCurrency: [(currency: String, amount: Decimal)] {
        sumByCurrency(paymentsInPeriod.filter { $0.status == .paid })
    }

    /// Получено / ожидается / просрочено по валютам (для разреза по статусам).
    private func sumByCurrency(_ list: [Payment]) -> [(currency: String, amount: Decimal)] {
        var byCurrency: [String: Decimal] = [:]
        for payment in list {
            byCurrency[payment.currency, default: 0] += payment.amount
        }
        return byCurrency
            .map { (currency: $0.key, amount: $0.value) }
            .sorted { $0.currency < $1.currency }
    }

    private func statusSums(_ status: PaymentStatus) -> [(currency: String, amount: Decimal)] {
        sumByCurrency(paymentsInPeriod.filter { $0.effectiveStatus == status })
    }

    var body: some View {
        List {
            Section {
                PeriodPickerView(period: $period, customFrom: $customFrom, customTo: $customTo)
            }

            // Сводка: время и заработок
            Section("Сводка") {
                HStack {
                    Label("Время", systemImage: "clock.fill")
                    Spacer()
                    Text(formatDuration(totalTime))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                }

                if receivedByCurrency.isEmpty {
                    HStack {
                        Label("Получено", systemImage: "banknote")
                        Spacer()
                        Text("—")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(receivedByCurrency, id: \.currency) { item in
                        HStack {
                            Label("Получено (\(item.currency))", systemImage: "banknote")
                            Spacer()
                            Text(formatMoney(item.amount, currency: item.currency))
                                .font(.subheadline.monospacedDigit().weight(.semibold))
                        }
                    }
                }

                // Эффективная ставка: заработок / часы, по каждой валюте отдельно.
                if !receivedByCurrency.isEmpty {
                    ForEach(receivedByCurrency, id: \.currency) { item in
                        HStack {
                            Label("Ставка факт. (\(item.currency))", systemImage: "percent")
                            Spacer()
                            if totalTime > 0 {
                                let hours = totalTime / 3600
                                let rate = NSDecimalNumber(decimal: item.amount).doubleValue / hours
                                Text("\(formatMoney(Decimal(rate), currency: item.currency))/ч")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("—")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            // График по дням
            Section("Время по дням") {
                if perDay.isEmpty {
                    Text("За выбранный период записей времени нет.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Chart(perDay, id: \.day) { item in
                        BarMark(
                            x: .value("День", item.day, unit: .day),
                            y: .value("Часы", item.duration / 3600)
                        )
                        .foregroundStyle(Color.blue.gradient)
                    }
                    .chartYAxisLabel("ч")
                    .frame(height: 180)
                    .padding(.vertical, 8)
                }
            }

            // Разрез по проектам
            Section("По проектам") {
                if perProject.isEmpty {
                    Text("За выбранный период записей времени нет.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(perProject, id: \.project.id) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(Color(hex: item.project.colorHex))
                                    .frame(width: 10, height: 10)
                                Text(item.project.name)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                Spacer()
                                Text(formatDuration(item.duration))
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            if totalTime > 0 {
                                ProgressView(value: item.duration, total: totalTime)
                                    .tint(Color(hex: item.project.colorHex))
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            // Разрез по статусам оплат
            Section("Оплаты") {
                StatusRow(title: "Получено", color: .green, sums: statusSums(.paid))
                StatusRow(title: "Ожидается", color: .orange, sums: statusSums(.planned))
                StatusRow(title: "Просрочено", color: .red, sums: statusSums(.overdue))
            }
        }
        .navigationTitle("Статистика")
    }
}

/// Строка статуса оплат с суммами по валютам.
private struct StatusRow: View {
    let title: String
    let color: Color
    let sums: [(currency: String, amount: Decimal)]

    var body: some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(title)
            Spacer()
            if sums.isEmpty {
                Text("—")
                    .foregroundStyle(.secondary)
            } else {
                Text(sums.map { formatMoney($0.amount, currency: $0.currency) }.joined(separator: " · "))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}
