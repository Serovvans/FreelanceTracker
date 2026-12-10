import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(TimerService.self) private var timerService

    @State private var exportURL: URL? = nil
    @State private var showingImport = false
    @State private var showingResetConfirm = false
    @State private var importResult: Result<Int, Error>? = nil
    @State private var exportError: String? = nil
    @State private var reminderHoursText: String = ""

    var body: some View {
        @Bindable var bindableSettings = settings

        return Form {
            Section("Оплата") {
                Picker("Валюта по умолчанию", selection: $bindableSettings.defaultCurrency) {
                    ForEach(AppSettings.supportedCurrencies, id: \.self) { code in
                        Text("\(code) \(currencySymbol(for: code))").tag(code)
                    }
                }
            }

            Section("Таймер") {
                Toggle("Напоминать о долгом таймере", isOn: $bindableSettings.timerReminderEnabled)
                if bindableSettings.timerReminderEnabled {
                    // Ручная настройка порога в часах (по умолчанию 4 ч).
                    HStack {
                        Text("Напоминать через")
                        Spacer()
                        TextField("4", text: $reminderHoursText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 70)
                            .accessibilityIdentifier("reminderHoursField")
                        Text("ч")
                            .foregroundStyle(.secondary)
                    }
                    Stepper(
                        "Точная настройка: \(formatHours(bindableSettings.timerReminderHours))",
                        value: $bindableSettings.timerReminderHours,
                        in: 0.5...48,
                        step: 0.5
                    )
                }
            }

            Section("Резервная копия") {
                Button {
                    export()
                } label: {
                    Label("Экспортировать данные (JSON)", systemImage: "square.and.arrow.up")
                }

                if let url = exportURL {
                    ShareLink(item: url) {
                        Label("Поделиться файлом бэкапа", systemImage: "paperplane")
                    }
                }

                Button {
                    showingImport = true
                } label: {
                    Label("Импортировать бэкап", systemImage: "square.and.arrow.down")
                }
            }

            Section {
                Button {
                    showingResetConfirm = true
                } label: {
                    Label("Удалить все данные", systemImage: "trash")
                        .foregroundStyle(.red)
                }
                .accessibilityIdentifier("deleteAllDataButton")
            }
        }
        .navigationTitle("Настройки")
        .onAppear {
            reminderHoursText = hoursText(settings.timerReminderHours)
        }
        .onChange(of: reminderHoursText) { _, newValue in
            let normalized = newValue.replacingOccurrences(of: ",", with: ".")
            if let hours = Double(normalized), hours > 0 {
                settings.timerReminderHours = min(max(hours, 0.5), 48)
            }
        }
        .onChange(of: settings.timerReminderHours) { _, newValue in
            let text = hoursText(newValue)
            if reminderHoursText != text {
                reminderHoursText = text
            }
        }
        .alert("Ошибка экспорта", isPresented: .constant(exportError != nil)) {
            Button("OK") { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
        .confirmationDialog(
            "Удалить все проекты, задачи, записи времени, оплаты и документы? Действие необратимо.",
            isPresented: $showingResetConfirm,
            titleVisibility: .visible
        ) {
            Button("Удалить всё", role: .destructive) {
                resetData()
            }
            Button("Отмена", role: .cancel) {}
        }
        .fileImporter(
            isPresented: $showingImport,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .alert(
            importResultTitle,
            isPresented: .constant(importResult != nil),
            actions: {
                Button("OK") { importResult = nil }
            },
            message: {
                Text(importResultMessage)
            }
        )
    }

    private var importResultTitle: String {
        switch importResult {
        case .success: return "Импорт завершён"
        case .failure: return "Ошибка импорта"
        case nil: return ""
        }
    }

    private var importResultMessage: String {
        switch importResult {
        case .success(let count):
            return "Импортировано проектов: \(count)."
        case .failure(let error):
            return error.localizedDescription
        case nil:
            return ""
        }
    }

    private func formatHours(_ hours: Double) -> String {
        hours.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(hours)) ч" : String(format: "%.1f ч", hours)
    }

    /// "4" / "2,5" — без суффикса «ч», для поля ввода.
    private func hoursText(_ hours: Double) -> String {
        hours.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(hours))" : String(format: "%.1f", hours)
    }

    private func export() {
        do {
            exportURL = try BackupService.exportJSON(context: context)
        } catch {
            exportError = error.localizedDescription
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            do {
                timerService.stop()
                let count = try BackupService.importJSON(from: url, context: context)
                importResult = .success(count)
            } catch {
                importResult = .failure(error)
            }
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        case .failure(let error):
            importResult = .failure(error)
        }
    }

    private func resetData() {
        timerService.stop()
        try? BackupService.clearAll(context: context)
    }
}
