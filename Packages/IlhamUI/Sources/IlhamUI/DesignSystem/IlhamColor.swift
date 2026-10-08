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
    public static let accent = Color(light: rgb(0x1F7A6D), dark: rgb(0xD4B06A))
    /// Vurgu dolgulu düğmelerin üzerindeki metin (koyuda altın üstünde lacivert).
    public static let onAccent = Color(light: rgb(0xFFFFFF), dark: rgb(0x0E1A2B))
    /// Ekran zemini (koyuda dikey degradenin üstü).
    public static let background = Color(light: rgb(0xF6F4EF), dark: rgb(0x0E1A2B))
    /// Ekran zemin degradesinin altı (açıkta düz renk).
    public static let backgroundBottom = Color(light: rgb(0xF6F4EF), dark: rgb(0x13233A))
    /// Liste/form zemini (açıkta sistem gruplu zemin).
    public static let groupedBackground = Color(light: rgb(0xF2F2F7), dark: rgb(0x0E1A2B))
    public static let groupedBackgroundBottom = Color(light: rgb(0xF2F2F7), dark: rgb(0x13233A))
    public static let surface = Color(light: rgb(0xFFFFFF), dark: rgb(0x2A3A4F, opacity: 0.85))
    public static let surfaceHighlight = Color(light: rgb(0xE3F1EE), dark: rgb(0x3A4A5E, opacity: 0.9))
    /// Liste ve form satırlarının zemini.
    public static let listRow = Color(light: rgb(0xFFFFFF), dark: rgb(0x2A3A4F, opacity: 0.85))
    /// İkincil metin (açıkta sistem `secondaryLabel` tonu).
    public static let secondaryText = Color(light: rgb(0x3C3C43, opacity: 0.6), dark: rgb(0xA9B4C2))
    /// Arapça metin (koyuda neredeyse beyaz).
    public static let arabicText = Color(light: rgb(0x1C1C1E), dark: rgb(0xF5F1E6))
    /// Halka/ilerleme izi (zikirmatik). Koyuda altının saydamı arduvaz üstünde bulanıklaştığı için düz ton.
    public static let accentTrack = Color(light: rgb(0x1F7A6D, opacity: 0.15), dark: rgb(0x3A4A5E))
    public static let warning = Color(light: rgb(0xA35F00), dark: rgb(0xF2B04A))
    public static let danger = Color(light: rgb(0xB3261E), dark: rgb(0xF2827A))
    public static let heroGradientStart = Color(light: rgb(0x1F7A6D), dark: rgb(0x2B4566))
    public static let heroGradientEnd = Color(light: rgb(0x2E5E7E), dark: rgb(0x1C2E47))

    /// "Ayet" rozeti: koyuda camgöbeği tonlu.
    public static let verseChip = Color(light: rgb(0x1F7A6D), dark: rgb(0x6FCFC0))
    public static let verseChipBackground = Color(light: rgb(0xE3F1EE), dark: rgb(0x2F7F78, opacity: 0.28))
    /// "Hadis" rozeti: koyuda altın tonlu.
    public static let hadithChip = Color(light: rgb(0x8A5A12), dark: rgb(0xE2C27F))
    public static let hadithChipBackground = Color(light: rgb(0xF5EAD3), dark: rgb(0xD4B06A, opacity: 0.2))

    static func rgb(_ hex: UInt32, opacity: Double = 1) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension Color {
    /// Görünüme göre açık veya koyu tonu seçen dinamik renk.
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
