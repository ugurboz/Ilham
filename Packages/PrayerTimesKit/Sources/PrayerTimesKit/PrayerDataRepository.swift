import CoreKit
import CryptoKit
import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Ağ erişimi soyutlaması (testlerde sahte istemci verilir).
public protocol HTTPClient: Sendable {
    func get(_ url: URL) async throws -> Data
}

public struct URLSessionHTTPClient: HTTPClient {
    public init() {}

    public func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw PrayerDataError.badStatus(status) }
        return data
    }
}

public enum PrayerDataError: Error, Equatable {
    case badStatus(Int)
    case unsupportedSchema(Int)
    case integrityCheckFailed
    case invalidTimetable(String)
}

public enum RefreshOutcome: Sendable, Equatable {
    case updated
    case unchanged
    case maintenance(message: String?)
}

/// UI ve widget'ın göstereceği durum. Tek kaynaktan türetilir ki ikisi hiç ayrışmasın.
public enum PrayerDisplayState: Sendable {
    /// Gösterilecek vakit var. `daysLeft` küçükse "güncellemek için internete bağlanın" uyarısı gösterilebilir.
    case ready(DistrictTimetable, PrayerSchedule, daysLeft: Int)
    /// Kill-switch açık: vakit gösterilmez.
    case maintenance(message: String?)
    /// Veri bitti veya hiç yok.
    case noData
}

