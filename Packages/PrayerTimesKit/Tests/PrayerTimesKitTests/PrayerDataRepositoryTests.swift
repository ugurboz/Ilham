import CoreKit
import CryptoKit
import Foundation
@testable import PrayerTimesKit
import Testing

/// Yol → yanıt eşlemeli sahte istemci; istenen yolları kaydeder.
private final class FakeClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: Data]
    private(set) var requested: [String] = []
    private var gates: [String: [CheckedContinuation<Void, Never>]] = [:]
    private var gated: Set<String> = []

    init(_ responses: [String: Data]) { self.responses = responses }

    func set(_ path: String, _ data: Data) {
        lock.withLock { responses[path] = data }
    }

    /// Bu yola gelen istekler `open(_:)` çağrılana kadar bekler (yarış testleri için).
    func hold(_ path: String) {
        lock.withLock { _ = gated.insert(path) }
    }

    func open(_ path: String) {
        let waiting = lock.withLock { () -> [CheckedContinuation<Void, Never>] in
            gated.remove(path)
            return gates.removeValue(forKey: path) ?? []
        }
        waiting.forEach { $0.resume() }
    }

    func waitingCount(_ path: String) -> Int {
        lock.withLock { gates[path]?.count ?? 0 }
    }

    func get(_ url: URL) async throws -> Data {
        let path = url.lastPathComponent
        if lock.withLock({ gated.contains(path) }) {
            await withCheckedContinuation { continuation in
                lock.withLock { gates[path, default: []].append(continuation) }
            }
        }
        return try lock.withLock {
            requested.append(url.lastPathComponent)
            guard let data = responses[url.lastPathComponent] else { throw PrayerDataError.badStatus(404) }
            return data
        }
    }
}

private func makeStore() -> AppGroupStore {
    AppGroupStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
}

private func json(_ text: String) -> Data { Data(text.utf8) }

private func manifest(version: String = "v1", killSwitch: Bool = false, catalogSha: String = "x") -> Data {
    json("""
    {"schemaVersion":1,"dataVersion":"\(version)","generatedAt":"2026-10-07T01:00:00Z",
     "killSwitch":{"enabled":\(killSwitch),"message":\(killSwitch ? "\"Bakımdayız\"" : "null")},
     "defaultDistrictId":9541,"catalogPath":"districts.json","catalogSha256":"\(catalogSha)",
     "timetablePathTemplate":"times/{id}.json"}
    """)
}

private func timetable(id: Int = 9541, ogle: String = "12:58") -> Data {
    json("""
    {"schemaVersion":1,"districtId":\(id),"districtName":"İSTANBUL","cityId":539,"cityName":"İSTANBUL","countryId":2,
     "source":"test","generatedAt":"2026-10-07T01:00:00Z","days":[
      {"date":"2099-10-07","utcOffsetMinutes":180,"imsak":"05:35","gunes":"07:00","ogle":"\(ogle)","ikindi":"16:09",
       "aksam":"18:45","yatsi":"20:04"}]}
    """)
}

private let catalogData = json("""
{"schemaVersion":1,"generatedAt":"2026-10-07T01:00:00Z",
 "countries":[{"id":2,"name":"TÜRKİYE","nameEn":"TURKIYE","isoCode":"TR"}],
 "districts":[
  {"id":9541,"name":"İSTANBUL","nameEn":"ISTANBUL","cityId":539,"city":"İSTANBUL","cityEn":"ISTANBUL","countryId":2},
  {"id":9551,"name":"KADIKÖY","nameEn":"KADIKOY","cityId":539,"city":"İSTANBUL","cityEn":"ISTANBUL","countryId":2},
  {"id":9206,"name":"ANKARA","nameEn":"ANKARA","cityId":506,"city":"ANKARA","cityEn":"ANKARA","countryId":2},
  {"id":9221,"name":"ÇANKAYA","nameEn":"CANKAYA","cityId":506,"city":"ANKARA","cityEn":"ANKARA","countryId":2}]}
""")

private func sha(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

@Test func refreshDownloadsAndCachesTimetable() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    #expect(try await repo.refresh() == .updated)
    #expect(repo.cachedTimetable?.districtId == 9541)
    guard case .ready = repo.displayState() else { Issue.record("hazır olmalı"); return }
}

