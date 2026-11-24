import CoreKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Asset kataloğu gerektirmeyen, açık/koyu moda uyumlu renkler.
///
/// Açık görünüm: krem zemin + deniz yeşili vurgu. Koyu görünüm: lacivert zemin (#0E1A2B → #13233A),
/// yarı saydam arduvaz-mavi kartlar ve sıcak altın vurgu. Gövde metinleri koyu zeminde WCAG AA (≥ 4.5:1) sağlar:
/// `secondaryText` (#A9B4C2) kart üzerinde ~6:1, `accent` (#D4B06A) ~6.5:1.
public enum IlhamColor {
    /// Vurgu: açıkta deniz yeşili, koyuda altın. Sekme çubuğu, düğmeler, halka ve anahtarlar bunu kullanır.
    public static let accent = Color(light: rgb(BrandPalette.green), dark: rgb(BrandPalette.gold))
    /// Vurgu dolgulu düğmelerin üzerindeki metin (koyuda altın üstünde lacivert).
    public static let onAccent = Color(light: rgb(0xFFFFFF), navy: rgb(BrandPalette.navy), charcoal: rgb(BrandPalette.charcoal))
    /// Ekran zemini (koyuda dikey degradenin üstü).
    public static let background = Color(light: rgb(BrandPalette.cream), navy: rgb(BrandPalette.navy), charcoal: rgb(BrandPalette.charcoal))
    /// Ekran zemin degradesinin altı (açıkta düz renk).
    public static let backgroundBottom = Color(light: rgb(BrandPalette.cream), navy: rgb(0x13233A), charcoal: rgb(0x1C1D21))
    /// Liste/form zemini (açıkta sistem gruplu zemin).
    public static let groupedBackground = Color(light: rgb(0xF2F2F7), navy: rgb(BrandPalette.navy), charcoal: rgb(BrandPalette.charcoal))
    public static let groupedBackgroundBottom = Color(light: rgb(0xF2F2F7), navy: rgb(0x13233A),
                                                      charcoal: rgb(0x1C1D21))
    public static let surface = Color(light: rgb(0xFFFFFF), navy: rgb(0x2A3A4F, opacity: 0.85), charcoal: rgb(0x2C2E33, opacity: 0.9))
    public static let surfaceHighlight = Color(light: rgb(0xE3F1EE), navy: rgb(0x3A4A5E, opacity: 0.9),
                                               charcoal: rgb(0x3A3D44, opacity: 0.9))
    /// Liste ve form satırlarının zemini.
    public static let listRow = Color(light: rgb(0xFFFFFF), navy: rgb(0x2A3A4F, opacity: 0.85), charcoal: rgb(0x2C2E33, opacity: 0.9))
    /// İkincil metin. Açıkta opak #5E5E66: krem zeminde 5,8:1, beyaz kartta 6,4:1 (WCAG AA ≥ 4,5:1). Sistemin
    /// yarı saydam `secondaryLabel` tonu krem zeminde 3,3:1'de kalıyordu.
    public static let secondaryText = Color(light: rgb(0x5E5E66), navy: rgb(BrandPalette.navySecondaryText),
                                            charcoal: rgb(BrandPalette.charcoalSecondaryText))
    /// Arapça metin (koyuda neredeyse beyaz).
    public static let arabicText = Color(light: rgb(0x1C1C1E), dark: rgb(BrandPalette.ivory))
    /// Halka/ilerleme izi (zikirmatik). Koyuda altının saydamı arduvaz üstünde bulanıklaştığı için düz ton.
    public static let accentTrack = Color(light: rgb(BrandPalette.green, opacity: 0.15), navy: rgb(0x3A4A5E), charcoal: rgb(0x3A3D44))
    public static let warning = Color(light: rgb(0xA35F00), dark: rgb(0xF2B04A))
    public static let danger = Color(light: rgb(0xB3261E), dark: rgb(0xF2827A))
    public static let heroGradientStart = Color(light: rgb(BrandPalette.green), navy: rgb(0x22406A), charcoal: rgb(0x2A2C31))
    public static let heroGradientEnd = Color(light: rgb(0x2E5E7E), navy: rgb(BrandPalette.navyTop),
                                              charcoal: rgb(BrandPalette.charcoalTop))

