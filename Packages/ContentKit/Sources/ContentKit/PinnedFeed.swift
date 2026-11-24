import CoreKit
import Foundation

/// Yönetici panelinden yayınlanan, belirli bir zaman aralığına sabitlenmiş mesaj: bir ayet, bir hadis ya da
/// serbest bir mesaj (ör. bir afetten sonra taziye ve ilgili ayet).
///
/// Sunucudaki `feed/v1/pinned.json` dosyasının bir öğesi. Uygulama tabloları sorgulamaz; yalnızca bu statik
/// dosyayı okur. Alan adları sunucu sözleşmesidir (`docs/pinned-feed.md`); değiştirmek şema sürümü gerektirir.
public struct PinnedMessage: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case verse, hadith, message
    }

    /// Widget'ta görünme biçimi (panelde seçilir).
    public enum WidgetMode: String, Codable, Sendable {
        /// Widget'ta hiç görünmez.
        case none
        /// Mesajın tüm yayın aralığı boyunca (`startsAt`…`endsAt`).
        case window
        /// `startsAt`…`widgetUntil` arasında (mesaj uygulamada daha uzun kalabilir).
        case until
    }

    public struct Surfaces: Codable, Hashable, Sendable {
        public let app: Bool
        public let widget: WidgetMode
        public let widgetUntil: Date?
        public let watch: Bool
        public let push: Bool

        public init(app: Bool = true, widget: WidgetMode = .none, widgetUntil: Date? = nil, watch: Bool = false,
                    push: Bool = false) {
            self.app = app
            self.widget = widget
            self.widgetUntil = widgetUntil
            self.watch = watch
            self.push = push
        }
    }

    public let id: String
    /// Her düzenlemede artar; aynı kimliğin yeni sürümü eskisinin yerine geçer.
    public let revision: Int
    public let kind: Kind
    public let title: String?
    public let body: String
    public let arabic: String?
    /// Ör. "Bakara 2:155" ya da "Buhârî, Cihâd 30".
    public let reference: String?
    /// Ör. "Diyanet İşleri Başkanlığı Kur'an Meali".
    public let attribution: String?
    public let startsAt: Date
    public let endsAt: Date
    /// Aynı anda birden fazla mesaj varsa büyük olan gösterilir.
    public let priority: Int
    public let surfaces: Surfaces

    public init(id: String, revision: Int = 1, kind: Kind, title: String? = nil, body: String, arabic: String? = nil,
                reference: String? = nil, attribution: String? = nil, startsAt: Date, endsAt: Date, priority: Int = 0,
                surfaces: Surfaces) {
        self.id = id
        self.revision = revision
        self.kind = kind
        self.title = title
        self.body = body
        self.arabic = arabic
        self.reference = reference
        self.attribution = attribution
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.priority = priority
        self.surfaces = surfaces
    }

    // MARK: - Doğrulama

    public static let maxTitleLength = 80
    public static let maxBodyLength = 600
    public static let maxArabicLength = 1_000
    public static let maxReferenceLength = 120

    /// Sunucu hattına körü körüne güvenilmez: biçimi bozuk öğe gösterilmez (feed'in geri kalanı kullanılır).
    public var isValid: Bool {
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, revision >= 1, !trimmedBody.isEmpty, body.count <= Self.maxBodyLength,
              (title?.count ?? 0) <= Self.maxTitleLength, (arabic?.count ?? 0) <= Self.maxArabicLength,
              (reference?.count ?? 0) <= Self.maxReferenceLength, (attribution?.count ?? 0) <= Self.maxReferenceLength,
              endsAt > startsAt
        else { return false }
        if surfaces.widget == .until {
            guard let until = surfaces.widgetUntil, until > startsAt else { return false }
        }
        return true
    }

    // MARK: - Görünürlük

    /// Bu yüzeyde, bu anda görünür mü.
    public func isVisible(on surface: PinnedSurface, at date: Date) -> Bool {
        guard date >= startsAt else { return false }
        switch surface {
        case .app:
            return surfaces.app && date < endsAt
        case .watch:
            return surfaces.watch && date < endsAt
        case .widget:
            switch surfaces.widget {
            case .none: return false
            case .window: return date < endsAt
            case .until: return date < min(surfaces.widgetUntil ?? endsAt, endsAt)
            }
        }
    }

    /// Bu yüzeyde görünürlüğün değiştiği anlar (widget zaman çizelgesi sınırları için).
    func visibilityBoundaries(on surface: PinnedSurface) -> [Date] {
        switch surface {
        case .widget where surfaces.widget == .until:
            return [startsAt, min(surfaces.widgetUntil ?? endsAt, endsAt)]
        default:
            return [startsAt, endsAt]
        }
    }
}

