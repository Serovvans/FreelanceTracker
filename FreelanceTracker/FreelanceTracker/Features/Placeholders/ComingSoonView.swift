import SwiftUI

/// Заглушка для разделов, которые реализует другой разработчик.
struct ComingSoonView: View {
    let title: String
    let owner: String
    let icon: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: icon)
        } description: {
            Text("Раздел в разработке, ответственный — \(owner).")
        }
    }
}
