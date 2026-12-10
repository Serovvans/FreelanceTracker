import SwiftUI
import SwiftData

/// Список записей времени проекта, сгруппированных по дням.
/// Редактирование по тапу, удаление свайпом.
struct TimeEntriesListView: View {
    @Environment(\.modelContext) private var context
    @Environment(TimerService.self) private var timerService

    let project: Project

    @State private var editingEntry: TimeEntry? = nil

    private var entries: [TimeEntry] {
        project.timeEntries.sorted { $0.start > $1.start }
    }

    private var groupedByDay: [(day: Date, entries: [TimeEntry])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.start) }
        return grouped
            .map { (day: $0.key, entries: $0.value.sorted { $0.start > $1.start }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        listContent
            .sheet(item: $editingEntry) { entry in
                NavigationStack {
                    TimeEntryFormView(project: project, entryToEdit: entry)
                }
            }
    }

    @ViewBuilder
    private var listContent: some View {
        if entries.isEmpty {
            Text("Записей пока нет — запустите таймер на задаче или добавьте время вручную.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else {
            ForEach(groupedByDay, id: \.day) { group in
                Section {
                    ForEach(group.entries) { entry in
                        TimeEntryRow(entry: entry)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                guard !entry.isActive else { return }
                                editingEntry = entry
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    if entry.isActive {
                                        timerService.stop()
                                    }
                                    context.delete(entry)
                                    try? context.save()
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                    }
                } header: {
                    HStack {
                        Text(group.day.formatted(date: .long, time: .omitted))
                        Spacer()
                        Text(formatDuration(group.entries.reduce(0) { $0 + $1.duration }))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// Строка записи времени: задача, диапазон, длительность, источник.
struct TimeEntryRow: View {
    let entry: TimeEntry

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.task?.title ?? "Без задачи")
                    .font(.subheadline.weight(.medium))
                HStack(spacing: 6) {
                    Text("\(formatTime(entry.start)) – \(entry.end.map(formatTime) ?? "…")")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text(entry.source.title)
                        .font(.caption2)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(sourceColor.opacity(0.15), in: Capsule())
                        .foregroundStyle(sourceColor)
                    if entry.isEdited {
                        Text("изменено")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .italic()
                    }
                }
                if let comment = entry.comment, !comment.isEmpty {
                    Text(comment)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if entry.isActive {
                Text("идёт")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.blue)
            } else {
                Text(formatDuration(entry.duration))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var sourceColor: Color {
        switch entry.source {
        case .timer: return .blue
        case .manual: return .purple
        }
    }
}
