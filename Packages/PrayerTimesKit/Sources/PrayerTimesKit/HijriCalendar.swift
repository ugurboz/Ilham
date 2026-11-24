import Foundation

/// Hicri takvim ekranının bir miladi ayı: pazartesiyle başlayan ızgara, her günün Diyanet hicri tarihi ve dini günleri.
public struct HijriCalendarMonth: Sendable, Equatable, Identifiable {
    public struct Day: Sendable, Equatable, Identifiable {
        /// "yyyy-MM-dd"
        public let date: String
        /// Ayın günü (1…31).
        public let dayOfMonth: Int
        /// Diyanet'in o gün için ilan ettiği hicri tarih; tablo o günü kapsamıyorsa `nil` (tahmin gösterilmez).
        public let hijri: HijriDate?
        public let religiousDays: [ReligiousDay]

        public var id: String { date }
    }

    public let year: Int
    public let month: Int
    /// Ayın ilk gününden önceki boş hücre sayısı (hafta pazartesi başlar).
    public let leadingBlanks: Int
    public let days: [Day]

    /// "2027-02"
    public var id: String { String(format: "%04d-%02d", year, month) }

    /// "Şubat 2027"
    public var title: String { "\(HijriCalendar.gregorianMonthNames[month - 1]) \(year)" }

    /// Ayın kapsadığı hicri aylar: "Şâban – Ramazan 1448", yıl dönümünde "Zilhicce 1447 – Muharrem 1448".
    public var hijriTitle: String? {
        let dates = days.compactMap(\.hijri)
        guard let first = dates.first, let last = dates.last else { return nil }
        if first.year == last.year && first.month == last.month { return "\(first.monthName) \(first.year)" }
        if first.year == last.year { return "\(first.monthName) – \(last.monthName) \(last.year)" }
        return "\(first.monthName) \(first.year) – \(last.monthName) \(last.year)"
    }
}

public enum HijriCalendar {
    static let gregorianMonthNames = [
        "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık",
    ]

    /// Vakit tablosunun kapsadığı miladi aylar, eskiden yeniye.
    /// - Parameter occurrences: veri hattının yayınladığı dini günler; yoksa tablodaki hicri tarihten hesaplanır.
    public static func months(in days: [DayTimes], occurrences published: [ReligiousDayOccurrence]? = nil) -> [HijriCalendarMonth] {
        let hijriByDate = Dictionary(days.map { ($0.date, $0.hijriDate) }, uniquingKeysWith: { first, _ in first })
        let occurrences = published ?? ReligiousCalendar.occurrences(in: days)
        let religiousByDate = Dictionary(grouping: occurrences, by: \.date).mapValues { $0.map(\.day) }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let monthKeys = Array(Set(days.map { String($0.date.prefix(7)) })).sorted()
        return monthKeys.compactMap { key -> HijriCalendarMonth? in
            let parts = key.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 2,
                  let first = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: 1)),
                  let length = calendar.range(of: .day, in: .month, for: first)?.count else { return nil }
            // Calendar.weekday: 1 = pazar … 7 = cumartesi → pazartesi başlangıçlı boşluk.
            let leading = (calendar.component(.weekday, from: first) + 5) % 7
            let monthDays = (1...length).map { day -> HijriCalendarMonth.Day in
                let iso = String(format: "%@-%02d", key, day)
                return HijriCalendarMonth.Day(date: iso, dayOfMonth: day, hijri: hijriByDate[iso] ?? nil,
                                              religiousDays: religiousByDate[iso] ?? [])
            }
            return HijriCalendarMonth(year: parts[0], month: parts[1], leadingBlanks: leading, days: monthDays)
        }
    }
}