@Test func unchangedDataVersionSkipsDownload() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    #expect(try await repo.refresh() == .unchanged)
    #expect(client.requested.filter { $0 == "9541.json" }.count == 1)
}

@Test func killSwitchHidesTimesButKeepsCache() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    client.set("manifest.json", manifest(version: "v2", killSwitch: true))
    #expect(try await repo.refresh() == .maintenance(message: "Bakımdayız"))
    guard case .maintenance("Bakımdayız") = repo.displayState() else { Issue.record("bakım modu bekleniyordu"); return }
    #expect(repo.cachedTimetable != nil) // kill-switch kapanınca hemen geri dönülebilsin
}

@Test func corruptTimetableNeverOverwritesCache() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    client.set("manifest.json", manifest(version: "v2"))
    client.set("9541.json", timetable(ogle: "04:00")) // sıra bozuk
    await #expect(throws: PrayerDataError.self) { try await repo.refresh() }
    #expect(repo.cachedTimetable?.days.first?.ogle == "12:58")
}

@Test func wrongDistrictPayloadIsRejected() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable(id: 1234)])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    await #expect(throws: PrayerDataError.self) { try await repo.refresh() }
}

@Test func catalogIsVerifiedBySha() async throws {
    let good = FakeClient(["manifest.json": manifest(catalogSha: sha(catalogData)), "districts.json": catalogData])
    #expect(try await PrayerDataRepository(store: makeStore(), client: good).catalog().districts.count == 4)

    // Bütünlüğü bozuk uzak katalog asla kullanılmaz; uygulamaya gömülü kataloğa düşülür.
    let bad = FakeClient(["manifest.json": manifest(catalogSha: "deadbeef"), "districts.json": catalogData])
    let fallback = try await PrayerDataRepository(store: makeStore(), client: bad).catalog()
    #expect(fallback == PrayerDataRepository.bundledCatalog)
}

@Test func firstLaunchUsesBundledIstanbulSeed() async throws {
    let repo = PrayerDataRepository(store: makeStore(), client: FakeClient([:]))
    #expect(repo.selection == .fallback)
    #expect(await repo.installSeedIfNeeded())
    #expect(repo.cachedTimetable?.districtId == DistrictSelection.istanbulDistrictId)
}

@Test func changingDistrictDropsOldTimetable() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable(), "9551.json": timetable(id: 9551)])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    try await repo.select(DistrictSelection(districtId: 9551, origin: .manual))
    #expect(repo.cachedTimetable == nil)
    _ = try await repo.refresh()
    #expect(repo.cachedTimetable?.districtId == 9551)
}

@Test func switchDistrictKeepsOldDataWhenOffline() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    await #expect(throws: PrayerDataError.self) {
        try await repo.switchDistrict(to: DistrictSelection(districtId: 9551, origin: .manual))
    }
    #expect(repo.selection.districtId == 9541)
    #expect(repo.cachedTimetable?.districtId == 9541)

    client.set("9551.json", timetable(id: 9551))
    try await repo.switchDistrict(to: DistrictSelection(districtId: 9551, origin: .manual))
    #expect(repo.selection.districtId == 9551)
    #expect(repo.cachedTimetable?.districtId == 9551)
}

// MARK: - Katalog

private func catalog() throws -> DistrictCatalog {
    try PrayerDataRepository.decoder.decode(DistrictCatalog.self, from: catalogData)
}

@Test func searchIgnoresTurkishCharacters() throws {
    #expect(try catalog().search("kadikoy").first?.id == 9551)
    #expect(try catalog().search("ÇANKAYA").first?.id == 9221)
    #expect(try catalog().search("ankara").first?.id == 9206) // tam ilçe adı üstte
}

@Test func matchesPlacemarkToDistrict() throws {
    let place = PlaceNames(isoCountryCode: "TR", administrativeArea: "İstanbul", subAdministrativeArea: "Kadıköy")
    #expect(try catalog().match(place)?.id == 9551)
}

@Test func unknownDistrictFallsBackToCityCenter() throws {
    let place = PlaceNames(isoCountryCode: "TR", administrativeArea: "Ankara", subAdministrativeArea: "Etimesgut")
    #expect(try catalog().match(place)?.id == 9206)
}

