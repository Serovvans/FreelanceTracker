import SwiftUI
import SwiftData

/// Период отчёта: предустановки и произвольный диапазон.
enum ReportPeriod: String, CaseIterable, Identifiable {
    case today, week, month, all, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Сегодня"
        case .week: return "Неделя"
        case .month: return "Месяц"
        case .all: return "Всё время"
        case .custom: return "Период"
        }
    }

    /// Диапазон [from, to) с учётом текущего момента; nil = без ограничения.
    func range(customFrom: Date, customTo: Date, now: Date = Date()) -> (from: Date?, to: Date?) {
        let calendar = Calendar.current
        switch self {
        case .today:
            let start = calendar.startOfDay(for: now)
            return (start, calendar.date(byAdding: .day, value: 1, to: start))
        case .week:
            let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))
            return (start, nil)
        case .month:
            let start = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now))
            return (start, nil)
        case .all:
            return (nil, nil)
        case .custom:
            let start = calendar.startOfDay(for: customFrom)
            let endDay = calendar.startOfDay(for: customTo)
            let end = calendar.date(byAdding: .day, value: 1, to: endDay)
            return (start, end)
        }
    }
}

/// Выбор периода: сегментированный контрол и даты для произвольного диапазона.
struct PeriodPickerView: View {
    @Binding var period: ReportPeriod
    @Binding var customFrom: Date
    @Binding var customTo: Date

    var body: some View {
        Picker("Период", selection: $period) {
            ForEach(ReportPeriod.allCases) { period in
                Text(period.title).tag(period)
            }
        }
        .pickerStyle(.menu)

        if period == .custom {
            DatePicker("С", selection: $customFrom, displayedComponents: [.date])
            DatePicker("По", selection: $customTo, in: customFrom..., displayedComponents: [.date])
        }
    }
}

/// Экран отчёта по проекту: суммарное время за период, разбивка по задачам и по дням.
struct ProjectTimeReportView: View {
    let project: Project

    @State private var period: ReportPeriod = .week
    @State private var customFrom = Calendar.current.date(byAdding: .day, value: -6, to: Date()) ?? Date()
    @State private var customTo = Date()

    private var range: (from: Date?, to: Date?) {
        period.range(customFrom: customFrom, customTo: customTo)
    }

    private var total: TimeInterval {
        TimeReportService.totalTime(project: project, from: range.from, to: range.to)
    }

    private var perTask: [(task: ProjectTask, duration: TimeInterval)] {
        TimeReportService.perTaskBreakdown(project: project, from: range.from, to: range.to)
    }

    private var perDay: [(day: Date, duration: TimeInterval)] {
        TimeReportService.perDayBreakdown(project: project, from: range.from, to: range.to)
    }

    var body: some View {
        List {
            Section {
                PeriodPickerView(period: $period, customFrom: $customFrom, customTo: $customTo)
            }

            Section("Итого") {
                Text(formatDuration(total))
                    .font(.title2.monospacedDigit().weight(.semibold))
                    .accessibilityLabel("Суммарное время за период")
            }

            Section("По задачам") {
                if perTask.isEmpty {
                    Text("За выбранный период записей нет.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(perTask, id: \.task.id) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(item.task.title)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                Spacer()
                                Text(formatDuration(item.duration))
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            if total > 0 {
                                ProgressView(value: item.duration, total: total)
                                    .tint(Color(hex: project.colorHex))
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Section("По дням") {
                if perDay.isEmpty {
                    Text("За выбранный период записей нет.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(perDay, id: \.day) { item in
                        HStack {
                            Text(item.day.formatted(date: .abbreviated, time: .omitted))
                            Spacer()
                            Text(formatDuration(item.duration))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Отчёт по времени")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Сводный отчёт по всем проектам: таблица «проект — часы за период».
struct AllProjectsTimeReportView: View {
    @Query(sort: \Project.createdAt) private var projects: [Project]

    @State private var period: ReportPeriod = .week
    @State private var customFrom = Calendar.current.date(byAdding: .day, value: -6, to: Date()) ?? Date()
    @State private var customTo = Date()

    private var range: (from: Date?, to: Date?) {
        period.range(customFrom: customFrom, customTo: customTo)
    }

    private var rows: [(project: Project, duration: TimeInterval)] {
        projects
            .map { ($0, TimeReportService.totalTime(project: $0, from: range.from, to: range.to)) }
            .sorted { $0.1 > $1.1 }
    }

    private var grandTotal: TimeInterval {
        rows.reduce(0) { $0 + $1.duration }
    }

    var body: some View {
        List {
            Section {
                PeriodPickerView(period: $period, customFrom: $customFrom, customTo: $customTo)
            }

            Section {
                HStack {
                    Text("Всего")
                        .font(.headline)
                    Spacer()
                    Text(formatDuration(grandTotal))
                        .font(.headline.monospacedDigit())
                }
            }

            Section("По проектам") {
                if projects.isEmpty {
                    Text("Проектов пока нет.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(rows, id: \.project.id) { item in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(Color(hex: item.project.colorHex))
                                .frame(width: 10, height: 10)
                            Text(item.project.name)
                                .lineLimit(1)
                            Spacer()
                            Text(formatDuration(item.duration))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Время по проектам")
        .navigationBarTitleDisplayMode(.inline)
    }
}
