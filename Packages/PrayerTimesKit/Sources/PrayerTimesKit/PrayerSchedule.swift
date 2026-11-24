import Foundation

/// Somut bir vakit anı.
public struct PrayerMoment: Sendable, Equatable {
    public let prayer: Prayer
    public let date: Date
    /// İlçenin yerel saatiyle Diyanet tablosundaki hali ("12:58"); cihazın saat diliminden bağımsız.
    public let localTime: String
    /// Vaktin ait olduğu tablo günü, "yyyy-MM-dd" (ilçenin takvimiyle; gece yarısını geçen yatsı da o güne aittir).
    public let day: String

    public init(prayer: Prayer, date: Date, localTime: String, day: String) {
        self.prayer = prayer
        self.date = date
        self.localTime = localTime
        self.day = day
    }

    /// Widget/ekran alt satırı: "Öğle ezanı 12:58". İmsak ve güneşte ezan okunmadığı için vakit adı kullanılır.
    public var ezanCaption: String {
        switch prayer {
        case .imsak: "İmsak \(localTime)"
        case .gunes: "Güneş doğuşu \(localTime)"
        case .ogle, .ikindi, .aksam, .yatsi: "\(prayer.displayName) ezanı \(localTime)"
        }
    }
}

/// Vakit tablosundan "şu anki vakit", "sonraki vakit" ve geri sayım bilgisini üretir.
/// Saf mantıktır; UI, widget ve bildirim planlayıcı aynı sonucu kullanır.
public struct PrayerSchedule: Sendable {
    public static let turkeyTimeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current

    public let days: [DayTimes]
    public let moments: [PrayerMoment]

    public init(timetable: DistrictTimetable) {
        days = timetable.days
        moments = timetable.days
            .flatMap { day in
                Prayer.allCases.compactMap { prayer in
                    Self.makeDate(day: day, prayer: prayer).map {
                        PrayerMoment(prayer: prayer, date: $0, localTime: day.time(for: prayer), day: day.date)
                    }
                }
            }
            .sorted { $0.date < $1.date }
    }

    /// İçinde bulunulan vakit (son geçen vakit).
    public func current(at now: Date) -> PrayerMoment? {
        moments.last { $0.date <= now }
    }

    /// İçinde bulunulan vaktin başlangıcı; tabloda yoksa (gece yarısından imsaka kadar dünün yatsısı, tablo bugünden
    /// başlıyorsa) tablodaki ilk günün yatsısının bir gün öncesiyle tahmin edilir (günden güne fark 1-2 dakika).
    /// - Returns: an ve tahmin olup olmadığı.
    public func currentStart(at now: Date) -> (date: Date, isEstimated: Bool)? {
        if let current = current(at: now) { return (current.date, false) }
        guard let first = days.first, let yatsi = Self.makeDate(day: first, prayer: .yatsi) else { return nil }
        let estimate = yatsi.addingTimeInterval(-86_400)
        return estimate <= now ? (estimate, true) : nil
    }

    /// Sıradaki vakit.
    public func next(after now: Date) -> PrayerMoment? {
        moments.first { $0.date > now }
    }

    /// Belirli bir andan sonraki vakitler (bildirim planlama için).
    public func upcoming(after now: Date, limit: Int) -> [PrayerMoment] {
        Array(moments.lazy.filter { $0.date > now }.prefix(limit))
    }

    /// İlçenin yerel takvimine göre bugünün satırı (vakit kartları için).
    public func dayTimes(at now: Date) -> DayTimes? {
        days.first { day in
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = day.timeZone
            let parts = calendar.dateComponents([.year, .month, .day], from: now)
            guard let year = parts.year, let month = parts.month, let dayOfMonth = parts.day else { return false }
            return day.date == DayCalendar.isoKey(year: year, month: month, day: dayOfMonth)
        }
    }

    /// Tablonun son vakti; veri tazeliği kontrolü için.
    public var lastMoment: Date? { moments.last?.date }

    /// Tablo `now`'dan itibaren kaç gün daha vakit içeriyor (0 = bitti).
    public func remainingDays(after now: Date) -> Int {
        guard let last = lastMoment, last > now else { return 0 }
        return Int(last.timeIntervalSince(now) / 86_400)
    }

    static func makeDate(day: DayTimes, prayer: Prayer) -> Date? {
        guard var date = makeDate(day: day.date, time: day.time(for: prayer), timeZone: day.timeZone) else { return nil }
        // Yüksek enlemlerde yatsı gece yarısını geçebilir: "00:30" ertesi günün saatidir.
        if prayer == .yatsi, let aksam = makeDate(day: day.date, time: day.aksam, timeZone: day.timeZone), date < aksam {
            date.addTimeInterval(86_400)
        }
        return date
    }

    public static func makeDate(day: String, time: String, timeZone: TimeZone) -> Date? {
        let dayParts = day.split(separator: "-").compactMap { Int($0) }
        let timeParts = time.split(separator: ":").compactMap { Int($0) }
        guard dayParts.count == 3, timeParts.count == 2,
              (0...23).contains(timeParts[0]), (0...59).contains(timeParts[1]) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = DateComponents(
            year: dayParts[0], month: dayParts[1], day: dayParts[2],
            hour: timeParts[0], minute: timeParts[1]
        )
        return calendar.date(from: components)
    }
}