@Test func unsupportedCountryDoesNotMatch() throws {
    #expect(try catalog().match(PlaceNames(isoCountryCode: "DE", administrativeArea: "Berlin")) == nil)
}

@Test func displayNameUsesTurkishCasing() throws {
    #expect(try catalog().district(id: 9551)?.displayName == "Kadıköy")
    #expect(try catalog().district(id: 9541)?.displayCity == "İstanbul")
}

@Test func foreignNamesAreNotTurkishCased() {
    let berlin = DistrictCatalog.District(
        id: 1, name: "BERLIN", nameEn: "BERLIN", cityId: 852, city: "BERLIN", cityEn: "BERLIN", countryId: 13
    )
    #expect(berlin.displayName == "Berlin")
}

// MARK: - İnceleme bulguları (regresyon)

@Test func failedTimetableDownloadIsRetriedOnNextRefresh() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    client.set("manifest.json", manifest(version: "v2"))
    client.set("9541.json", Data("bozuk".utf8))
    await #expect(throws: (any Error).self) { try await repo.refresh() }
    #expect(repo.cachedManifest?.dataVersion == "v1") // yeni sürüm "işlendi" sayılmamalı
    client.set("9541.json", timetable(ogle: "12:59"))
    #expect(try await repo.refresh() == .updated)
    #expect(repo.cachedTimetable?.days.first?.ogle == "12:59")
}

@Test func killSwitchLiftIsSeenEvenIfTimetableFails() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    client.set("manifest.json", manifest(version: "v2", killSwitch: true))
    _ = try await repo.refresh()
    client.set("manifest.json", manifest(version: "v3"))
    client.set("9541.json", Data("bozuk".utf8))
    await #expect(throws: (any Error).self) { try await repo.refresh() }
    guard case .ready = repo.displayState() else { Issue.record("bakım kalkmış olmalı"); return }
    #expect(repo.cachedManifest?.dataVersion == "v1")
}

@Test func refreshRacingDistrictSwitchNeverShowsWrongDistrict() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable(), "9551.json": timetable(id: 9551)])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    client.hold("9541.json")
    let refresh = Task { try await repo.refresh() }
    while client.waitingCount("9541.json") == 0 { await Task.yield() }
    let switching = Task { try await repo.switchDistrict(to: DistrictSelection(districtId: 9551, origin: .location)) }
    client.open("9541.json")
    _ = try await refresh.value
    try await switching.value
    #expect(repo.selection.districtId == 9551)
    #expect(repo.cachedTimetable?.districtId == 9551)
}

@Test func lastRequestedDistrictWins() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9551.json": timetable(id: 9551), "9206.json": timetable(id: 9206)])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    client.hold("9551.json")
    let first = Task { try await repo.switchDistrict(to: DistrictSelection(districtId: 9551, origin: .manual)) }
    while client.waitingCount("9551.json") == 0 { await Task.yield() }
    let second = Task { try await repo.switchDistrict(to: DistrictSelection(districtId: 9206, origin: .manual)) }
    client.open("9551.json")
    try await first.value
    try await second.value
    #expect(repo.selection.districtId == 9206)
    #expect(repo.cachedTimetable?.districtId == 9206)
}

@Test func mismatchedTimetableIsNeverDisplayed() async throws {
    let store = makeStore()
    let repo = PrayerDataRepository(store: store, client: FakeClient(["manifest.json": manifest(), "9541.json": timetable()]))
    _ = try await repo.refresh()
    try store.save(DistrictSelection(districtId: 9551, origin: .manual), to: DistrictSelection.fileName) // başka süreç değiştirdi
    guard case .noData = repo.displayState() else { Issue.record("başka ilçenin vakti gösterilmemeli"); return }
}

@Test func catalogShaMismatchRefetchesManifestOnce() async throws {
    let client = FakeClient(["manifest.json": manifest(catalogSha: "eski"), "districts.json": catalogData])
    let store = makeStore()
    let repo = PrayerDataRepository(store: store, client: client)
    // Önbellekte eski manifest; CDN'de yeni katalog + yeni manifest.
    let stale = try PrayerDataRepository.decoder.decode(DataManifest.self, from: manifest(catalogSha: "eski"))
    try store.save(stale, to: DataManifest.fileName)
    client.set("manifest.json", manifest(catalogSha: sha(catalogData)))
    #expect(try await repo.catalog().districts.count == 4)
}

