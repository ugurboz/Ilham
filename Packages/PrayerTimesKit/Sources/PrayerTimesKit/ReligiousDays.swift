import CoreKit
import Foundation

/// Diyanet takvimindeki dini günler. Tarihler hesaplanmaz; veri hattının Diyanet'ten aldığı hicri tarihten bulunur.
///
/// Diyanet kandilleri gecesinin başladığı miladi güne yazar: kandil, hicri tarihi bir gün önce olan günün akşamıdır
/// (ör. Mevlid Kandili = 11 Rebîülevvel). Regaib, Receb'in ilk cumasından önceki perşembedir.
public enum ReligiousDay: String, CaseIterable, Sendable {
    case ucAylarBaslangici, regaibKandili, miracKandili, beratKandili
    case ramazanBaslangici, kadirGecesi, ramazanBayramiArefe, ramazanBayrami1, ramazanBayrami2, ramazanBayrami3
    case kurbanBayramiArefe, kurbanBayrami1, kurbanBayrami2, kurbanBayrami3, kurbanBayrami4
    case hicriYilbasi, asureGunu, mevlidKandili

    public var title: String {
        switch self {
        case .ucAylarBaslangici: "Üç Ayların Başlangıcı"
        case .regaibKandili: "Regaib Kandili"
        case .miracKandili: "Miraç Kandili"
        case .beratKandili: "Berat Kandili"
        case .ramazanBaslangici: "Ramazan Başlangıcı"
        case .kadirGecesi: "Kadir Gecesi"
        case .ramazanBayramiArefe: "Ramazan Bayramı Arefesi"
        case .ramazanBayrami1: "Ramazan Bayramı (1. Gün)"
        case .ramazanBayrami2: "Ramazan Bayramı (2. Gün)"
        case .ramazanBayrami3: "Ramazan Bayramı (3. Gün)"
        case .kurbanBayramiArefe: "Kurban Bayramı Arefesi"
        case .kurbanBayrami1: "Kurban Bayramı (1. Gün)"
        case .kurbanBayrami2: "Kurban Bayramı (2. Gün)"
        case .kurbanBayrami3: "Kurban Bayramı (3. Gün)"
        case .kurbanBayrami4: "Kurban Bayramı (4. Gün)"
        case .hicriYilbasi: "Hicri Yılbaşı"
        case .asureGunu: "Aşure Günü"
        case .mevlidKandili: "Mevlid Kandili"
        }
    }

    /// Kandil ve Kadir Gecesi o günün akşamı başlar.
    public var isNight: Bool {
        switch self {
        case .regaibKandili, .miracKandili, .beratKandili, .kadirGecesi, .mevlidKandili: true
        default: false
        }
    }

    /// Hicri ay ve gününe bağlı olanlar (Regaib haftanın gününe bağlıdır, ayrıca bulunur).
    var hijriMonthDay: (month: Int, day: Int)? {
        switch self {
        case .ucAylarBaslangici: (7, 1)
        case .miracKandili: (7, 26)
        case .beratKandili: (8, 14)
        case .ramazanBaslangici: (9, 1)
        case .kadirGecesi: (9, 26)
        case .ramazanBayrami1: (10, 1)
        case .ramazanBayrami2: (10, 2)
        case .ramazanBayrami3: (10, 3)
        case .kurbanBayramiArefe: (12, 9)
        case .kurbanBayrami1: (12, 10)
        case .kurbanBayrami2: (12, 11)
        case .kurbanBayrami3: (12, 12)
        case .kurbanBayrami4: (12, 13)
        case .hicriYilbasi: (1, 1)
        case .asureGunu: (1, 10)
        case .mevlidKandili: (3, 11)
        case .regaibKandili, .ramazanBayramiArefe: nil
        }
    }
}

public struct ReligiousDayOccurrence: Sendable, Equatable, Hashable {
    /// Miladi gün, "yyyy-MM-dd" (vakit tablosundaki gün).
    public let date: String
    public let day: ReligiousDay

    public init(date: String, day: ReligiousDay) {
        self.date = date
        self.day = day
    }
}

public enum ReligiousCalendar {
    /// Vakit tablosundaki günlerden dini günler, tarih sırasıyla. Hicri tarihi olmayan günler atlanır.
    public static func occurrences(in days: [DayTimes]) -> [ReligiousDayOccurrence] {
        let dated = days.compactMap { day in day.hijriDate.map { (day, $0) } }
        var result: [ReligiousDayOccurrence] = []
        for (index, (day, hijri)) in dated.enumerated() {
            for religiousDay in ReligiousDay.allCases {
                if let target = religiousDay.hijriMonthDay, target == (hijri.month, hijri.day) {
                    result.append(ReligiousDayOccurrence(date: day.date, day: religiousDay))
                }
            }
            // Ramazan Bayramı arefesi: 1 Şevval'den önceki gün (Ramazan 29 ya da 30 çekebilir).
            if hijri.month == 10, hijri.day == 1, index > 0, dated[index - 1].1.month == 9 {
                result.append(ReligiousDayOccurrence(date: dated[index - 1].0.date, day: .ramazanBayramiArefe))
            }
            // Regaib: Receb'in ilk cumasından önceki perşembe (1 Receb cumaya denk gelirse önceki ayın son günü).
            if hijri.month == 7, isFriday(day.date), index > 0,
               !dated[..<index].contains(where: { $0.1.month == 7 && $0.1.year == hijri.year && isFriday($0.0.date) }) {
                result.append(ReligiousDayOccurrence(date: dated[index - 1].0.date, day: .regaibKandili))
            }
        }
        return result.sorted { ($0.date, $0.day.rawValue) < ($1.date, $1.day.rawValue) }
    }

    private static func isFriday(_ iso: String) -> Bool {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return false }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return false }
        return calendar.component(.weekday, from: date) == 6
    }
}

/// CDN'deki `religious-days.json` (veri hattı yayınlar, haftada iki kez kontrol edilir; elle düzeltilebilir).
struct ReligiousDaysDocument: Decodable {
    struct Entry: Decodable {
        let date: String
        let day: String
    }

    let schemaVersion: Int
    let days: [Entry]

    static let currentSchemaVersion = 1

    /// Uygulamanın tanımadığı (yeni sürümde eklenmiş) gün türleri atlanır.
    var occurrences: [ReligiousDayOccurrence] {
        days.compactMap { entry in ReligiousDay(rawValue: entry.day).map { ReligiousDayOccurrence(date: entry.date, day: $0) } }
    }
}

/// App Group'taki önbellek: indirilen dosyanın özeti ve günleri.
struct CachedReligiousDays: VersionedStorable {
    static let currentSchemaVersion = 1
    static let fileName = "religious-days-cache.json"

    struct Entry: Codable, Sendable {
        let date: String
        let day: String
    }

    let sha256: String
    let days: [Entry]

    var occurrences: [ReligiousDayOccurrence] {
        days.compactMap { entry in ReligiousDay(rawValue: entry.day).map { ReligiousDayOccurrence(date: entry.date, day: $0) } }
    }
}
