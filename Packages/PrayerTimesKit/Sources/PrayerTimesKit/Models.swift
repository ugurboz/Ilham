import CoreKit
import Foundation

/// Günün vakitleri. Sıra önemlidir: imsak < güneş < öğle < ikindi < akşam < yatsı.
public enum Prayer: String, Codable, CaseIterable, Sendable {
    case imsak, gunes, ogle, ikindi, aksam, yatsi
}

/// Bir günün Diyanet vakitleri. Saatler Türkiye yerel saati, "HH:mm" string olarak tutulur
/// (veri hattı ile birebir aynı; saat dilimi dönüşümü hatası riski yok).
public struct DayTimes: Codable, Sendable, Equatable {
    /// "yyyy-MM-dd"
    public let date: String
    public let imsak: String
    public let gunes: String
    public let ogle: String
    public let ikindi: String
    public let aksam: String
    public let yatsi: String

    public init(date: String, imsak: String, gunes: String, ogle: String, ikindi: String, aksam: String, yatsi: String) {
        self.date = date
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
}

/// Bir ilçenin vakit tablosu. Veri hattının ürettiği ilçe JSON'u ile aynı yapı.
public struct DistrictTimetable: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "timetable.json"

    public let districtId: Int
    public let districtName: String
    public let cityName: String
    /// Örn. "diyanet-via-mtopal". Ekranda kaynak ibaresi için kullanılır.
    public let source: String
    public let generatedAt: Date
    public let days: [DayTimes]

    public init(districtId: Int, districtName: String, cityName: String, source: String, generatedAt: Date, days: [DayTimes]) {
        self.districtId = districtId
        self.districtName = districtName
        self.cityName = cityName
        self.source = source
        self.generatedAt = generatedAt
        self.days = days
    }
}
