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
    /// Diyanet'in o gün için ilan ettiği hicri tarih, "yyyy-MM-dd" (ör. "1448-04-28"). Eski verilerde yoktur.
    public let hijri: String?

    public init(
        date: String,
        utcOffsetMinutes: Int = 180,
        imsak: String,
        gunes: String,
        ogle: String,
        ikindi: String,
        aksam: String,
        yatsi: String,
        hijri: String? = nil
    ) {
        self.date = date
        self.utcOffsetMinutes = utcOffsetMinutes
        self.imsak = imsak
        self.gunes = gunes
        self.ogle = ogle
        self.ikindi = ikindi
        self.aksam = aksam
        self.yatsi = yatsi
        self.hijri = hijri
    }

    public var hijriDate: HijriDate? { hijri.flatMap(HijriDate.init(iso:)) }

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
    /// Her ilçenin tablosu kendi dosyasında: uygulama ve widget süreçleri aynı anda yazsa da seçili ilçenin tablosu
    /// başka ilçenin tablosuyla ezilemez (eskiden tek dosyada son yazan kazanır, vakitler "yok" görünebilirdi).
    public static func fileName(for districtId: Int) -> String { "timetable-\(districtId).json" }
    /// 1.x sürümlerinin tek tablo dosyası; ilk açılışta ilçe dosyasına taşınır.
    public static let legacyFileName = "timetable.json"

    public let districtId: Int
    public let districtName: String
    public let cityId: Int
    public let cityName: String
    public let countryId: Int
    /// Örn. "diyanet+emushaf" (birincil + doğrulayan kaynak).
    public let source: String
    public let generatedAt: Date
    public let days: [DayTimes]
    /// Tabloyu yayınlayan derlemenin sürümü (manifest'teki `dataVersion` ile aynı olmalı). Eski yayınlarda yoktur.
    /// CDN yeni manifest'le birlikte eski bir tablo sunarsa bu alan farklı gelir ve tablo güncel sayılmaz.
    public let dataVersion: String?

    public init(
        districtId: Int,
        districtName: String,
        cityId: Int,
        cityName: String,
        countryId: Int,
        source: String,
        generatedAt: Date,
        days: [DayTimes],
        dataVersion: String? = nil
    ) {
        self.districtId = districtId
        self.districtName = districtName
        self.cityId = cityId
        self.cityName = cityName
        self.countryId = countryId
        self.source = source
        self.generatedAt = generatedAt
        self.days = days
        self.dataVersion = dataVersion
    }
}

/// Diyanet takvimindeki hicri tarih. Hesaplanmaz; veri hattının Diyanet'ten aldığı değer gösterilir
/// (iOS'un hicri takvimi Türkiye'nin resmi takviminden bir gün sapabilir).
public struct HijriDate: Sendable, Equatable, Hashable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init?(year: Int, month: Int, day: Int) {
        guard (1...12).contains(month), (1...30).contains(day) else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// "1448-04-28"
    public init?(iso: String) {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public static let monthNames = [
        "Muharrem", "Safer", "Rebîülevvel", "Rebîülâhir", "Cemâziyelevvel", "Cemâziyelâhir",
        "Receb", "Şâban", "Ramazan", "Şevval", "Zilkade", "Zilhicce",
    ]

    public var monthName: String { Self.monthNames[month - 1] }

    /// "28 Rebîülâhir 1448"
    public var formatted: String { "\(day) \(monthName) \(year)" }
}
