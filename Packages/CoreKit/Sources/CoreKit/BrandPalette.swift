/// Marka renkleri (0xRRGGBB) tek yerde: uygulama (`IlhamColor`), widget'lar (`WidgetPalette`) ve paylaşım
/// görselleri aynı değerleri kullanır. CoreKit SwiftUI'ye bağlı değildir; renge çeviri her hedefin kendi `rgb`'sindedir.
public enum BrandPalette {
    /// Açık görünüm vurgusu (deniz yeşili).
    public static let green: UInt32 = 0x1F7A6D
    /// Koyu görünüm vurgusu ve paylaşım görsellerinin başlığı.
    public static let gold: UInt32 = 0xD4B06A
    /// Koyu zeminde açık metin (fildişi).
    public static let ivory: UInt32 = 0xF5F1E6
    /// Açık zemin (krem) ve alt tonu.
    public static let cream: UInt32 = 0xF6F4EF
    public static let creamBottom: UInt32 = 0xEFEBE2
    /// Lacivert palet: zemin ve üst ton.
    public static let navy: UInt32 = 0x0E1A2B
    public static let navyTop: UInt32 = 0x14263F
    public static let navySecondaryText: UInt32 = 0xA9B4C2
    /// Antrasit palet: zemin ve üst ton.
    public static let charcoal: UInt32 = 0x17181B
    public static let charcoalTop: UInt32 = 0x1F2024
    public static let charcoalSecondaryText: UInt32 = 0xA3A7AF

    /// Seçili koyu paletin App Group ayar anahtarı (uygulama yazar, widget okur).
    public static let darkPaletteDefaultsKey = "ilham.darkPalette"
}
