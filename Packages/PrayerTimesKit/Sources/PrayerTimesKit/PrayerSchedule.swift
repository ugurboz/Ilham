import Foundation

/// Somut bir vakit anı.
public struct PrayerMoment: Sendable, Equatable {
    public let prayer: Prayer
    public let date: Date
}

/// Vakit tablosundan "şu anki vakit", "sonraki vakit" ve geri sayım bilgisini üretir.
/// Saf mantıktır; UI, widget ve bildirim planlayıcı aynı sonucu kullanır.
public struct PrayerSchedule: Sendable {
    public static let turkeyTimeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current

    public let moments: [PrayerMoment]

    public init(timetable: DistrictTimetable, timeZone: TimeZone = PrayerSchedule.turkeyTimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        moments = timetable.days
            .flatMap { day in
                Prayer.allCases.compactMap { prayer in
                    Self.makeDate(day: day.date, time: day.time(for: prayer), calendar: calendar)
                        .map { PrayerMoment(prayer: prayer, date: $0) }
                }
            }
            .sorted { $0.date < $1.date }
    }

    /// İçinde bulunulan vakit (son geçen vakit).
    public func current(at now: Date) -> PrayerMoment? {
        moments.last { $0.date <= now }
    }

    /// Sıradaki vakit.
    public func next(after now: Date) -> PrayerMoment? {
        moments.first { $0.date > now }
    }

    /// Belirli bir andan sonraki vakitler (bildirim planlama için).
    public func upcoming(after now: Date, limit: Int) -> [PrayerMoment] {
        Array(moments.lazy.filter { $0.date > now }.prefix(limit))
    }

    /// Tablonun son vakti; veri tazeliği kontrolü için.
    public var lastMoment: Date? { moments.last?.date }

    static func makeDate(day: String, time: String, calendar: Calendar) -> Date? {
        let dayParts = day.split(separator: "-").compactMap { Int($0) }
        let timeParts = time.split(separator: ":").compactMap { Int($0) }
        guard dayParts.count == 3, timeParts.count == 2,
              (0...23).contains(timeParts[0]), (0...59).contains(timeParts[1]) else { return nil }
        let components = DateComponents(
            year: dayParts[0], month: dayParts[1], day: dayParts[2],
            hour: timeParts[0], minute: timeParts[1]
        )
        return calendar.date(from: components)
    }
}
