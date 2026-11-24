import Foundation

/// Esmâ-i Hüsnâ: Allah'ın 99 ismi, Din İşleri Yüksek Kurulu'nun metniyle (Tirmizî, De‘avât, 83 rivayeti).
/// Kaynak ve alınma tarihi `esma.json` içinde; metin değiştirilmeden kullanılır.
public struct EsmaulHusna: Decodable, Sendable {
    public struct Name: Decodable, Sendable, Identifiable, Hashable {
        public let number: Int
        /// Türkçe okunuş, ör. "er-Rahmân".
        public let name: String
        public let arabic: String
        public let meaning: String
        public var id: Int { number }
    }

    public let version: Int
    public let source: String
    public let sourceURL: URL
    public let notice: String
    public let names: [Name]

    public static func bundled() throws -> EsmaulHusna {
        guard let url = Bundle.module.url(forResource: "esma", withExtension: "json") else {
            throw ContentLibraryError.missingResource("esma.json")
        }
        return try JSONDecoder().decode(EsmaulHusna.self, from: Data(contentsOf: url))
    }

    /// Okunuşta ve anlamda Türkçe harf/şapka duyarsız arama.
    public func search(_ query: String) -> [Name] {
        let terms = Self.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return names }
        return names.filter { name in
            let haystack = Self.fold("\(name.name) \(name.meaning) \(name.number)")
            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    static func fold(_ text: String) -> String {
        text.lowercased(with: Locale(identifier: "tr_TR"))
            .folding(options: [.diacriticInsensitive], locale: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "ı", with: "i")
            .replacingOccurrences(of: "’", with: "")
            .replacingOccurrences(of: "'", with: "")
    }
}
