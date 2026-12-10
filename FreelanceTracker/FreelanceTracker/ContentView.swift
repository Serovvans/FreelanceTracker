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

            ComingSoonView(title: "Статистика", owner: "Диана", icon: "chart.bar.fill")
                .tabItem {
                    Label("Статистика", systemImage: "chart.bar.fill")
                }

            ComingSoonView(title: "Документы", owner: "Диана", icon: "doc.text.fill")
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
