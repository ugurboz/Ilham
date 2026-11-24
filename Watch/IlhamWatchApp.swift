import SwiftUI

@main
struct IlhamWatchApp: App {
    @State private var model = WatchModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            TabView {
                TimesView(model: model)
                ZikirView(model: model.zikirmatik)
                QiblaView()
            }
            .tabViewStyle(.verticalPage)
            .tint(WatchPalette.gold)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.zikirmatik.flush() } // bekleyen sayaç yazımı
        }
    }
}

enum WatchPalette {
    static let gold = Color(red: 0xD4 / 255, green: 0xB0 / 255, blue: 0x6A / 255)
    static let navy = Color(red: 0x0E / 255, green: 0x1A / 255, blue: 0x2B / 255)
}
