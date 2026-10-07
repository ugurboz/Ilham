import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Asset kataloğu gerektirmeyen, açık/koyu moda uyumlu renkler.
public enum IlhamColor {
    /// Sakin deniz yeşili.
    public static let accent = Color(light: rgb(0x1F7A6D), dark: rgb(0x5CC8B4))
    public static let background = Color(light: rgb(0xF6F4EF), dark: rgb(0x0E1315))
    public static let surface = Color(light: rgb(0xFFFFFF), dark: rgb(0x1A2124))
    public static let surfaceHighlight = Color(light: rgb(0xE3F1EE), dark: rgb(0x1F3833))
    public static let warning = Color(light: rgb(0xA35F00), dark: rgb(0xF2B04A))
    public static let danger = Color(light: rgb(0xB3261E), dark: rgb(0xF2827A))
    public static let heroGradientStart = Color(light: rgb(0x1F7A6D), dark: rgb(0x16453F))
    public static let heroGradientEnd = Color(light: rgb(0x2E5E7E), dark: rgb(0x1B2F3F))

    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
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
