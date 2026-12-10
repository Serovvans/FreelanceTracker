import SwiftUI
import SwiftData

@main
struct FreelanceTrackerApp: App {
    let container: ModelContainer
    let timerService: TimerService

    init() {
        let schema = Schema([
            Project.self,
            ProjectTask.self,
            TimeEntry.self,
            Payment.self,
            DocumentItem.self
        ])
        do {
            container = try ModelContainer(for: schema)
        } catch {
            fatalError("Не удалось создать хранилище: \(error)")
        }
        timerService = TimerService(context: container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(timerService)
                .environment(AppSettings.shared)
        }
        .modelContainer(container)
    }
}
