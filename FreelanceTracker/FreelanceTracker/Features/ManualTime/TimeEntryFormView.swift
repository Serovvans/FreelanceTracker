import SwiftUI
import SwiftData

/// Добавление времени вручную (если забыли запустить таймер) и редактирование существующих записей.
struct TimeEntryFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let project: Project
    var entryToEdit: TimeEntry? = nil

    @State private var selectedTask: ProjectTask? = nil
    @State private var date = Date()
    @State private var startTime = Date()
    @State private var endTime = Date().addingTimeInterval(3600)
    @State private var comment: String = ""

    private var isEditing: Bool { entryToEdit != nil }

    private var canSave: Bool {
        selectedTask != nil && !zeroDuration
    }

    /// Записи, пересекающиеся с введённым диапазоном (для предупреждения).
    private var overlappingEntries: [TimeEntry] {
        project.timeEntries.filter { entry in
            entry.id != entryToEdit?.id && !entry.isActive &&
            combinedStart < (entry.end ?? Date()) && combinedEnd > entry.start
        }
    }

    private func combinedDate(_ date: Date, timeOf other: Date) -> Date {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        let timeComponents = calendar.dateComponents([.hour, .minute], from: other)
        components.hour = timeComponents.hour
        components.minute = timeComponents.minute
        return calendar.date(from: components) ?? date
    }

    private var combinedStart: Date { combinedDate(date, timeOf: startTime) }

    /// Если время окончания не позже времени начала — работа закончилась после полуночи,
    /// поэтому к концу прибавляется +1 день.
    private var combinedEnd: Date {
        let end = combinedDate(date, timeOf: endTime)
        if end <= combinedStart {
            return Calendar.current.date(byAdding: .day, value: 1, to: end) ?? end
        }
        return end
    }

    /// Конец после полуночи (учтён следующий день).
    private var crossesMidnight: Bool {
        combinedDate(date, timeOf: endTime) <= combinedStart
    }

    /// Полный ноль часов — начало и конец совпадают, запись не сохраняется.
    private var zeroDuration: Bool {
        Calendar.current.dateComponents([.hour, .minute], from: startTime) ==
        Calendar.current.dateComponents([.hour, .minute], from: endTime)
    }

    var body: some View {
        Form {
            Section("Задача") {
                if project.tasks.isEmpty {
                    Text("Сначала создайте задачу в проекте — время привязывается к задаче.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Задача", selection: $selectedTask) {
                        Text("Выберите задачу").tag(ProjectTask?.none)
                        ForEach(project.tasks.sorted { $0.createdAt < $1.createdAt }) { task in
                            Text(task.title).tag(ProjectTask?.some(task))
                        }
                    }
                }
            }

            Section("Время") {
                DatePicker("Дата", selection: $date, displayedComponents: [.date])
                DatePicker("Начало", selection: $startTime, displayedComponents: [.hourAndMinute])
                DatePicker("Конец", selection: $endTime, displayedComponents: [.hourAndMinute])
                if zeroDuration {
                    Text("Начало и конец совпадают — длительность нулевая.")
                        .font(.footnote)
                        .foregroundStyle(.red)
                } else {
                    if crossesMidnight {
                        Label("Конец после полуночи — учтён следующий день.", systemImage: "moon.fill")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Text("Длительность: \(formatDuration(combinedEnd.timeIntervalSince(combinedStart)))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Комментарий") {
                TextField("Что делали?", text: $comment)
            }

            if !overlappingEntries.isEmpty {
                Section {
                    Label("Этот диапазон пересекается с \(overlappingEntries.count) другой записью (записями).",
                          systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
        }
        .navigationTitle(isEditing ? "Запись времени" : "Добавить время")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Сохранить") { save() }
                    .disabled(!canSave)
                    .accessibilityIdentifier("saveTimeEntryButton")
            }
        }
        .onAppear {
            if let entry = entryToEdit {
                selectedTask = entry.task
                date = entry.start
                startTime = entry.start
                endTime = entry.end ?? entry.start.addingTimeInterval(3600)
                comment = entry.comment ?? ""
            }
        }
    }

    private func save() {
        guard let task = selectedTask else { return }
        let trimmedComment = comment.trimmingCharacters(in: .whitespaces)
        if let entry = entryToEdit {
            entry.task = task
            entry.start = combinedStart
            entry.end = combinedEnd
            entry.comment = trimmedComment.isEmpty ? nil : trimmedComment
            entry.isEdited = true
        } else {
            let entry = TimeEntry(
                start: combinedStart,
                end: combinedEnd,
                source: .manual,
                comment: trimmedComment.isEmpty ? nil : trimmedComment,
                isEdited: false
            )
            entry.task = task
            entry.project = project
            context.insert(entry)
        }
        try? context.save()
        dismiss()
    }
}
