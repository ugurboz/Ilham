import Foundation

/// Diyanet İşleri Başkanlığı Kur'an-ı Kerim Meâli ve Arapça metni (114 sure, 6236 ayet). Birkaç ayetin tek cümlede
/// verildiği yerler meâldeki gibi birlikte tutulur ("2–4"); Arapça metin aynı bloğun ayetlerini sırayla taşır.
/// Dipnotlar doğrulanana kadar pakete alınmaz (build_quran_bundle.py).
public struct QuranMeal: Decodable, Sendable {
    public struct Verse: Decodable, Sendable, Hashable, Identifiable {
        public let from: Int
        public let to: Int
        public let text: String
        /// Bloktaki ayetlerin Arapçası (Diyanet'in Kur'an-ı Kerim metni), `from`'dan `to`'ya sırayla.
        public let arabic: [String]?

        public var id: Int { from }

        /// Arapça metin, her ayetin sonunda ayet numarasıyla (﴿n﴾); Diyanet mushaf yazı tipiyle gösterilir.
        /// Başa görünmez sağdan-sola işareti (RLM) konur: besmele ligatürü (﷽) yön belirlemediği için Fatiha 1'de
        /// satır soldan sağa dizilip ayet numarası ters görünüyordu.
        public var arabicText: String? {
            guard let arabic, !arabic.isEmpty else { return nil }
            return "\u{200F}" + arabic.enumerated().map { "\($0.element) \u{FD3F}\(from + $0.offset)\u{FD3E}" }
                .joined(separator: " ")
        }
        public var label: String { from == to ? "\(from)" : "\(from)–\(to)" }
        public func contains(_ verse: Int) -> Bool { (from...to).contains(verse) }
    }

    public struct Surah: Decodable, Sendable, Hashable, Identifiable {
        public let number: Int
        public let name: String
        public let verseCount: Int
        public let verses: [Verse]

        public var id: Int { number }

        /// Verilen ayeti içeren meal bloğu.
        public func block(containing verse: Int) -> Verse? { verses.first { $0.contains(verse) } }
    }

    public struct SearchResult: Sendable, Hashable, Identifiable {
        public let surah: Int
        public let surahName: String
        public let verse: Verse
        public var id: String { "\(surah):\(verse.from)" }
    }

    public let version: Int
    public let source: String
    /// Arapça metnin kaynağı; eski paketlerde yoktur.
    public let arabicSource: String?
    public let surahs: [Surah]
    /// Arama için önceden sadeleştirilmiş metinler (her tuşta 6236 ayeti yeniden işlememek için).
    private let foldedTexts: [[String]]

    private enum CodingKeys: String, CodingKey { case version, source, arabicSource, surahs }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        source = try container.decode(String.self, forKey: .source)
        arabicSource = try container.decodeIfPresent(String.self, forKey: .arabicSource)
        surahs = try container.decode([Surah].self, forKey: .surahs)
        foldedTexts = surahs.map { $0.verses.map { Self.fold($0.text) } }
    }

    public static func bundled() throws -> QuranMeal {
        guard let url = Bundle.module.url(forResource: "quran", withExtension: "json") else {
            throw ContentLibraryError.missingResource("quran.json")
        }
        return try JSONDecoder().decode(QuranMeal.self, from: Data(contentsOf: url))
    }

    public func surah(_ number: Int) -> Surah? {
        surahs.indices.contains(number - 1) ? surahs[number - 1] : nil
    }

    /// Büyük/küçük harf, şapka (â, î, û) ve Türkçe karakter (ş/s, ı/i…) farkı gözetmeden meal metninde arar.
    public func search(_ query: String, limit: Int = 50) -> [SearchResult] {
        let needle = Self.fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard needle.count >= 3 else { return [] }
        var results: [SearchResult] = []
        for (surah, texts) in zip(surahs, foldedTexts) {
            for (verse, text) in zip(surah.verses, texts) where text.contains(needle) {
                results.append(SearchResult(surah: surah.number, surahName: surah.name, verse: verse))
                if results.count == limit { return results }
            }
        }
        return results
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "ı", with: "i")
    }
}
