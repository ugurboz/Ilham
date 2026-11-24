import Foundation

/// Arama ve eşleştirme için tek Türkçe harf katlama kuralı (ilçe arama, konum eşleştirme, ayet/hadis ve Kur'an araması).
///
/// Küçük harf (Türkçe kuralıyla: "I" → "ı", "İ" → "i"), ardından "ı" → "i", şapka ve Türkçe harf işaretleri
/// atılır (â → a, ş → s, ğ → g, ç → c, ö → o, ü → u) ve tam genişlikli karakterler sadeleşir.
/// Noktalama ve boşluk korunur; kelimelere bölme kuralı çağırana kalır.
public enum TurkishFolding {
    private static let turkish = Locale(identifier: "tr_TR")
    /// Türkçe yerel ayarla `diacriticInsensitive`, ş/ç/ğ/ö/ü'yü ayrı harf sayıp katlamaz; bu yüzden POSIX.
    private static let posix = Locale(identifier: "en_US_POSIX")

    public static func fold(_ text: String) -> String {
        text.lowercased(with: turkish)
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: posix)
    }
}
