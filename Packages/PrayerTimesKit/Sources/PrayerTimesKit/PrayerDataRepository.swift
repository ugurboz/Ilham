import CoreKit
import CryptoKit
import Foundation
import OSLog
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
    /// CDN, manifest'ten eski bir tablo sundu (yeniden denendi, yine eski).
    case staleTimetable
    /// Manifest alındı ama ilçenin tablosu yayında yok (404): ilçe katalogdan kalkmış olabilir.
    case districtNotPublished(Int)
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
    /// Veri adresi. App/widget Info.plist'inde `IlhamDataBaseURL` varsa o kullanılır (ör. kendi alan adına veya
    /// başka bir CDN'e geçişte kod değişmeden); yoksa GitHub Pages yayını.
    public static let defaultBaseURL: URL = {
        if let value = Bundle.main.object(forInfoDictionaryKey: "IlhamDataBaseURL") as? String,
           let url = URL(string: value.hasSuffix("/") ? value : value + "/"), url.scheme == "https" {
            return url
        }
        return fallbackBaseURL
    }()

    static let fallbackBaseURL = URL(string: "https://ugurboz.github.io/Ilham/v1/")!
    /// Bundle'daki İstanbul seed verisinin adı (ilk açılış, internet yokken).
    static let seedResource = "seed-9541"

    public nonisolated let store: AppGroupStore
    static let logger = Logger(subsystem: "com.ugurboz.ilhamapp", category: "PrayerData")
    private let client: any HTTPClient
    private let baseURL: URL
    /// Kaydedilen veri ya da kill-switch değiştiğinde çağrılır. Uygulama widget'ları yeniler; widget süreci
    /// boş kapanış verir: widget kendi zaman çizelgesini yeniletirse `getTimeline` → `refresh` → yeniden yükleme
    /// döngüsüne girer (kill-switch açıkken yaşanan yenileme fırtınası).
    private let onDataChanged: @Sendable () -> Void

    private struct CachedCatalog: VersionedStorable {
        static let currentSchemaVersion = 1
        static let fileName = "catalog-cache.json"
        let sha256: String
        let catalog: DistrictCatalog
    }

    public init(
        store: AppGroupStore = AppGroupStore(),
        client: any HTTPClient = URLSessionHTTPClient(),
        baseURL: URL = PrayerDataRepository.defaultBaseURL,
        onDataChanged: @escaping @Sendable () -> Void = PrayerDataRepository.reloadAllWidgets
    ) {
        self.store = store
        self.client = client
        self.baseURL = baseURL
        self.onDataChanged = onDataChanged
    }

    // MARK: - Yerel okuma

    public nonisolated var selection: DistrictSelection {
        store.load(DistrictSelection.self, from: DistrictSelection.fileName) ?? .fallback
    }

    /// Seçili ilçenin önbellekteki tablosu.
    public nonisolated var cachedTimetable: DistrictTimetable? {
        timetable(for: selection.districtId)
    }

    /// İlçenin önbellekteki tablosu; taşınmamış eski tek dosya yalnızca aynı ilçeye aitse okunur.
    nonisolated func timetable(for districtId: Int) -> DistrictTimetable? {
        if let table = store.load(DistrictTimetable.self, from: DistrictTimetable.fileName(for: districtId)) { return table }
        guard let legacy = store.load(DistrictTimetable.self, from: DistrictTimetable.legacyFileName),
              legacy.districtId == districtId else { return nil }
        return legacy
    }

    public nonisolated var cachedManifest: DataManifest? {
        store.load(DataManifest.self, from: DataManifest.fileName)
    }

    public nonisolated var cachedCatalog: DistrictCatalog? {
        store.load(CachedCatalog.self, from: CachedCatalog.fileName)?.catalog
    }

    public nonisolated func displayState(at now: Date = Date()) -> PrayerDisplayState {
        if let killSwitch = cachedManifest?.killSwitch, killSwitch.applies(to: selection.districtId, at: now) {
            return .maintenance(message: killSwitch.message)
        }
        // Başka bir süreç (widget/uygulama) seçimi değiştirmiş olabilir: başka ilçenin vakitleri asla gösterilmez.
        guard let timetable = cachedTimetable, timetable.districtId == selection.districtId else { return .noData }
        let schedule = PrayerSchedule(timetable: timetable)
        guard schedule.next(after: now) != nil else { return .noData }
        return .ready(timetable, schedule, daysLeft: schedule.remainingDays(after: now))
    }

    // MARK: - Seçim

    /// Yeni ilçenin tablosunu indirip doğrular, ancak başarılı olursa seçimi değiştirir.
    /// Çevrimdışıyken hata fırlatır ve mevcut ilçe/tablo olduğu gibi kalır (kullanıcı vakitsiz kalmaz).
    /// Ağ işlemleri sıralıdır: arka arkaya seçimlerde en son istenen kazanır.
    public func switchDistrict(to newSelection: DistrictSelection) async throws {
        await acquire()
        defer { release() }
        let manifest = try await fetchManifest()
        let download = try await downloadTimetable(districtId: newSelection.districtId, manifest: manifest)
        // Önce yeni ilçenin dosyası, sonra seçim: okuyan süreç seçimi gördüğünde tablosu hazırdır.
        try store.save(download.timetable, to: DistrictTimetable.fileName(for: newSelection.districtId))
        try store.save(newSelection, to: DistrictSelection.fileName)
        // CDN eski tablo verdiyse ilçe yine değişir (geçerli vakitler var), ama sürüm "işlendi" sayılmaz:
        // bir sonraki yenileme tabloyu yeniden ister.
        try store.save(download.isCurrent ? manifest : manifest.withoutDataVersion(), to: DataManifest.fileName)
        removeTimetables(except: newSelection.districtId)
        onDataChanged()
    }

    /// İlçe seçimini ağsız kaydeder; ilçe değiştiyse diğer ilçelerin tabloları silinir. Mümkünse `switchDistrict(to:)`
    /// tercih edin.
    public func select(_ newSelection: DistrictSelection) throws {
        let previous = selection
        try store.save(newSelection, to: DistrictSelection.fileName)
        if previous.districtId != newSelection.districtId {
            removeTimetables(except: newSelection.districtId)
            installSeedIfNeeded()
        }
    }

    /// Hiç veri yoksa ve seçili ilçe İstanbul ise bundle'daki seed tabloyu yazar (ilk açılış, çevrimdışı).
    @discardableResult
    public func installSeedIfNeeded() -> Bool {
        migrateLegacyTimetableIfNeeded()
        guard cachedTimetable == nil,
              selection.districtId == DistrictSelection.istanbulDistrictId,
              let url = Bundle.module.url(forResource: Self.seedResource, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let seed = try? Self.decodeTimetable(data, expectedDistrictId: DistrictSelection.istanbulDistrictId)
        else { return false }
        return store.saveReporting(seed, to: DistrictTimetable.fileName(for: DistrictSelection.istanbulDistrictId))
    }

    // MARK: - Ağ

    /// Manifest'i indirir; kill-switch kapalıysa ve veri değiştiyse seçili ilçenin tablosunu günceller.
    ///
    /// Manifest yalnızca tablo başarıyla kaydedildikten sonra yazılır; aksi halde yarıda kalan bir indirme
    /// yeni `dataVersion`'ı "zaten güncel" sanıp sonraki yenilemeleri atlatırdı.
    public func refresh(force: Bool = false, now: Date = Date()) async throws -> RefreshOutcome {
        await acquire()
        defer { release() }
        migrateLegacyTimetableIfNeeded()
        let previousManifest = cachedManifest
        let manifest = try await fetchManifest()

        // Kapsamlı kill-switch başka ilçeleri hedefliyorsa bu ilçe normal yenilenir.
        if manifest.killSwitch.applies(to: selection.districtId, at: now) {
            // Tablo indirilmedi: veri sürümü "işlendi" sayılmaz, kill-switch kalkınca yeni veri yine indirilir.
            let unprocessed = previousManifest.map { manifest.keepingDataVersion(of: $0) } ?? manifest.withoutDataVersion()
            try store.save(unprocessed, to: DataManifest.fileName)
            // Her bakım kontrolünde değil, yalnızca kill-switch ya da mesajı değiştiğinde.
            if previousManifest?.killSwitch != manifest.killSwitch { onDataChanged() }
            return .maintenance(message: manifest.killSwitch.message)
        }

        // Dini günler ilçeden bağımsızdır; indirilemezse önbellekteki (ya da tablodan hesaplanan) kullanılır.
        try? await updateReligiousDays(manifest: manifest)

        let districtId = selection.districtId
        let killSwitchChanged = previousManifest?.killSwitch != manifest.killSwitch
        let isCurrent = cachedTimetable?.districtId == districtId && previousManifest?.dataVersion == manifest.dataVersion
        if !force, isCurrent {
            try store.save(manifest, to: DataManifest.fileName) // kontrol zamanını tazeler
            if killSwitchChanged { onDataChanged() }
            return .unchanged
        }

        let timetable: DistrictTimetable
        do {
            let download = try await downloadTimetable(districtId: districtId, manifest: manifest)
            guard download.isCurrent else { throw PrayerDataError.staleTimetable }
            timetable = download.timetable
        } catch {
            // Kill-switch durumu yine de güncel olsun; eski dataVersion korunsun ki sonraki deneme tabloyu tekrar indirsin.
            if killSwitchChanged, let previousManifest {
                store.saveReporting(manifest.keepingDataVersion(of: previousManifest), to: DataManifest.fileName)
                onDataChanged()
            }
            throw error
        }
        // İndirme sürerken başka süreç (uygulama ↔ widget) ilçeyi değiştirdiyse eski ilçenin tablosu yazılmaz.
        guard selection.districtId == districtId else { return .unchanged }
        try store.save(Self.keepingYesterday(timetable, from: self.timetable(for: districtId)),
                       to: DistrictTimetable.fileName(for: districtId))
        try store.save(manifest, to: DataManifest.fileName)
        onDataChanged()
        return .updated
    }

    /// Önbellekteki manifest en son ne zaman sunucuyla doğrulandı (widget'ın kill-switch kontrolü için).
    public nonisolated var manifestCheckedAt: Date? {
        store.loadEntry(DataManifest.self, from: DataManifest.fileName)?.savedAt
    }

    /// Uygulamaya gömülü katalog (`data-pipeline/make_catalog_seed.py`): CDN'e ulaşılamazken de il/ilçe listesi
    /// ve konumdan eşleştirme çalışsın diye. Yalnızca adlar içerir; vakit tablosu yine indirilir.
    public static let bundledCatalog: DistrictCatalog? = {
        guard let url = Bundle.module.url(forResource: "catalog-seed", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(DistrictCatalog.self, from: data)
    }()

    /// İlçe kataloğu: önce CDN (güncel), olmazsa önbellek, o da yoksa uygulamaya gömülü katalog.
    public func catalog() async throws -> DistrictCatalog {
        do {
            return try await remoteCatalog()
        } catch {
            if let cached = cachedCatalog { return cached }
            if let bundled = Self.bundledCatalog { return bundled }
            throw error
        }
    }

    /// Manifest'teki SHA-256 değişmediyse önbellekten döner.
    /// CDN'de manifest ve katalog kısa süre farklı sürümde olabilir; uyuşmazlıkta manifest bir kez yeniden alınır.
    private func remoteCatalog() async throws -> DistrictCatalog {
        let manifest: DataManifest
        if let cached = cachedManifest { manifest = cached } else { manifest = try await fetchManifest() }
        if let cached = store.load(CachedCatalog.self, from: CachedCatalog.fileName), cached.sha256 == manifest.catalogSha256 {
            return cached.catalog
        }
        do {
            return try await downloadCatalog(manifest: manifest)
        } catch PrayerDataError.integrityCheckFailed {
            return try await downloadCatalog(manifest: try await fetchManifest())
        }
    }

    private func downloadCatalog(manifest: DataManifest) async throws -> DistrictCatalog {
        let data = try await client.get(url(manifest.catalogPath))
        guard Self.sha256(data) == manifest.catalogSha256 else { throw PrayerDataError.integrityCheckFailed }
        let catalog = try Self.decoder.decode(DistrictCatalog.self, from: data)
        try store.save(CachedCatalog(sha256: manifest.catalogSha256, catalog: catalog), to: CachedCatalog.fileName)
        return catalog
    }

    /// Önbellekteki dini günler (veri hattının yayınladığı, kontrol edilmiş liste). Hiç indirilmediyse `nil`;
    /// çağıran vakit tablosundaki hicri tarihten hesaplamaya düşer.
    public nonisolated var cachedReligiousDays: [ReligiousDayOccurrence]? {
        store.load(CachedReligiousDays.self, from: CachedReligiousDays.fileName)?.occurrences
    }

    private func updateReligiousDays(manifest: DataManifest) async throws {
        guard let path = manifest.religiousDaysPath, let sha = manifest.religiousDaysSha256 else { return }
        if store.load(CachedReligiousDays.self, from: CachedReligiousDays.fileName)?.sha256 == sha { return }
        let data = try await client.get(url(path))
        guard Self.sha256(data) == sha else { throw PrayerDataError.integrityCheckFailed }
        let document = try Self.decoder.decode(ReligiousDaysDocument.self, from: data)
        guard document.schemaVersion == ReligiousDaysDocument.currentSchemaVersion else {
            throw PrayerDataError.unsupportedSchema(document.schemaVersion)
        }
        let entries = document.days.map { CachedReligiousDays.Entry(date: $0.date, day: $0.day) }
        try store.save(CachedReligiousDays(sha256: sha, days: entries), to: CachedReligiousDays.fileName)
    }

    /// Tabloyu manifest sürümüyle ister (`?v=`): CDN'in eski kopyası atlanır. Gelen tablo yine eskiyse bir kez,
    /// önbelleği kesin atlayan bir anahtarla yeniden denenir. Eski yayınlarda (sürüm alanı yok) tablo güncel sayılır.
    private func downloadTimetable(districtId: Int, manifest: DataManifest) async throws
        -> (timetable: DistrictTimetable, isCurrent: Bool) {
        let path = manifest.timetablePath(for: districtId)
        let data: Data
        do {
            data = try await client.get(url(path, version: manifest.dataVersion))
        } catch PrayerDataError.badStatus(404) {
            throw PrayerDataError.districtNotPublished(districtId)
        }
        var timetable = try Self.decodeTimetable(data, expectedDistrictId: districtId)
        if Self.isStale(timetable, for: manifest) {
            timetable = try Self.decodeTimetable(
                try await client.get(url(path, version: manifest.dataVersion, bust: true)), expectedDistrictId: districtId
            )
        }
        return (timetable, !Self.isStale(timetable, for: manifest))
    }

    static func isStale(_ timetable: DistrictTimetable, for manifest: DataManifest) -> Bool {
        guard let version = timetable.dataVersion, !manifest.dataVersion.isEmpty else { return false }
        return version != manifest.dataVersion
    }

    // MARK: - Sıralama

    // Aktör yeniden girişlidir (await noktalarında başka çağrı araya girer). Ağ işlemlerini sırayla çalıştırmak
    // için basit bir asenkron kilit: refresh ile switchDistrict birbirinin seçim/tablo okumasını bozamaz.
    private var isBusy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    private func acquire() async {
        if isBusy {
            await withCheckedContinuation { waiters.append($0) }
        } else {
            isBusy = true
        }
    }

    private func release() {
        if waiters.isEmpty {
            isBusy = false
        } else {
            waiters.removeFirst().resume()
        }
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

    private func url(_ path: String, version: String, bust: Bool = false) -> URL {
        var components = URLComponents(url: url(path), resolvingAgainstBaseURL: false)
        var items = [URLQueryItem(name: "v", value: version)]
        if bust { items.append(URLQueryItem(name: "r", value: UUID().uuidString)) }
        components?.queryItems = items
        return components?.url ?? url(path)
    }

    /// Uygulama sürecinin varsayılan `onDataChanged` davranışı.
    public static func reloadAllWidgets() {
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

    /// Yeni tablo bugünden başlıyorsa, aynı ilçenin önbellekteki tablosunda bulunan bir önceki gün başa eklenir:
    /// gece yarısından imsaka kadar "şu anki vakit" dünün yatsısıdır (vakit kartındaki ilerleme bununla çizilir).
    static func keepingYesterday(_ new: DistrictTimetable, from cached: DistrictTimetable?) -> DistrictTimetable {
        guard let cached, cached.districtId == new.districtId, let first = new.days.first,
              let firstDate = PrayerSchedule.makeDate(day: first.date, time: "12:00", timeZone: first.timeZone)
        else { return new }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = first.timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: firstDate.addingTimeInterval(-86_400))
        let yesterday = DayCalendar.isoKey(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
        guard let carried = cached.days.first(where: { $0.date == yesterday }) else { return new }
        return DistrictTimetable(districtId: new.districtId, districtName: new.districtName, cityId: new.cityId,
                                 cityName: new.cityName, countryId: new.countryId, source: new.source,
                                 generatedAt: new.generatedAt, days: [carried] + new.days, dataVersion: new.dataVersion)
    }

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

// MARK: - İlçe tablosu dosyaları

extension PrayerDataRepository {
    /// 1.x'in tek tablo dosyasını seçili ilçenin dosyasına taşır (başka ilçeye aitse yalnızca siler).
    public func migrateLegacyTimetableIfNeeded() {
        guard FileManager.default.fileExists(atPath: store.url(for: DistrictTimetable.legacyFileName).path) else { return }
        if let legacy = store.load(DistrictTimetable.self, from: DistrictTimetable.legacyFileName),
           legacy.districtId == selection.districtId,
           store.load(DistrictTimetable.self, from: DistrictTimetable.fileName(for: legacy.districtId)) == nil {
            do {
                try store.save(legacy, to: DistrictTimetable.fileName(for: legacy.districtId))
            } catch {
                Self.logger.error("Eski tablo taşınamadı: \(String(describing: error), privacy: .public)")
                return // eski dosya yerinde kalır, okuma onu kullanmaya devam eder
            }
        }
        removeFile(DistrictTimetable.legacyFileName)
    }

    /// Seçili olmayan ilçelerin tabloları (ve eski tek dosya). Başka süreç sonradan eski bir ilçeyi yazsa bile
    /// okunmaz; bir sonraki ilçe değişiminde temizlenir.
    func removeTimetables(except districtId: Int) {
        let keep = DistrictTimetable.fileName(for: districtId)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: store.directory.path)) ?? []
        for name in names where name != keep && name.hasPrefix("timetable") && name.hasSuffix(".json") {
            removeFile(name)
        }
    }

    func removeFile(_ name: String) {
        do {
            try store.remove(name)
        } catch {
            Self.logger.notice("Silinemedi \(name, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }
}
