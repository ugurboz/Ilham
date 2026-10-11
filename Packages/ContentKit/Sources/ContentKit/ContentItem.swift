import Foundation

public enum ContentKind: String, Codable, Sendable {
    case verse, hadith
}

/// Bundle'daki tek bir ayet veya hadis kaydı.
public struct ContentItem: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: ContentKind
    /// Arapça asıl metin (ayetlerde Diyanet'in Kur'an-ı Kerim metni, hadislerde hadith-api; değiştirilmeden).
    public let arabic: String?
    /// Türkçe meal/çeviri.
    public let turkish: String
    /// Örn. "Bakara 2:286" veya "Buhârî, 13" / "Müslim, 2564".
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

    /// Paketle gelen içerik: "Günün Ayeti" (`Resources/verses.json`) ve "Günün Hadisi" (`Resources/hadiths.json`)
    /// tek kütüphanede birleştirilir. `verses.json` zorunludur; `hadiths.json` yoksa yalnızca ayetler döner.
    /// Dosyalar `data-pipeline/content/build_verses.py` ve `build_hadiths.py` ile üretilir; elle düzenlenmez.
    /// Lisans ve atıf: `Resources/CONTENT_LICENSES.md`.
    public static func bundled() throws -> ContentLibrary {
        try bundled(in: .module)
    }

    static func bundled(in bundle: Bundle) throws -> ContentLibrary {
        guard let versesURL = bundle.url(forResource: "verses", withExtension: "json") else {
            throw ContentLibraryError.missingResource("verses.json")
        }
        let verses = try load(from: versesURL)
        guard let hadithsURL = bundle.url(forResource: "hadiths", withExtension: "json") else {
            return verses
        }
        let hadiths = try load(from: hadithsURL)
        return ContentLibrary(version: max(verses.version, hadiths.version), items: verses.items + hadiths.items)
    }
}

public enum ContentLibraryError: Error, Equatable {
    case missingResource(String)
}

/// "Dualar" bölümü (`Resources/duas.json`, `data-pipeline/content/build_duas.py` ile üretilir; elle düzenlenmez).
public struct DuaLibrary: Codable, Sendable {
    public struct Category: Codable, Sendable, Identifiable {
        public let id: String
        public let title: String
        public let items: [ContentItem]
    }

    public let version: Int
    public let categories: [Category]

    public static func bundled() throws -> DuaLibrary {
        guard let url = Bundle.module.url(forResource: "duas", withExtension: "json") else {
            throw ContentLibraryError.missingResource("duas.json")
        }
        return try JSONDecoder().decode(DuaLibrary.self, from: Data(contentsOf: url))
    }
}
