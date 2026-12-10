import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            NavigationStack {
                ProjectsListView()
            }
            .tabItem {
                Label("Проекты", systemImage: "folder.fill")
            }

            NavigationStack {
                StatisticsView()
            }
            .tabItem {
                Label("Статистика", systemImage: "chart.bar.fill")
            }

            NavigationStack {
                DocumentsView()
            }
            .tabItem {
                Label("Документы", systemImage: "doc.text.fill")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Настройки", systemImage: "gearshape.fill")
            }
        }
        .safeAreaInset(edge: .bottom) {
            ActiveTimerBar()
        }
    }
}
