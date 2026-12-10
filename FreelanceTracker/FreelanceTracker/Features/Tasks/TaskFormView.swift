import SwiftUI
import SwiftData

/// Форма создания и редактирования задачи внутри проекта.
struct TaskFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let project: Project
    var taskToEdit: ProjectTask? = nil

    @State private var title: String = ""
    @State private var notes: String = ""
    @State private var priority: TaskPriority = .medium
    @State private var hasDueDate = false
    @State private var dueDate = Date()

    private var isEditing: Bool { taskToEdit != nil }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        Form {
            Section("Задача") {
                TextField("Название", text: $title)
                    .accessibilityIdentifier("taskTitleField")
                TextField("Заметки", text: $notes, axis: .vertical)
                    .lineLimit(2...6)
            }

            Section {
                Picker("Приоритет", selection: $priority) {
                    ForEach(TaskPriority.allCases) { priority in
                        Text(priority.title).tag(priority)
                    }
                }
                Toggle("Дедлайн", isOn: $hasDueDate.animation())
                if hasDueDate {
                    DatePicker("Дата", selection: $dueDate, displayedComponents: [.date])
                        .datePickerStyle(.compact)
                }
            }
        }
        .navigationTitle(isEditing ? "Задача" : "Новая задача")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Сохранить") { save() }
                    .disabled(!canSave)
                    .accessibilityIdentifier("saveTaskButton")
            }
        }
        .onAppear {
            if let task = taskToEdit {
                title = task.title
                notes = task.notes ?? ""
                priority = task.priority
                hasDueDate = task.dueDate != nil
                dueDate = task.dueDate ?? Date()
            }
        }
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespaces)
        let deadline = hasDueDate ? dueDate : nil
        if let task = taskToEdit {
            task.title = trimmedTitle
            task.notes = trimmedNotes.isEmpty ? nil : trimmedNotes
            task.priority = priority
            task.dueDate = deadline
        } else {
            let task = ProjectTask(
                title: trimmedTitle,
                notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
                priority: priority,
                dueDate: deadline
            )
            task.project = project
            context.insert(task)
        }
        try? context.save()
        dismiss()
    }
}
