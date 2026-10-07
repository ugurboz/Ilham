import Foundation

public enum ContentKind: String, Codable, Sendable {
    case verse, hadith
}

/// Bundle'daki tek bir ayet veya hadis kaydı.
public struct ContentItem: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: ContentKind
    /// Arapça asıl metin (ayetlerde Tanzil, değiştirilmeden).
    public let arabic: String?
    /// Türkçe meal/çeviri.
    public let turkish: String
    /// Örn. "Bakara 2:286" veya "Buhârî, Îmân 1".
    public let reference: String
    /// Meal/çeviri kaynağı ve lisans atfı.
    public let attribution: String

    public init(id: String, kind: ContentKind, arabic: String?, turkish: String, reference: String, attribution: String) {
        self.id = id
        self.kind = kind
        self.arabic = arabic
        self.turkish = turkish
        self.reference = reference
        self.attribution = attribution
    }
}

/// Bundle'daki içerik dosyasının kök yapısı.
public struct ContentLibrary: Codable, Sendable {
    public let version: Int
    public let items: [ContentItem]

    public init(version: Int, items: [ContentItem]) {
        self.version = version
        self.items = items
    }

    public func items(of kind: ContentKind) -> [ContentItem] {
        items.filter { $0.kind == kind }
    }

    public static func load(from url: URL) throws -> ContentLibrary {
        try JSONDecoder().decode(ContentLibrary.self, from: Data(contentsOf: url))
    }

    /// Paketle gelen "Günün Ayeti" verisi (`Resources/verses.json`).
    /// Dosya `data-pipeline/content/build_verses.py` ile üretilir; elle düzenlenmez.
    /// Lisans ve atıf: `Resources/CONTENT_LICENSES.md`.
    public static func bundled() throws -> ContentLibrary {
        guard let url = Bundle.module.url(forResource: "verses", withExtension: "json") else {
            throw ContentLibraryError.missingResource("verses.json")
        }
        return try load(from: url)
    }
}

public enum ContentLibraryError: Error, Equatable {
    case missingResource(String)
}
