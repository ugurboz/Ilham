import CoreKit
import CryptoKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit

/// Yol → yanıt eşlemeli sahte istemci. Yanıtı olmayan yol çevrimdışı gibi davranır.
/// `hold(_:)` ile bir yolun sıradaki isteği `release(_:)` çağrılana dek bekletilebilir (yarış testleri için).
final class FakeClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: Data]
    private var held: Set<String> = []
    private var waiting: [String: CheckedContinuation<Void, Never>] = [:]
    private var counts: [String: Int] = [:]
    private var notFound: Set<String> = []

    init(_ responses: [String: Data] = [:]) { self.responses = responses }

    func set(_ path: String, _ data: Data?) {
        lock.withLock { responses[path] = data }
    }

    /// Sunucu bu yol için 404 döner (yayından kalkmış dosya).
    func setNotFound(_ path: String) {
        lock.withLock {
            responses[path] = nil
            _ = notFound.insert(path)
        }
    }

    /// Bu yola gelecek bir sonraki istek `release(_:)` çağrılana dek bekler.
    func hold(_ path: String) {
        lock.withLock { _ = held.insert(path) }
    }

    /// Bekleyen isteği bırakır; henüz gelmediyse bekletme iptal edilir.
    func release(_ path: String) {
        let continuation = lock.withLock {
            held.remove(path)
            return waiting.removeValue(forKey: path)
        }
        continuation?.resume()
    }

    func isWaiting(_ path: String) -> Bool {
        lock.withLock { waiting[path] != nil }
    }

    func requestCount(_ path: String) -> Int {
        lock.withLock { counts[path, default: 0] }
    }

    func get(_ url: URL) async throws -> Data {
        let path = url.lastPathComponent
        let shouldHold = lock.withLock {
            counts[path, default: 0] += 1
            return held.remove(path) != nil
        }
        if shouldHold {
            await withCheckedContinuation { continuation in
                lock.withLock { waiting[path] = continuation }
            }
        }
        return try lock.withLock {
            if notFound.contains(path) { throw PrayerDataError.badStatus(404) }
            guard let data = responses[path] else { throw URLError(.notConnectedToInternet) }
            return data
        }
    }
}

/// Koşul sağlanana dek ana aktörü bırakarak bekler (en fazla ~1 sn).
@MainActor
func waitUntil(_ condition: () async -> Bool) async {
    for _ in 0..<1_000 {
        if await condition() { return }
        try? await Task.sleep(nanoseconds: 1_000_000)
    }
}

/// Çağrıları kaydeden sahte bildirim katmanı.
actor FakeNotifications: NotificationScheduling {
    private(set) var status: NotificationAuthorization
    private let grantOnRequest: Bool
    private(set) var replaced: [[PlannedNotification]] = []
    private(set) var removeAllCount = 0
    private(set) var requestCount = 0

    init(status: NotificationAuthorization = .authorized, grantOnRequest: Bool = true) {
        self.status = status
        self.grantOnRequest = grantOnRequest
    }

    func authorizationStatus() async -> NotificationAuthorization { status }

    func requestAuthorization() async throws -> Bool {
        requestCount += 1
        status = grantOnRequest ? .authorized : .denied
        return grantOnRequest
    }

    private var holdNextReplace = false
    private var gate: CheckedContinuation<Void, Never>?
    private var inFlight = 0
    /// Aynı anda süren en fazla kuyruk işlemi (serileştirme testi için 1 olmalı).
    private(set) var maxInFlight = 0

    func sync(with planned: [PlannedNotification]) async throws {
        inFlight += 1
        maxInFlight = max(maxInFlight, inFlight)
        defer { inFlight -= 1 }
        // Gerçek kuyruk eşitlemesi gibi askıya alınabilir.
        if holdNextReplace {
            holdNextReplace = false
            await withCheckedContinuation { gate = $0 }
        }
        replaced.append(planned)
    }

    func removeAll() async { removeAllCount += 1 }

    /// Sıradaki `sync` çağrısı `releaseReplace()` gelene dek bekler.
    func holdReplace() { holdNextReplace = true }

    func releaseReplace() {
        gate?.resume()
        gate = nil
    }

    var isHoldingReplace: Bool { gate != nil }

    var lastPlan: [PlannedNotification]? { replaced.last }
}