@Test func manifestCheckTimeIsRecorded() async throws {
    let repo = PrayerDataRepository(store: makeStore(), client: FakeClient(["manifest.json": manifest(), "9541.json": timetable()]))
    #expect(repo.manifestCheckedAt == nil)
    _ = try await repo.refresh()
    #expect(abs(repo.manifestCheckedAt?.timeIntervalSinceNow ?? 999) < 5)
}

@Test func bundledSeedStillCoversEnoughDays() throws {
    // Bu test başarısız olursa: `python3 data-pipeline/make_seed.py` ile seed'i yenileyin (yayından önce).
    let url = try #require(Bundle.module.url(forResource: "seed-9541", withExtension: "json"))
    let seed = try PrayerDataRepository.decodeTimetable(Data(contentsOf: url), expectedDistrictId: 9541)
    let daysLeft = PrayerSchedule(timetable: seed).remainingDays(after: Date())
    #expect(daysLeft >= 21, "İstanbul seed'i yalnızca \(daysLeft) gün kapsıyor")
}

@Test func offlineCatalogFallsBackToBundledSeed() async throws {
    let repo = PrayerDataRepository(store: makeStore(), client: FakeClient([:]))
    let catalog = try await repo.catalog()
    #expect(catalog.districts.count > 800)
    #expect(catalog.district(id: DistrictSelection.istanbulDistrictId)?.displayName == "İstanbul")
    // Diyanet merkez ilçeleri şehir adıyla toplar: Kadıköy → İstanbul merkez; ayrı ilçeler kendi adıyla.
    let kadikoy = PlaceNames(isoCountryCode: "TR", administrativeArea: "İstanbul", subAdministrativeArea: "Kadıköy")
    #expect(catalog.match(kadikoy)?.id == DistrictSelection.istanbulDistrictId)
    let pendik = PlaceNames(isoCountryCode: "TR", administrativeArea: "İstanbul", subAdministrativeArea: "Pendik")
    #expect(catalog.match(pendik)?.displayName == "Pendik")
    let arnavutkoy = PlaceNames(isoCountryCode: "TR", administrativeArea: "İstanbul", subAdministrativeArea: "Arnavutköy")
    #expect(catalog.match(arnavutkoy)?.name == "ARNAVUTKOY")
}

// MARK: - Dini günler

private let religiousDaysData = json("""
{"schemaVersion":1,"generatedAt":"2026-10-07T01:00:00Z","source":"diyanet","days":[
 {"date":"2027-02-08","day":"ramazanBaslangici"},{"date":"2027-03-05","day":"kadirGecesi"},
 {"date":"2027-04-01","day":"gelecekteEklenecekBirGun"}]}
""")

private func manifestWithReligiousDays(sha: String) -> Data {
    json("""
    {"schemaVersion":1,"dataVersion":"v1","generatedAt":"2026-10-07T01:00:00Z",
     "killSwitch":{"enabled":false,"message":null},"defaultDistrictId":9541,"catalogPath":"districts.json",
     "catalogSha256":"x","timetablePathTemplate":"times/{id}.json",
     "religiousDaysPath":"religious-days.json","religiousDaysSha256":"\(sha)"}
    """)
}

@Test func religiousDaysAreDownloadedVerifiedAndCached() async throws {
    let sha = PrayerDataRepository.sha256(religiousDaysData)
    let client = FakeClient(["manifest.json": manifestWithReligiousDays(sha: sha), "9541.json": timetable(),
                             "religious-days.json": religiousDaysData])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    _ = try await repo.refresh()
    // Tanınmayan gün türü atlanır (eski uygulama sürümleri yeni türlere takılmaz).
    #expect(repo.cachedReligiousDays == [ReligiousDayOccurrence(date: "2027-02-08", day: .ramazanBaslangici),
                                         ReligiousDayOccurrence(date: "2027-03-05", day: .kadirGecesi)])
    _ = try await repo.refresh()
    #expect(client.requested.filter { $0 == "religious-days.json" }.count == 1) // özet aynı: yeniden indirilmez
}

