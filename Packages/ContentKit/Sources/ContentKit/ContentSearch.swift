import Foundation

/// Ayet ve hadislerde arama: Türkçe metin, kaynak ("Bakara 2:152", "Buhârî, 13") ve Arapça.
///
/// Türkçe: büyük/küçük harf ve şapka duyarsız ("namaz" → "Namâz"; "i/ı" ayrımı yok sayılır).
/// Arapça: harekeler, Kur'an işaretleri ve tatvil yok sayılır; elif/yâ/hâ biçimleri birleştirilir.
public enum ContentSearch {
    /// Tek seferlik arama. Sık aranan liste için `ContentSearchIndex` kullanın (metinler bir kez sadeleştirilir).
    public static func search(_ query: String, in items: [ContentItem], limit: Int = 100) -> [ContentItem] {
        ContentSearchIndex(items: items).search(query, limit: limit)
    }

    static func normalizedLatin(_ text: String) -> String {
        text.lowercased(with: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func normalizedArabic(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x064B...0x065F, 0x0670, 0x06D6...0x06ED, 0x0640: continue // hareke, Kur'an işaretleri, tatvil
            case 0x0622, 0x0623, 0x0625, 0x0671: scalars.append("\u{0627}") // آ أ إ ٱ → ا
            case 0x0649: scalars.append("\u{064A}") // ى → ي
            case 0x0629: scalars.append("\u{0647}") // ة → ه
            case 0x0600...0x06FF: scalars.append(scalar)
            default: if CharacterSet.whitespaces.contains(scalar) { scalars.append(" ") }
            }
        }
        return String(scalars).split(separator: " ").joined(separator: " ")
    }
}

/// Önceden sadeleştirilmiş arama dizini: her tuşta ~870 kaydın Türkçe ve Arapça metni yeniden işlenmez.
/// Değer tipidir; kayıt listesi değişince yeniden kurulur.
public struct ContentSearchIndex: Sendable {
    private struct Entry: Sendable {
        let item: ContentItem
        let latin: String
        let arabic: String?
    }

    private let entries: [Entry]

    public init(items: [ContentItem]) {
        entries = items.map { item in
            Entry(item: item,
                  latin: ContentSearch.normalizedLatin(item.turkish + " " + item.reference),
                  arabic: item.arabic.map(ContentSearch.normalizedArabic))
        }
    }

    public var count: Int { entries.count }

    public func search(_ query: String, limit: Int = 100) -> [ContentItem] {
        let terms = ContentSearch.normalizedLatin(query).split(separator: " ").map(String.init)
        let arabicQuery = ContentSearch.normalizedArabic(query)
        guard !terms.isEmpty || !arabicQuery.isEmpty else { return [] }
        let isArabic = query.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
        var results: [ContentItem] = []
        for entry in entries {
            let matches: Bool
            if isArabic {
                guard !arabicQuery.isEmpty, let arabic = entry.arabic else { continue }
                matches = arabic.contains(arabicQuery)
            } else {
                matches = terms.allSatisfy { entry.latin.contains($0) }
            }
            if matches {
                results.append(entry.item)
                if results.count == limit { break }
            }
        }
        return results
    }
}
