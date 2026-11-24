import CoreKit
import Foundation

/// iPhone'dan Apple Watch'a giden tek veri paketi (WatchConnectivity `applicationContext`).
///
/// Saatin tek veri kaynağı iPhone'dur: saat ağa çıkmaz, ikinci bir manifest/kill-switch istemcisi yoktur. Paket,
/// iPhone'daki görüntüleme durumunun kırpılmış bir kopyasıdır (dün…+30 gün); saat kendi deposuna yazar ve aynı
/// `PrayerSchedule` / `WidgetTimelinePlanner` mantığıyla çizer.
public struct WatchPayload: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "watch-payload.json"
    /// `applicationContext` sözlüğündeki anahtar (değer: JSON `Data`).
    public static let contextKey = "payload"

    /// Bugünden önce tutulan gün (gece yarısından imsaka kadar "şu anki vakit" dünün yatsısıdır).
    public static let pastDays = 1
    /// Bugünden sonra gönderilen gün: telefondan uzun süre ayrı kalan saat de vakit göstersin.
    public static let futureDays = 30
    /// `applicationContext` için güvenli üst sınır (sistem sınırı ~65 KB).
    public static let maxEncodedBytes = 60_000

    public enum Status: String, Codable, Sendable {
        case ready, maintenance, noData
    }

    /// Paketin iPhone'da hazırlandığı an (saatte "iPhone'dan güncellendi" yaşı için).
    public let generatedAt: Date
    public let status: Status
    public let maintenanceMessage: String?
    /// `ready` durumunda kırpılmış tablo.
    public let timetable: DistrictTimetable?

    public init(generatedAt: Date, status: Status, maintenanceMessage: String? = nil, timetable: DistrictTimetable? = nil) {
        self.generatedAt = generatedAt
        self.status = status
        self.maintenanceMessage = maintenanceMessage
        self.timetable = timetable
    }

    /// iPhone'daki durumdan paket.
    public static func make(from state: PrayerDisplayState, now: Date) -> WatchPayload {
        switch state {
        case let .maintenance(message):
            return WatchPayload(generatedAt: now, status: .maintenance, maintenanceMessage: message)
        case .noData:
            return WatchPayload(generatedAt: now, status: .noData)
        case let .ready(timetable, schedule, _):
            return WatchPayload(generatedAt: now, status: .ready, timetable: trimmed(timetable, schedule: schedule, now: now))
        }
    }

    /// Saatte çizilecek durum: iPhone'daki `PrayerDataRepository.displayState` ile aynı kurallar.
    public func displayState(at now: Date) -> PrayerDisplayState {
        switch status {
        case .maintenance:
            return .maintenance(message: maintenanceMessage)
        case .noData:
            return .noData
        case .ready:
            guard let timetable else { return .noData }
            let schedule = PrayerSchedule(timetable: timetable)
            guard schedule.next(after: now) != nil else { return .noData }
            return .ready(timetable, schedule, daysLeft: schedule.remainingDays(after: now))
        }
    }

    /// Boyut sınırına uyan JSON. Sınır aşılırsa sondan gün atılır (en az bugün ve yarın kalır).
    public func encoded() throws -> Data {
        var payload = self
        var data = try Self.encoder.encode(payload)
        while data.count > Self.maxEncodedBytes, let timetable = payload.timetable, timetable.days.count > 2 {
            payload = payload.replacing(days: Array(timetable.days.dropLast()))
            data = try Self.encoder.encode(payload)
        }
        guard data.count <= Self.maxEncodedBytes else { throw WatchPayloadError.tooLarge(data.count) }
        return data
    }

    public static func decode(_ data: Data) throws -> WatchPayload {
        let payload = try decoder.decode(WatchPayload.self, from: data)
        guard payload.schemaVersion == currentSchemaVersion else { throw WatchPayloadError.unsupportedSchema(payload.schemaVersion) }
        return payload
    }

    // MARK: - Kodlama

    private enum CodingKeys: String, CodingKey { case schemaVersion, generatedAt, status, maintenanceMessage, timetable }

    /// Yalnızca kod çözmede okunur; yazılırken hep güncel sürüm.
    private var schemaVersion: Int = WatchPayload.currentSchemaVersion

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
        status = try container.decode(Status.self, forKey: .status)
        maintenanceMessage = try container.decodeIfPresent(String.self, forKey: .maintenanceMessage)
        timetable = try container.decodeIfPresent(DistrictTimetable.self, forKey: .timetable)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.currentSchemaVersion, forKey: .schemaVersion)
        try container.encode(generatedAt, forKey: .generatedAt)
        try container.encode(status, forKey: .status)
        try container.encodeIfPresent(maintenanceMessage, forKey: .maintenanceMessage)
        try container.encodeIfPresent(timetable, forKey: .timetable)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys // aynı içerik → aynı bayt (iPhone tarafı tekrar gönderimi bununla eler)
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    // MARK: - Kırpma

    /// Dün…bugün+30. Bugün tabloda yoksa (tablo ileride başlıyorsa) baştan 31 gün.
    static func trimmed(_ timetable: DistrictTimetable, schedule: PrayerSchedule, now: Date) -> DistrictTimetable {
        let days = timetable.days
        let todayIndex = schedule.dayTimes(at: now).flatMap { today in days.firstIndex(of: today) } ?? 0
        let start = max(0, todayIndex - pastDays)
        let end = min(days.count, todayIndex + futureDays + 1)
        return timetable.replacingDays(Array(days[start..<end]))
    }

    private func replacing(days: [DayTimes]) -> WatchPayload {
        WatchPayload(generatedAt: generatedAt, status: status, maintenanceMessage: maintenanceMessage,
                     timetable: timetable?.replacingDays(days))
    }

    /// Hazırlanma anı dışında aynı mı (iPhone aynı içeriği saate tekrar göndermesin: pil).
    public func hasSameContent(as other: WatchPayload) -> Bool {
        status == other.status && maintenanceMessage == other.maintenanceMessage && timetable == other.timetable
    }

    public static func == (lhs: WatchPayload, rhs: WatchPayload) -> Bool {
        lhs.generatedAt == rhs.generatedAt && lhs.status == rhs.status
            && lhs.maintenanceMessage == rhs.maintenanceMessage && lhs.timetable == rhs.timetable
    }
}

public enum WatchPayloadError: Error, Equatable {
    case tooLarge(Int)
    case unsupportedSchema(Int)
}

extension DistrictTimetable {
    func replacingDays(_ days: [DayTimes]) -> DistrictTimetable {
        DistrictTimetable(districtId: districtId, districtName: districtName, cityId: cityId, cityName: cityName,
                          countryId: countryId, source: source, generatedAt: generatedAt, days: days,
                          dataVersion: dataVersion)
    }
}
