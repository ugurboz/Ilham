import SwiftUI

/// Uygulamanın kök görünümü. Faz 1'de sekmeli yapı (Vakitler, İçerik, Zikirmatik, Ayarlar) buraya gelecek.
struct RootView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "İlham",
                systemImage: "moon.stars",
                description: Text("Proje iskeleti hazır.")
            )
        }
    }
}

#Preview {
    RootView()
}