/// Vakit verisinin tek kapısı. CDN'den manifest ve ilçe tablosunu indirir, doğrular, App Group'a yazar.
///
/// Okuma fonksiyonları `nonisolated`dır: widget ve UI ağ beklemeden, eşzamanlı olarak yerel önbelleği okur.
public actor PrayerDataRepository {
    // swiftlint:disable:next force_unwrapping
    public static let defaultBaseURL = URL(string: "https://ugurboz.github.io/Ilham/v1/")!
    /// Bundle'daki İstanbul seed verisinin adı (ilk açılış, internet yokken).
    static let seedResource = "seed-9541"

    public nonisolated let store: AppGroupStore
    private let client: any HTTPClient
    private let baseURL: URL

    private struct CachedCatalog: VersionedStorable {
        static let currentSchemaVersion = 1
        static let fileName = "catalog-cache.json"
        let sha256: String
        let catalog: DistrictCatalog
    }

    public init(
        store: AppGroupStore = AppGroupStore(),
        client: any HTTPClient = URLSessionHTTPClient(),
        baseURL: URL = PrayerDataRepository.defaultBaseURL
    ) {
        self.store = store
        self.client = client
        self.baseURL = baseURL
    }

    // MARK: - Yerel okuma

    public nonisolated var selection: DistrictSelection {
        store.load(DistrictSelection.self, from: DistrictSelection.fileName) ?? .fallback
    }

    public nonisolated var cachedTimetable: DistrictTimetable? {
        store.load(DistrictTimetable.self, from: DistrictTimetable.fileName)
    }

    public nonisolated var cachedManifest: DataManifest? {
        store.load(DataManifest.self, from: DataManifest.fileName)
    }

    public nonisolated var cachedCatalog: DistrictCatalog? {
        store.load(CachedCatalog.self, from: CachedCatalog.fileName)?.catalog
    }

    public nonisolated func displayState(at now: Date = Date()) -> PrayerDisplayState {
        if let killSwitch = cachedManifest?.killSwitch, killSwitch.enabled {
            return .maintenance(message: killSwitch.message)
        }
        guard let timetable = cachedTimetable else { return .noData }
        let schedule = PrayerSchedule(timetable: timetable)
        guard schedule.next(after: now) != nil else { return .noData }
        return .ready(timetable, schedule, daysLeft: schedule.remainingDays(after: now))
    }

    // MARK: - Seçim

    /// Yeni ilçenin tablosunu indirip doğrular, ancak başarılı olursa seçimi değiştirir.
    /// Çevrimdışıyken hata fırlatır ve mevcut ilçe/tablo olduğu gibi kalır (kullanıcı vakitsiz kalmaz).
    public func switchDistrict(to newSelection: DistrictSelection) async throws {
        let manifest = try await fetchManifest()
        try store.save(manifest, to: DataManifest.fileName)
        let data = try await client.get(url(manifest.timetablePath(for: newSelection.districtId)))
        let timetable = try Self.decodeTimetable(data, expectedDistrictId: newSelection.districtId)
        try store.save(timetable, to: DistrictTimetable.fileName)
        try store.save(newSelection, to: DistrictSelection.fileName)
        reloadWidgets()
    }

    /// İlçe seçimini ağsız kaydeder; ilçe değiştiyse eski tablo silinir. Mümkünse `switchDistrict(to:)` tercih edin.
    public func select(_ newSelection: DistrictSelection) throws {
        let previous = selection
        try store.save(newSelection, to: DistrictSelection.fileName)
        if previous.districtId != newSelection.districtId, cachedTimetable?.districtId != newSelection.districtId {
            try store.remove(DistrictTimetable.fileName)
            installSeedIfNeeded()
        }
    }

    /// Hiç veri yoksa ve seçili ilçe İstanbul ise bundle'daki seed tabloyu yazar (ilk açılış, çevrimdışı).
    @discardableResult
    public func installSeedIfNeeded() -> Bool {
        guard cachedTimetable == nil,
              selection.districtId == DistrictSelection.istanbulDistrictId,
              let url = Bundle.module.url(forResource: Self.seedResource, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let seed = try? Self.decodeTimetable(data, expectedDistrictId: DistrictSelection.istanbulDistrictId)
        else { return false }
        try? store.save(seed, to: DistrictTimetable.fileName)
        return true
    }

    // MARK: - Ağ

    /// Manifest'i indirir; kill-switch kapalıysa ve veri değiştiyse seçili ilçenin tablosunu günceller.
    public func refresh(force: Bool = false) async throws -> RefreshOutcome {
        let previousManifest = cachedManifest
        let manifest = try await fetchManifest()
        try store.save(manifest, to: DataManifest.fileName)

        if manifest.killSwitch.enabled {
            reloadWidgets()
            return .maintenance(message: manifest.killSwitch.message)
        }

        let districtId = selection.districtId
        let cached = cachedTimetable
        let killSwitchChanged = previousManifest?.killSwitch != manifest.killSwitch
        if !force, cached?.districtId == districtId, previousManifest?.dataVersion == manifest.dataVersion {
            if killSwitchChanged { reloadWidgets() }
            return .unchanged
        }

        let data = try await client.get(url(manifest.timetablePath(for: districtId)))
        let timetable = try Self.decodeTimetable(data, expectedDistrictId: districtId)
        try store.save(timetable, to: DistrictTimetable.fileName)
        reloadWidgets()
        return .updated
    }

    /// İlçe kataloğu. Manifest'teki SHA-256 değişmediyse önbellekten döner.
    public func catalog() async throws -> DistrictCatalog {
        let manifest: DataManifest
        if let cached = cachedManifest { manifest = cached } else { manifest = try await fetchManifest() }
        if let cached = store.load(CachedCatalog.self, from: CachedCatalog.fileName), cached.sha256 == manifest.catalogSha256 {
            return cached.catalog
        }
        let data = try await client.get(url(manifest.catalogPath))
        guard Self.sha256(data) == manifest.catalogSha256 else { throw PrayerDataError.integrityCheckFailed }
        let catalog = try Self.decoder.decode(DistrictCatalog.self, from: data)
        try store.save(CachedCatalog(sha256: manifest.catalogSha256, catalog: catalog), to: CachedCatalog.fileName)
        return catalog
    }

    private func fetchManifest() async throws -> DataManifest {
        let data = try await client.get(url("manifest.json"))
        let manifest = try Self.decoder.decode(DataManifest.self, from: data)
        guard manifest.schemaVersion == DataManifest.currentSchemaVersion else {
            throw PrayerDataError.unsupportedSchema(manifest.schemaVersion)
        }
        return manifest
    }

    private func url(_ path: String) -> URL {
        baseURL.appendingPathComponent(path, isDirectory: false)
    }

    private nonisolated func reloadWidgets() {
        #if canImport(WidgetKit) && !os(macOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    // MARK: - Çözümleme ve doğrulama

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Sunucudan gelen tabloyu çözer ve uygulama tarafında ikinci kez doğrular (sunucu hattına körü körüne güvenilmez).
    static func decodeTimetable(_ data: Data, expectedDistrictId: Int) throws -> DistrictTimetable {
        let timetable = try decoder.decode(DistrictTimetable.self, from: data)
        guard timetable.districtId == expectedDistrictId else {
            throw PrayerDataError.invalidTimetable("ilçe uyuşmuyor: \(timetable.districtId)")
        }
        guard !timetable.days.isEmpty else { throw PrayerDataError.invalidTimetable("gün yok") }
        for day in timetable.days {
            let dates = Prayer.allCases.map { PrayerSchedule.makeDate(day: day, prayer: $0) }
            let parsed = dates.compactMap { $0 }
            guard parsed.count == Prayer.allCases.count else {
                throw PrayerDataError.invalidTimetable("\(day.date): okunamayan saat")
            }
            guard zip(parsed, parsed.dropFirst()).allSatisfy({ $0 < $1 }) else {
                throw PrayerDataError.invalidTimetable("\(day.date): vakit sırası bozuk")
            }
        }
        return timetable
    }
}
