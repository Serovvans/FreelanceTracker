import SwiftUI
import SwiftData

/// Детальная страница проекта: состояние, заказчик, задачи, записи времени,
/// ссылки на отчёты, оплаты и документы, экспорт в Excel для бухгалтерии.
struct ProjectDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(TimerService.self) private var timerService

    let project: Project

    @State private var showingAddTask = false
    @State private var showingAddTime = false
    @State private var showingEditProject = false
    @State private var exportURL: URL? = nil
    @State private var exportError: String? = nil

    private var activeTasks: [ProjectTask] {
        project.tasks
            .filter { !$0.isDone }
            .sorted { lhs, rhs in
                if lhs.priority.sortOrder != rhs.priority.sortOrder {
                    return lhs.priority.sortOrder < rhs.priority.sortOrder
                }
                return lhs.createdAt < rhs.createdAt
            }
    }

    private var doneTasks: [ProjectTask] {
        project.tasks.filter { $0.isDone }.sorted { $0.createdAt < $1.createdAt }
    }

    private var totalTime: TimeInterval {
        TimeReportService.totalTime(project: project)
    }

    var body: some View {
        List {
            // Панель состояния: статус и общее время
            Section {
                HStack {
                    StatusBadge(status: project.status)
                    Spacer()
                    Text(formatDuration(totalTime))
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .accessibilityLabel("Всего времени")
                }
                .padding(.vertical, 4)
            } header: {
                Text("Состояние")
            }

            // Заказчик и ставка
            Section {
                if let client = project.clientName, !client.isEmpty {
                    Label(client, systemImage: "person.fill")
                        .font(.subheadline)
                } else {
                    Label("Заказчик не указан", systemImage: "person")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let rate = project.ratePerHour {
                    Label("\(formatMoney(rate, currency: project.currency)) в час", systemImage: "banknote")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Заказчик")
            }

            // Задачи
            Section {
                ForEach(activeTasks) { task in
                    TaskRow(task: task)
                }
                if !doneTasks.isEmpty {
                    ForEach(doneTasks) { task in
                        TaskRow(task: task)
                    }
                }
            } header: {
                HStack {
                    Text("Задачи")
                    Spacer()
                    Button {
                        showingAddTask = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel("Новая задача")
                }
            }

            // Время
            Section {
                TimeEntriesListView(project: project)
            } header: {
                HStack {
                    Text("Время")
                    Spacer()
                    Button {
                        showingAddTime = true
                    } label: {
                        Label("Вручную", systemImage: "plus.circle.fill")
                            .font(.caption)
                    }
                    .accessibilityLabel("Добавить время вручную")
                }
            }

            // Отчёты, оплаты, документы
            Section("Учёт") {
                NavigationLink {
                    ProjectTimeReportView(project: project)
                } label: {
                    Label("Отчёт по времени", systemImage: "chart.bar")
                }
                NavigationLink {
                    PaymentsView(project: project)
                } label: {
                    Label("Оплаты и чеки", systemImage: "banknote")
                }
                NavigationLink {
                    DocumentsView(project: project)
                } label: {
                    Label("Документы", systemImage: "doc.text")
                }
            }

            // Экспорт для бухгалтерии
            Section("Экспорт") {
                Button {
                    exportExcel()
                } label: {
                    Label("Выгрузить задачи и время в Excel", systemImage: "tablecells")
                }
                .accessibilityIdentifier("exportExcelButton")

                if let url = exportURL {
                    ShareLink(item: url) {
                        Label("Поделиться файлом Excel", systemImage: "paperplane")
                    }
                }
            }
        }
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Изменить") {
                    showingEditProject = true
                }
            }
        }
        .alert("Ошибка экспорта", isPresented: .constant(exportError != nil)) {
            Button("OK") { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
        .sheet(isPresented: $showingEditProject) {
            NavigationStack {
                ProjectFormView(projectToEdit: project)
            }
        }
        .sheet(isPresented: $showingAddTask) {
            NavigationStack {
                TaskFormView(project: project)
            }
        }
        .sheet(isPresented: $showingAddTime) {
            NavigationStack {
                TimeEntryFormView(project: project)
            }
        }
    }

    private func exportExcel() {
        do {
            exportURL = try ExcelExportService.exportProject(project)
        } catch {
            exportError = error.localizedDescription
        }
    }
}

/// Строка задачи с чекбоксом, приоритетом, дедлайном и кнопкой таймера.
/// Когда таймер на задаче идёт — вместо тега «Таймер» показывается кнопка остановки (квадратик),
/// поэтому отступы строки не меняются при запуске таймера.
struct TaskRow: View {
    @Environment(\.modelContext) private var context
    @Environment(TimerService.self) private var timerService

    let task: ProjectTask

    @State private var showingEdit = false

    private var isTimerActive: Bool {
        timerService.currentTask?.id == task.id
    }

    private var isOverdue: Bool {
        guard let due = task.dueDate, !task.isDone else { return false }
        return due < Date()
    }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                task.isDone.toggle()
                if task.isDone {
                    timerService.handleTaskCompleted(task)
                }
                try? context.save()
            } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isDone ? "Снять отметку" : "Отметить выполненной")

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                HStack(spacing: 6) {
                    Text(task.priority.title)
                        .font(.caption2)
                        .foregroundStyle(priorityColor)
                    if let due = task.dueDate {
                        Text("до \(due.formatted(date: .numeric, time: .omitted))")
                            .font(.caption2)
                            .foregroundStyle(isOverdue ? Color.red : Color.secondary)
                    }
                }
            }

            Spacer()

            if !task.isDone {
                Button {
                    if isTimerActive {
                        timerService.stop()
                    } else {
                        timerService.start(on: task)
                    }
                } label: {
                    Image(systemName: isTimerActive ? "stop.fill" : "play.circle")
                        .font(.title3)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isTimerActive ? "Остановить таймер" : "Запустить таймер")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            showingEdit = true
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                timerService.handleTaskCompleted(task)
                context.delete(task)
                try? context.save()
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
        .sheet(isPresented: $showingEdit) {
            NavigationStack {
                TaskFormView(project: task.project!, taskToEdit: task)
            }
        }
    }

    private var priorityColor: Color {
        switch task.priority {
        case .high: return .red
        case .medium: return .orange
        case .low: return .secondary
        }
    }
}
