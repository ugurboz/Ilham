import CoreKit
import Foundation

/// Günün vakitleri. Sıra önemlidir: imsak < güneş < öğle < ikindi < akşam < yatsı.
public enum Prayer: String, Codable, CaseIterable, Sendable {
    case imsak, gunes, ogle, ikindi, aksam, yatsi
}

/// Bir günün Diyanet vakitleri. Saatler ilçenin yerel saati, "HH:mm" string olarak tutulur
/// (veri hattı ile birebir aynı). O günün UTC ofseti ayrıca tutulur; böylece yurtdışı ilçeler ve
/// yaz saati geçişleri cihazın saat diliminden bağımsız olarak doğru hesaplanır.
public struct DayTimes: Codable, Sendable, Equatable {
    /// "yyyy-MM-dd"
    public let date: String
    /// O gün için ilçenin UTC ofseti, dakika (Türkiye: 180).
    public let utcOffsetMinutes: Int
    public let imsak: String
    public let gunes: String
    public let ogle: String
    public let ikindi: String
    public let aksam: String
    public let yatsi: String

    public init(
        date: String,
        utcOffsetMinutes: Int = 180,
        imsak: String,
        gunes: String,
        ogle: String,
        ikindi: String,
        aksam: String,
        yatsi: String
    ) {
        self.date = date
        self.utcOffsetMinutes = utcOffsetMinutes
        self.imsak = imsak
        self.gunes = gunes
        self.ogle = ogle
        self.ikindi = ikindi
        self.aksam = aksam
        self.yatsi = yatsi
    }

    public func time(for prayer: Prayer) -> String {
        switch prayer {
        case .imsak: imsak
        case .gunes: gunes
        case .ogle: ogle
        case .ikindi: ikindi
        case .aksam: aksam
        case .yatsi: yatsi
        }
    }

    /// İlçenin o günkü saat dilimi (sabit ofset).
    public var timeZone: TimeZone {
        TimeZone(secondsFromGMT: utcOffsetMinutes * 60) ?? PrayerSchedule.turkeyTimeZone
    }
}

/// Bir ilçenin vakit tablosu. Veri hattının ürettiği `times/<id>.json` ile aynı yapı.
public struct DistrictTimetable: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 2
    public static let fileName = "timetable.json"

    public let districtId: Int
    public let districtName: String
    public let cityId: Int
    public let cityName: String
    public let countryId: Int
    /// Örn. "diyanet-via-mtopal+emushaf". Ekranda kaynak ibaresi için kullanılır.
    public let source: String
    public let generatedAt: Date
    public let days: [DayTimes]

    public init(
        districtId: Int,
        districtName: String,
        cityId: Int,
        cityName: String,
        countryId: Int,
        source: String,
        generatedAt: Date,
        days: [DayTimes]
    ) {
        self.districtId = districtId
        self.districtName = districtName
        self.cityId = cityId
        self.cityName = cityName
        self.countryId = countryId
        self.source = source
        self.generatedAt = generatedAt
        self.days = days
    }
}
