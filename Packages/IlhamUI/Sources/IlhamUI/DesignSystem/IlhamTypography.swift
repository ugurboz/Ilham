import SwiftUI

/// Dynamic Type metin stillerine dayalı yazı tipleri. Sabit boyut yalnızca geri sayım/sayaç kahramanında,
/// o da `@ScaledMetric` ile ölçeklenir.
public enum IlhamTypography {
    public static let screenTitle = Font.largeTitle.weight(.bold)
    public static let sectionTitle = Font.title3.weight(.semibold)
    public static let cardTitle = Font.headline
    public static let body = Font.body
    public static let bodyEmphasis = Font.body.weight(.semibold)
    public static let caption = Font.footnote
    public static let overline = Font.caption.weight(.semibold)
    /// Ayetlerin Arapçası: Diyanet'in mushaf yazı tipi (yüklenemezse sistem yazı tipi), Dynamic Type ile ölçeklenir.
    public static let arabic = Font.custom(IlhamFonts.arabicName, size: 26, relativeTo: .title2)
    /// Okuma metinleri (meal, hadis): sistemin serif ailesi.
    public static let reading = Font.system(.title3, design: .serif)
    /// Ana ekrandaki hat (Diyanet mushaf yazı tipi).
    public static func calligraphy(size: CGFloat) -> Font {
        .custom(IlhamFonts.calligraphyName, fixedSize: size)
    }
    public static let prayerTime = Font.title3.monospacedDigit().weight(.medium)

    /// Kahraman sayı (geri sayım, zikir sayacı). `size` bir `@ScaledMetric` değeri olmalı.
    public static func hero(size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .serif).monospacedDigit()
    }
}

/// Bölüm başlıkları için küçük, harf aralıklı üst etiket.
struct OverlineText: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased(with: Locale(identifier: "tr_TR")))
            .font(IlhamTypography.overline)
            .tracking(0.8)
            .foregroundStyle(IlhamColor.secondaryText)
    }
}