public enum PinnedSurface: String, Sendable, CaseIterable {
    case app, widget, watch
}

/// `pinned.json` belgesi.
public struct PinnedFeed: Codable, Hashable, Sendable {
    public static let currentSchemaVersion = 1
    /// Feed'de tutulan en fazla öğe (sunucu da sınırlar; fazlası yok sayılır).
    public static let maxItems = 10

    public let schemaVersion: Int
    public let generatedAt: Date
    public let items: [PinnedMessage]

    public init(schemaVersion: Int = Self.currentSchemaVersion, generatedAt: Date, items: [PinnedMessage]) {
        self.schemaVersion = schemaVersion
        self.generatedAt = generatedAt
        self.items = items
    }

    public static let empty = PinnedFeed(generatedAt: Date(timeIntervalSince1970: 0), items: [])

    /// Bu yüzeyde şu an gösterilecek mesaj: önce öncelik, sonra en yeni başlangıç, sonra kimlik (kararlı sıra).
    public func active(on surface: PinnedSurface, at date: Date) -> PinnedMessage? {
        items.filter { $0.isVisible(on: surface, at: date) }
            .max { lhs, rhs in
                if lhs.priority != rhs.priority { return lhs.priority < rhs.priority }
                if lhs.startsAt != rhs.startsAt { return lhs.startsAt < rhs.startsAt }
                return lhs.id > rhs.id
            }
    }

    /// `date`'ten sonra bu yüzeyde görünürlüğün değiştiği anlar, sıralı (widget, ağa çıkmadan zamanında değişsin).
    public func boundaries(on surface: PinnedSurface, after date: Date) -> [Date] {
        Set(items.flatMap { $0.visibilityBoundaries(on: surface) }).filter { $0 > date }.sorted()
    }

    /// Ham veriden doğrulanmış feed: bilinmeyen şema reddedilir, bozuk öğeler atılır, aynı kimlikten en yüksek
    /// revizyon kalır, en fazla `maxItems`.
    public static func decode(_ data: Data) throws -> PinnedFeed {
        let raw = try decoder.decode(RawFeed.self, from: data)
        guard raw.schemaVersion == currentSchemaVersion else { throw PinnedFeedError.unsupportedSchema(raw.schemaVersion) }
        var newest: [String: PinnedMessage] = [:]
        for case let item? in raw.items.map(\.value) where item.isValid {
            if let existing = newest[item.id], existing.revision >= item.revision { continue }
            newest[item.id] = item
        }
        let items = newest.values.sorted { ($0.startsAt, $0.id) < ($1.startsAt, $1.id) }.prefix(maxItems)
        return PinnedFeed(generatedAt: raw.generatedAt, items: Array(items))
    }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    /// Tek bir öğe çözülemezse (bilinmeyen tür vb.) feed'in tamamı düşmesin diye öğe öğe çözülür.
    private struct RawFeed: Decodable {
        let schemaVersion: Int
        let generatedAt: Date
        let items: [Lenient]
    }

    private struct Lenient: Decodable {
        let value: PinnedMessage?
        init(from decoder: Decoder) throws {
            value = try? PinnedMessage(from: decoder)
        }
    }
}

public enum PinnedFeedError: Error, Equatable {
    case unsupportedSchema(Int)
    case badStatus(Int)
}

/// Önbellekteki feed ve koşullu istek için ETag. App Group'ta tutulur (uygulama, widget ve saat eşitlemesi okur).
public struct PinnedFeedCache: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "pinned-feed.json"

    public let feed: PinnedFeed
    public let etag: String?
    public let checkedAt: Date

    public init(feed: PinnedFeed, etag: String?, checkedAt: Date) {
        self.feed = feed
        self.etag = etag
        self.checkedAt = checkedAt
    }
}

extension PinnedMessage {
    /// Kartlarda ve widget'larda ayet/hadis görünümü yeniden kullanılır (Arapça, metin, kaynak).
    public var contentItem: ContentItem {
        // Arapça metni olan mesaj (ör. taziye + ayet) ayet görünümüyle çizilir ki Arapça da gösterilsin.
        ContentItem(id: "pinned-\(id)", kind: kind == .verse || arabic != nil ? .verse : .hadith, arabic: arabic, turkish: body,
                    reference: reference ?? "", attribution: attribution ?? "")
    }

    /// Kartın üst etiketi: panelde başlık girildiyse o, yoksa türe göre.
    public var label: String {
        if let title, !title.isEmpty { return title }
        switch kind {
        case .verse: return "Günün Ayeti"
        case .hadith: return "Günün Hadisi"
        case .message: return "Günün Mesajı"
        }
    }
}