@MainActor
final class FakeLocation: LocationResolving {
    var result: Result<DistrictCatalog.District, any Error>
    var isAuthorized = true
    private(set) var resolveCount = 0

    init(_ result: Result<DistrictCatalog.District, any Error>) { self.result = result }

    func resolve(in catalog: DistrictCatalog) async throws -> DistrictCatalog.District {
        resolveCount += 1
        return try result.get()
    }
}

func makeStore() -> AppGroupStore {
    AppGroupStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("IlhamUITests-\(UUID().uuidString)"))
}

func json(_ text: String) -> Data { Data(text.utf8) }

func sha(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

/// 2099-10-07 03:00 UTC (İstanbul 06:00): imsak geçti, güneş sıradaki vakit.
let futureNow = Date(timeIntervalSince1970: 4_095_025_200)

func manifest(version: String = "v1", killSwitch: Bool = false, catalogSha: String = "x") -> Data {
    json("""
    {"schemaVersion":1,"dataVersion":"\(version)","generatedAt":"2026-10-07T01:00:00Z",
     "killSwitch":{"enabled":\(killSwitch),"message":\(killSwitch ? "\"Bakımdayız\"" : "null")},
     "defaultDistrictId":9541,"catalogPath":"districts.json","catalogSha256":"\(catalogSha)",
     "timetablePathTemplate":"times/{id}.json"}
    """)
}

func timetable(id: Int = 9541, name: String = "İSTANBUL") -> Data {
    let days = (7...20).map { day in
        """
        {"date":"2099-10-\(String(format: "%02d", day))","utcOffsetMinutes":180,"imsak":"05:35","gunes":"07:00",
         "ogle":"12:58","ikindi":"16:09","aksam":"18:45","yatsi":"20:04"}
        """
    }
    return json("""
    {"schemaVersion":1,"districtId":\(id),"districtName":"\(name)","cityId":539,"cityName":"İSTANBUL","countryId":2,
     "source":"test","generatedAt":"2026-10-07T01:00:00Z","days":[\(days.joined(separator: ","))]}
    """)
}

let catalogData = json("""
{"schemaVersion":1,"generatedAt":"2026-10-07T01:00:00Z",
 "countries":[{"id":2,"name":"TÜRKİYE","nameEn":"TURKIYE","isoCode":"TR"}],
 "districts":[
  {"id":9541,"name":"İSTANBUL","nameEn":"ISTANBUL","cityId":539,"city":"İSTANBUL","cityEn":"ISTANBUL","countryId":2},
  {"id":9551,"name":"KADIKÖY","nameEn":"KADIKOY","cityId":539,"city":"İSTANBUL","cityEn":"ISTANBUL","countryId":2}]}
""")

let istanbul = DistrictCatalog.District(
    id: 9541, name: "İSTANBUL", nameEn: "ISTANBUL", cityId: 539, city: "İSTANBUL", cityEn: "ISTANBUL", countryId: 2
)

let kadikoy = DistrictCatalog.District(
    id: 9551, name: "KADIKÖY", nameEn: "KADIKOY", cityId: 539, city: "İSTANBUL", cityEn: "ISTANBUL", countryId: 2
)

/// Çevrimiçi sahte sunucu: İstanbul ve Kadıköy tabloları + katalog.
func onlineClient(killSwitch: Bool = false) -> FakeClient {
    FakeClient([
        "manifest.json": manifest(killSwitch: killSwitch, catalogSha: sha(catalogData)),
        "9541.json": timetable(),
        "9551.json": timetable(id: 9551, name: "KADIKÖY"),
        "districts.json": catalogData
    ])
}

@MainActor
func makeModel(
    store: AppGroupStore = makeStore(),
    client: FakeClient = onlineClient(),
    notifications: FakeNotifications = FakeNotifications(),
    location: FakeLocation? = nil,
    now: Date = futureNow
) -> AppModel {
    AppModel(
        repository: PrayerDataRepository(store: store, client: client),
        notificationScheduling: notifications,
        locationResolver: location,
        now: { now }
    )
}
