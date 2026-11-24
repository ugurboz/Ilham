import CoreKit
import StoreKit
import SwiftUI

/// Uygulamanın kök görünümü: beş sekme (Bugün, İçerik, Kur'an, Namaz, Ayarlar) + ilk açılış tanıtımı.
///
/// `model.start()` ilk görünümde, `model.sceneBecameActive()` sahne öne geldiğinde otomatik çağrılır;
/// app target'ın ayrıca çağırması gerekmez (ikisi de tekrar çağrıya dayanıklıdır).
public struct AppRootView: View {
    @Bindable private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var selectedTab = Self.initialTab

    public enum Tab: Int, Hashable {
        // Ham değerler DEBUG başlatma argümanında kullanılır; yeni sekme sona eklenir.
        case today, content, namaz, settings, quran
    }

    public init(model: AppModel) {
        self.model = model
        IlhamFonts.registerIfNeeded()
    }

    public var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(model: model)
                .tabItem { Label("Bugün", systemImage: "house") }
                .tag(Tab.today)
            DailyContentView(model: model)
                .tabItem { Label("İçerik", systemImage: "book") }
                .tag(Tab.content)
            QuranView(model: model.quran)
                .tabItem { Label("Kur'an", systemImage: "text.book.closed") }
                .tag(Tab.quran)
            NamazView(model: model)
                // Özel SF Symbol adıyla yüklenir: üretilen `ImageResource` erişimcisi eski Xcode'larda (CI) oluşmuyor.
                .tabItem { Label { Text("Namaz") } icon: { Image("namaz.secde", bundle: .module) } }
                .tag(Tab.namaz)
            SettingsView(model: model)
                .tabItem { Label("Ayarlar", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        // Koyu palet değişince dinamik renkler yeniden çözülsün diye ağaç yeniden kurulur (seçili sekme korunur).
        .id(model.darkPalette)
        .tint(IlhamColor.accent)
        .preferredColorScheme(model.theme.colorScheme)
        .task {
            await model.start()
            #if DEBUG
            await RamadanLiveActivity.startDemoIfRequested(districtName: model.districtName)
            #endif
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                model.zikirmatik.flush() // bekleyen sayaç yazımı arka plana geçmeden diske
                return
            }
            Task { await model.sceneBecameActive() }
        }
        // Olumlu an: bugün bir namaz daha işaretlendi. Dokunuşun geri bildirimi bitsin diye kısa bir bekleme.
        .onChange(of: model.dailyGoal.today.prayers.count) { old, new in
            guard new > old, model.consumeReviewPromptOpportunity() else { return }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                requestReview()
            }
        }
        // Widget ve Live Activity dokunuşu ilgili sekmeyi açar (bkz. `AppDestination`).
        .onOpenURL { url in
            if let destination = AppDestination(url: url) { selectedTab = Tab(destination) }
        }
        .ilhamFullScreenCover(isPresented: $model.isOnboardingPresented) {
            OnboardingView(model: model)
                .preferredColorScheme(model.theme.colorScheme)
        }
    }
}

extension AppRootView.Tab {
    init(_ destination: AppDestination) {
        switch destination {
        case .today: self = .today
        case .content: self = .content
        case .quran: self = .quran
        case .namaz: self = .namaz
        case .settings: self = .settings
        }
    }
}

extension AppRootView {
    /// Ekran görüntüsü/test için: `-IlhamInitialTab 2` başlatma argümanı (yalnızca DEBUG).
    static var initialTab: Tab {
        #if DEBUG
        return Tab(rawValue: UserDefaults.standard.integer(forKey: "IlhamInitialTab")) ?? .today
        #else
        return .today
        #endif
    }
}

#Preview("Uygulama") {
    AppRootView(model: PreviewSupport.makeModel())
}

#Preview("İlk açılış") {
    AppRootView(model: PreviewSupport.makeModel(onboardingCompleted: false))
}