@Test func corruptReligiousDaysAreRejectedWithoutBreakingRefresh() async throws {
    let client = FakeClient(["manifest.json": manifestWithReligiousDays(sha: "yanlis"), "9541.json": timetable(),
                             "religious-days.json": religiousDaysData])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    #expect(try await repo.refresh() == .updated)
    #expect(repo.cachedReligiousDays == nil)
}

@Test func oldManifestWithoutReligiousDaysStillWorks() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client)
    #expect(try await repo.refresh() == .updated)
    #expect(repo.cachedReligiousDays == nil)
    #expect(!client.requested.contains("religious-days.json"))
}

// MARK: - Widget yenileme bildirimi (K4: kill-switch altında yenileme fırtınası)

private final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    var count: Int { lock.withLock { value } }
    func increment() { lock.withLock { value += 1 } }
}

@Test func maintenanceNotifiesOnlyWhenKillSwitchChanges() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let counter = CallCounter()
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: { counter.increment() })
    _ = try await repo.refresh()
    #expect(counter.count == 1) // ilk tablo
    client.set("manifest.json", manifest(version: "v2", killSwitch: true))
    #expect(try await repo.refresh() == .maintenance(message: "Bakımdayız"))
    #expect(counter.count == 2) // kill-switch açıldı
    #expect(try await repo.refresh() == .maintenance(message: "Bakımdayız"))
    #expect(try await repo.refresh() == .maintenance(message: "Bakımdayız"))
    #expect(counter.count == 2) // açık kaldıkça yeniden yükleme yok
}

@Test func unchangedRefreshDoesNotNotify() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let counter = CallCounter()
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: { counter.increment() })
    _ = try await repo.refresh()
    #expect(try await repo.refresh() == .unchanged)
    #expect(counter.count == 1)
}

@Test func killSwitchLiftNotifies() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let counter = CallCounter()
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: { counter.increment() })
    _ = try await repo.refresh()
    client.set("manifest.json", manifest(version: "v1", killSwitch: true))
    _ = try await repo.refresh()
    client.set("manifest.json", manifest(version: "v1", killSwitch: false))
    _ = try await repo.refresh()
    #expect(counter.count == 3)
    guard case .ready = repo.displayState() else { Issue.record("kill-switch kalkınca vakitler dönmeli"); return }
}

// MARK: - Kapsamlı kill-switch (K6)

