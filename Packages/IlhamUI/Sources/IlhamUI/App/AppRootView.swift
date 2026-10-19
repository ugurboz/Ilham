import SwiftUI

/// Uygulamanın kök görünümü: beş sekme (Bugün, İçerik, Kur'an, Namaz, Ayarlar) + ilk açılış tanıtımı.
///
/// `model.start()` ilk görünümde, `model.sceneBecameActive()` sahne öne geldiğinde otomatik çağrılır;
/// app target'ın ayrıca çağırması gerekmez (ikisi de tekrar çağrıya dayanıklıdır).
public struct AppRootView: View {
    @Bindable private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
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
                .tabItem { Label { Text("Namaz") } icon: { Image.namazTab } }
                .tag(Tab.namaz)
            SettingsView(model: model)
                .tabItem { Label("Ayarlar", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        // Koyu palet değişince dinamik renkler yeniden çözülsün diye ağaç yeniden kurulur (seçili sekme korunur).
        .id(model.darkPalette)
        .tint(IlhamColor.accent)
        .preferredColorScheme(model.theme.colorScheme)
        .task { await model.start() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await model.sceneBecameActive() }
        }
        .ilhamFullScreenCover(isPresented: $model.isOnboardingPresented) {
            OnboardingView(model: model)
                .preferredColorScheme(model.theme.colorScheme)
        }
    }
}

private extension Image {
    /// Secde silueti; docs/design/symbols/make_namaz_tab_icon.py üretir (şablon görsel, sekme rengini alır).
    static let namazTab = Image("namaz.secde", bundle: .module)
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
