import SwiftUI
import SwiftData

/// Форма создания и редактирования проекта.
struct ProjectFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings

    /// Если передан — режим редактирования.
    var projectToEdit: Project? = nil

    @State private var name: String = ""
    @State private var clientName: String = ""
    @State private var colorHex: String = ProjectPalette.all[0]
    @State private var status: ProjectStatus = .active
    @State private var rateText: String = ""
    @State private var currency: String = "RUB"

    private var isEditing: Bool { projectToEdit != nil }

    private var parsedRate: Decimal? {
        let normalized = rateText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard !normalized.isEmpty else { return nil }
        return Decimal(string: normalized)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        Form {
            Section("Основное") {
                TextField("Название проекта", text: $name)
                    .accessibilityIdentifier("projectNameField")
                TextField("Заказчик", text: $clientName)
                Picker("Статус", selection: $status) {
                    ForEach(ProjectStatus.allCases) { status in
                        Text(status.title).tag(status)
                    }
                }
            }

            Section("Цвет") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(ProjectPalette.all, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 36, height: 36)
                                .overlay {
                                    if colorHex == hex {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.white)
                                            .font(.callout.weight(.bold))
                                    }
                                }
                                .overlay {
                                    Circle()
                                        .strokeBorder(colorHex == hex ? Color.primary : .clear, lineWidth: 2)
                                }
                                .onTapGesture {
                                    colorHex = hex
                                }
                                .accessibilityLabel("Цвет \(hex)")
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("Оплата") {
                TextField("Ставка в час (необязательно)", text: $rateText)
                    .keyboardType(.decimalPad)
                Picker("Валюта", selection: $currency) {
                    ForEach(AppSettings.supportedCurrencies, id: \.self) { code in
                        Text("\(code) \(currencySymbol(for: code))").tag(code)
                    }
                }
            }
        }
        .navigationTitle(isEditing ? "Проект" : "Новый проект")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                }
                .accessibilityLabel("Отменить")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    save()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(canSave ? Color.blue : Color.gray.opacity(0.4))
                        )
                }
                .disabled(!canSave)
                .accessibilityLabel("Сохранить")
                .accessibilityIdentifier("saveProjectButton")
            }
        }
        .onAppear {
            if let project = projectToEdit {
                name = project.name
                clientName = project.clientName ?? ""
                colorHex = project.colorHex
                status = project.status
                rateText = project.ratePerHour.map { "\($0)" } ?? ""
                currency = project.currency
            } else {
                currency = settings.defaultCurrency
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedClient = clientName.trimmingCharacters(in: .whitespaces)
        if let project = projectToEdit {
            project.name = trimmedName
            project.clientName = trimmedClient.isEmpty ? nil : trimmedClient
            project.colorHex = colorHex
            project.status = status
            project.ratePerHour = parsedRate
            project.currency = currency
        } else {
            let project = Project(
                name: trimmedName,
                clientName: trimmedClient.isEmpty ? nil : trimmedClient,
                colorHex: colorHex,
                status: status,
                ratePerHour: parsedRate,
                currency: currency
            )
            context.insert(project)
        }
        try? context.save()
        dismiss()
    }
}