    /// Ana ekrandaki hat (Kaf 50:1): yukarıdan aşağıya hafifleyen altın (açıkta bronz) geçiş.
    public static let calligraphyTop = Color(light: rgb(0xA6762A, opacity: 0.55), dark: rgb(0xE8CD92, opacity: 0.62))
    public static let calligraphyBottom = Color(light: rgb(0x8A5A12, opacity: 0.28), dark: rgb(BrandPalette.gold, opacity: 0.30))
    /// Vakit kartı motifi ve ilerleme çubuğu.
    public static let heroMotif = Color(light: rgb(0xF5E6C4, opacity: 0.16), dark: rgb(BrandPalette.gold, opacity: 0.10))
    public static let heroProgress = Color(light: rgb(0xF5E6C4), dark: rgb(BrandPalette.gold))
    public static let heroTrack = Color(light: rgb(0xFFFFFF, opacity: 0.28), dark: rgb(BrandPalette.gold, opacity: 0.22))

    /// "Ayet" rozeti: koyuda camgöbeği tonlu.
    public static let verseChip = Color(light: rgb(BrandPalette.green), dark: rgb(0x6FCFC0))
    public static let verseChipBackground = Color(light: rgb(0xE3F1EE), dark: rgb(0x2F7F78, opacity: 0.28))
    /// "Hadis" rozeti: koyuda altın tonlu.
    public static let hadithChip = Color(light: rgb(0x8A5A12), dark: rgb(0xE2C27F))
    public static let hadithChipBackground = Color(light: rgb(0xF5EAD3), dark: rgb(BrandPalette.gold, opacity: 0.2))

    static func rgb(_ hex: UInt32, opacity: Double = 1) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Koyu görünümün rengi. App Group'taki tercihten okunur; uygulama ve widget aynı değeri görür.
public enum DarkPalette: String, Codable, CaseIterable, Sendable {
    case navy, charcoal

    public var title: String {
        switch self {
        case .navy: "Lacivert"
        case .charcoal: "Antrasit"
        }
    }

    static let defaultsKey = BrandPalette.darkPaletteDefaultsKey

    /// App Group ayarları tek örnek: dinamik renk sağlayıcısı her trait çözümünde okur, her seferinde yeni
    /// `UserDefaults(suiteName:)` oluşturulmaz (A-21).
    nonisolated(unsafe) private static let sharedDefaults = UserDefaults(suiteName: AppGroup.identifier)

    /// Dinamik renkler her çizimde bunu okur (UserDefaults bellekte önbellekli, ucuz).
    public static var current: DarkPalette {
        get { sharedDefaults?.string(forKey: defaultsKey).flatMap(DarkPalette.init) ?? .navy }
        set { sharedDefaults?.set(newValue.rawValue, forKey: defaultsKey) }
    }
}

extension Color {
    /// Açık görünüm ve iki koyu palet için ayrı ton.
    init(light: Color, navy: Color, charcoal: Color) {
        #if canImport(UIKit)
        let lightColor = UIColor(light)
        let navyColor = UIColor(navy)
        let charcoalColor = UIColor(charcoal)
        self.init(uiColor: UIColor { traits in
            guard traits.userInterfaceStyle == .dark else { return lightColor }
            return DarkPalette.current == .charcoal ? charcoalColor : navyColor
        })
        #else
        self.init(light: light, dark: navy)
        #endif
    }

    /// Görünüme göre açık veya koyu tonu seçen dinamik renk (iki koyu palette aynı).
    init(light: Color, dark: Color) {
        #if canImport(UIKit)
        let lightColor = UIColor(light)
        let darkColor = UIColor(dark)
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
        #elseif canImport(AppKit)
        let lightColor = NSColor(light)
        let darkColor = NSColor(dark)
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? darkColor : lightColor
        })
        #else
        self = light
        #endif
    }
}

/// Ekran zemini: açıkta düz krem, koyuda dikey lacivert degrade.
struct IlhamScreenBackground: View {
    var grouped = false

    var body: some View {
        LinearGradient(
            colors: grouped
                ? [IlhamColor.groupedBackground, IlhamColor.groupedBackgroundBottom]
                : [IlhamColor.background, IlhamColor.backgroundBottom],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

extension View {
    /// Düz ekranlar (ScrollView/VStack) için zemin.
    func ilhamScreenBackground() -> some View {
        background(IlhamScreenBackground())
    }

    /// List/Form için zemin: sistem zemini gizlenir, yerine tasarım zemini çizilir.
    func ilhamListBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(IlhamScreenBackground(grouped: true))
    }
}
