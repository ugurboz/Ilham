import SwiftUI

/// Uygulamanın kök görünümü: dört sekme + ilk açılış tanıtımı.
///
/// `model.start()` ilk görünümde, `model.sceneBecameActive()` sahne öne geldiğinde otomatik çağrılır;
/// app target'ın ayrıca çağırması gerekmez (ikisi de tekrar çağrıya dayanıklıdır).
public struct AppRootView: View {
    @Bindable private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        TabView {
            TimesView(model: model)
                .tabItem { Label("Vakitler", systemImage: "clock") }
            DailyContentView(items: model.contentItems)
                .tabItem { Label("Günün İçeriği", systemImage: "book") }
            ZikirmatikView(model: model.zikirmatik)
                .tabItem { Label("Zikirmatik", systemImage: "circle.dotted") }
            SettingsView(model: model)
                .tabItem { Label("Ayarlar", systemImage: "gearshape") }
        }
        .tint(IlhamColor.accent)
        .task { await model.start() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await model.sceneBecameActive() }
        }
        .ilhamFullScreenCover(isPresented: $model.isOnboardingPresented) {
            OnboardingView(model: model)
        }
    }
}

#Preview("Uygulama") {
    AppRootView(model: PreviewSupport.makeModel())
}

#Preview("İlk açılış") {
    AppRootView(model: PreviewSupport.makeModel(onboardingCompleted: false))
}
