import SwiftUI
import SwiftData

/// Детальная страница проекта: сводка, задачи, записи времени.
/// Разделы «Оплаты», «Документы», «Статистика» реализует Диана — здесь заглушки.
struct ProjectDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(TimerService.self) private var timerService

    let project: Project

    @State private var showingAddTask = false
    @State private var showingAddTime = false
    @State private var showingEditProject = false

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
            // Сводка проекта
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        StatusBadge(status: project.status)
                        Spacer()
                        Text(formatDuration(totalTime))
                            .font(.title3.monospacedDigit().weight(.semibold))
                            .accessibilityLabel("Всего времени")
                    }
                    if let client = project.clientName, !client.isEmpty {
                        Label(client, systemImage: "person.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if let rate = project.ratePerHour {
                        Label("\(formatMoney(rate, currency: project.currency)) в час", systemImage: "banknote")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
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

            // Разделы другого разработчика
            Section("В разработке (Диана)") {
                DisabledSectionRow(title: "Оплаты и чеки", icon: "banknote")
                DisabledSectionRow(title: "Документы", icon: "doc.text")
                DisabledSectionRow(title: "Отчёт по времени и статистика", icon: "chart.bar")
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
}

/// Строка задачи с чекбоксом, приоритетом, дедлайном и действиями свайпа.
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
                    if isTimerActive {
                        Label("Таймер", systemImage: "timer")
                            .font(.caption2)
                            .foregroundStyle(.blue)
                    }
                }
            }

            Spacer()

            if !task.isDone && !isTimerActive {
                Button {
                    timerService.start(on: task)
                } label: {
                    Image(systemName: "play.circle")
                        .font(.title3)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Запустить таймер")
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

struct DisabledSectionRow: View {
    let title: String
    let icon: String

    var body: some View {
        Label(title, systemImage: icon)
            .foregroundStyle(.secondary)
    }
}
