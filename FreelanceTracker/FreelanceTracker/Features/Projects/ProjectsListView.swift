import SwiftUI
import SwiftData

struct ProjectsListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Project.createdAt, order: .reverse) private var projects: [Project]

    @State private var showingAdd = false
    @State private var showArchived = false

    private var visibleProjects: [Project] {
        showArchived ? projects : projects.filter { $0.status != .archived }
    }

    var body: some View {
        List {
            ForEach(visibleProjects) { project in
                NavigationLink(destination: ProjectDetailView(project: project)) {
                    ProjectRow(project: project)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        context.delete(project)
                        try? context.save()
                    } label: {
                        Label("Удалить", systemImage: "trash")
                    }
                    if project.status != .archived {
                        Button {
                            project.status = .archived
                            try? context.save()
                        } label: {
                            Label("Архив", systemImage: "archivebox")
                        }
                        .tint(.gray)
                    } else {
                        Button {
                            project.status = .active
                            try? context.save()
                        } label: {
                            Label("Вернуть", systemImage: "arrow.uturn.backward")
                        }
                        .tint(.orange)
                    }
                }
            }
        }
        .navigationTitle("Проекты")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Новый проект")
            }
            ToolbarItem(placement: .topBarLeading) {
                Toggle("Архив", isOn: $showArchived)
                    .toggleStyle(.button)
                    .font(.footnote)
            }
        }
        .sheet(isPresented: $showingAdd) {
            NavigationStack {
                ProjectFormView()
            }
        }
        .overlay {
            if visibleProjects.isEmpty {
                ContentUnavailableView {
                    Label("Нет проектов", systemImage: "folder")
                } description: {
                    Text("Нажмите «+», чтобы создать первый проект.")
                }
            }
        }
    }
}

/// Карточка проекта в списке: цвет, статус, суммарное время, ставка.
struct ProjectRow: View {
    let project: Project

    private var totalTime: TimeInterval {
        TimeReportService.totalTime(project: project)
    }

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color(hex: project.colorHex))
                .frame(width: 12, height: 12)

            VStack(alignment: .leading, spacing: 4) {
                Text(project.name)
                    .font(.headline)
                if let client = project.clientName, !client.isEmpty {
                    Text(client)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    StatusBadge(status: project.status)
                    if let rate = project.ratePerHour {
                        Text("\(formatMoney(rate, currency: project.currency))/ч")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            if totalTime > 0 {
                Text(formatDuration(totalTime))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("projectRow_\(project.name)")
    }
}

struct StatusBadge: View {
    let status: ProjectStatus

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
        case .active: return .green
        case .paused: return .orange
        case .completed: return .blue
        case .archived: return .gray
        }
    }
}