private func scopedManifest(version: String = "v1", districtIds: String? = nil, until: String? = nil) -> Data {
    var fields = #""enabled":true,"message":"Bakımdayız""#
    if let districtIds { fields += #","districtIds":"# + districtIds }
    if let until { fields += #","until":"# + until }
    return json("""
    {"schemaVersion":1,"dataVersion":"\(version)","generatedAt":"2026-10-07T01:00:00Z",
     "killSwitch":{\(fields)},
     "defaultDistrictId":9541,"catalogPath":"districts.json","catalogSha256":"x",
     "timetablePathTemplate":"times/{id}.json"}
    """)
}

@Test func scopedKillSwitchOnlyBlocksListedDistricts() async throws {
    let client = FakeClient(["manifest.json": scopedManifest(districtIds: "[9206]"), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: {})
    #expect(try await repo.refresh() == .updated) // İstanbul listede değil: normal yenilenir
    guard case .ready = repo.displayState() else { Issue.record("İstanbul vakitleri görünmeli"); return }

    client.set("manifest.json", scopedManifest(version: "v2", districtIds: "[9541, 9206]"))
    #expect(try await repo.refresh() == .maintenance(message: "Bakımdayız"))
    guard case .maintenance = repo.displayState() else { Issue.record("İstanbul engellenmeli"); return }
}

@Test func timedKillSwitchLiftsByItself() async throws {
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: {})
    _ = try await repo.refresh()
    client.set("manifest.json", scopedManifest(until: #""2099-01-01T00:00:00Z""#))
    let before = Date(timeIntervalSince1970: 4_000_000_000) // 2096
    #expect(try await repo.refresh(now: before) == .maintenance(message: "Bakımdayız"))
    guard case .maintenance = repo.displayState(at: before) else { Issue.record("süre dolmadan engelli"); return }
    let after = Date(timeIntervalSince1970: 4_083_955_200) // 2099-06-01: süre doldu, tablo hâlâ geçerli
    guard case .ready = repo.displayState(at: after) else { Issue.record("süre dolunca vakitler dönmeli"); return }
}

@Test func malformedScopeFallsBackToGlobalKillSwitch() async throws {
    // Yazım hatası manifest'i okunamaz yapıp kill-switch'i devre dışı bırakmamalı.
    let client = FakeClient(["manifest.json": scopedManifest(districtIds: #""9206""#, until: #""yarın""#),
                             "9541.json": timetable()])
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: {})
    #expect(try await repo.refresh() == .maintenance(message: "Bakımdayız"))
}

@Test func legacyKillSwitchWithoutScopeIsGlobal() throws {
    let decoded = try JSONDecoder().decode(DataManifest.KillSwitch.self, from: json(#"{"enabled":true,"message":null}"#))
    #expect(decoded.applies(to: 9541, at: Date()) && decoded.applies(to: 1, at: Date()))
    #expect(!DataManifest.KillSwitch(enabled: false, message: nil, districtIds: [9541]).applies(to: 9541, at: Date()))
}

// MARK: - CDN bayatlığı (X1)

/// Tablo isteklerini tam adresle kaydeder; sırayla verilen yanıtları döndürür.
private final class SequencedClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    let manifestData: Data
    private var timetables: [Data]
    private(set) var timetableURLs: [URL] = []

    init(manifest: Data, timetables: [Data]) {
        manifestData = manifest
        self.timetables = timetables
    }

    func get(_ url: URL) async throws -> Data {
        try lock.withLock {
            if url.lastPathComponent == "manifest.json" { return manifestData }
            timetableURLs.append(url)
            guard !timetables.isEmpty else { throw PrayerDataError.badStatus(404) }
            return timetables.count > 1 ? timetables.removeFirst() : timetables[0]
        }
    }
}

private func versionedTimetable(_ version: String?, ogle: String = "12:58") -> Data {
    var text = String(decoding: timetable(ogle: ogle), as: UTF8.self)
    if let version {
        text = text.replacingOccurrences(of: "\"source\":\"test\"", with: "\"source\":\"test\",\"dataVersion\":\"\(version)\"")
    }
    return Data(text.utf8)
}

@Test func timetableIsRequestedWithTheManifestVersion() async throws {
    let client = SequencedClient(manifest: manifest(version: "v7"), timetables: [versionedTimetable("v7")])
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: {})
    #expect(try await repo.refresh() == .updated)
    #expect(client.timetableURLs.first?.query == "v=v7") // CDN'in eski kopyası atlanır
}

@Test func staleCopyIsRetriedOnceWithACacheBuster() async throws {
    let client = SequencedClient(manifest: manifest(version: "v7"),
                                 timetables: [versionedTimetable("v6", ogle: "12:00"), versionedTimetable("v7")])
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: {})
    #expect(try await repo.refresh() == .updated)
    #expect(client.timetableURLs.count == 2)
    #expect(client.timetableURLs.last?.query?.contains("r=") == true)
    #expect(repo.cachedTimetable?.dataVersion == "v7")
}

@Test func persistentlyStaleTableIsNotMarkedCurrent() async throws {
    let store = makeStore()
    let good = FakeClient(["manifest.json": manifest(version: "v6"), "9541.json": versionedTimetable("v6")])
    _ = try await PrayerDataRepository(store: store, client: good, onDataChanged: {}).refresh()

    let stale = SequencedClient(manifest: manifest(version: "v7"), timetables: [versionedTimetable("v6")])
    let repo = PrayerDataRepository(store: store, client: stale, onDataChanged: {})
    await #expect(throws: PrayerDataError.staleTimetable) { try await repo.refresh() }
    #expect(repo.cachedManifest?.dataVersion == "v6") // bir sonraki yenileme v7'yi yeniden ister
    #expect(repo.cachedTimetable?.dataVersion == "v6") // eldeki geçerli tablo korunur
}

@Test func oldPublicationsWithoutVersionStillWork() async throws {
    let client = SequencedClient(manifest: manifest(version: "v7"), timetables: [versionedTimetable(nil)])
    let repo = PrayerDataRepository(store: makeStore(), client: client, onDataChanged: {})
    #expect(try await repo.refresh() == .updated)
    #expect(client.timetableURLs.count == 1)
}

@Test func removedDistrictIsReportedDistinctly() async throws {
    let store = makeStore()
    try store.save(DistrictSelection(districtId: 9551, origin: .manual), to: DistrictSelection.fileName)
    let repo = PrayerDataRepository(store: store, client: FakeClient(["manifest.json": manifest()]))
    await #expect(throws: PrayerDataError.districtNotPublished(9551)) { try await repo.refresh() }
    // Manifest'e ulaşılamıyorsa bu bir yayın sorunu değil, bağlantı sorunudur.
    let offline = PrayerDataRepository(store: store, client: FakeClient([:]))
    await #expect(throws: PrayerDataError.badStatus(404)) { try await offline.refresh() }
}

// MARK: - Süreçler arası (X2): ilçeye göre tablo dosyası

@Test func widgetWritingTheOldDistrictCannotBlankTheNewOne() async throws {
    let store = makeStore()
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable(), "9551.json": timetable(id: 9551)])
    let app = PrayerDataRepository(store: store, client: client)
    let widget = PrayerDataRepository(store: store, client: client)
    _ = try await app.refresh()
    // Widget eski ilçenin (9541) yenilemesini başlattı; bu sırada uygulama 9551'e geçti.
    client.set("manifest.json", manifest(version: "v2"))
    client.hold("9541.json")
    let widgetRefresh = Task { try await widget.refresh() }
    while client.waitingCount("9541.json") == 0 { await Task.yield() }
    try await app.switchDistrict(to: DistrictSelection(districtId: 9551, origin: .manual))
    client.open("9541.json")
    _ = try? await widgetRefresh.value
    // Eski ilçenin tablosu yazılsa bile yeni seçimin tablosu ayrı dosyada; vakitler görünmeye devam eder.
    try store.save(PrayerDataRepository.decoder.decode(DistrictTimetable.self, from: timetable()),
                   to: DistrictTimetable.fileName(for: 9541))
    #expect(app.selection.districtId == 9551)
    guard case let .ready(table, _, _) = app.displayState() else { Issue.record("vakitler görünmeli"); return }
    #expect(table.districtId == 9551)
}

@Test func switchingRemovesOtherDistrictsTables() async throws {
    let store = makeStore()
    let client = FakeClient(["manifest.json": manifest(), "9541.json": timetable(), "9551.json": timetable(id: 9551)])
    let repo = PrayerDataRepository(store: store, client: client)
    _ = try await repo.refresh()
    try await repo.switchDistrict(to: DistrictSelection(districtId: 9551, origin: .manual))
    let files = try FileManager.default.contentsOfDirectory(atPath: store.directory.path).filter { $0.hasPrefix("timetable") }
    #expect(files == ["timetable-9551.json"])
}

@Test func legacySingleTimetableFileIsMigrated() async throws {
    let store = makeStore()
    // 1.x sürümünün yazdığı tek dosya.
    try store.save(PrayerDataRepository.decoder.decode(DistrictTimetable.self, from: timetable()),
                   to: DistrictTimetable.legacyFileName)
    let repo = PrayerDataRepository(store: store, client: FakeClient([:]))
    #expect(repo.cachedTimetable?.districtId == 9541) // güncellemeden sonra çevrimdışı da vakitler var
    guard case .ready = repo.displayState() else { Issue.record("eski dosya okunmalı"); return }
    await repo.migrateLegacyTimetableIfNeeded()
    #expect(FileManager.default.fileExists(atPath: store.url(for: DistrictTimetable.fileName(for: 9541)).path))
    #expect(!FileManager.default.fileExists(atPath: store.url(for: DistrictTimetable.legacyFileName).path))
    #expect(repo.cachedTimetable?.districtId == 9541)
}

@Test func legacyFileOfAnotherDistrictIsIgnored() throws {
    let store = makeStore()
    try store.save(PrayerDataRepository.decoder.decode(DistrictTimetable.self, from: timetable(id: 9551)),
                   to: DistrictTimetable.legacyFileName)
    #expect(PrayerDataRepository(store: store, client: FakeClient([:])).cachedTimetable == nil)
}
