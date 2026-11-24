import Foundation

/// Kullanıcının "gün"ü: gün anahtarları ("yyyy-MM-dd") ve gece yarısı sınırları seçili ilçenin saat dilimiyle hesaplanır.
///
/// Kıldım işaretleri, günlük hedef, günün içeriği ve sabit mesajın "bugün gizle"si aynı takvimi kullanır. Yurt dışındaki
/// bir ilçede (ör. Berlin, yatsı 23:30) Türkiye günü bir saat erken döner ve işaret ertesi güne yazılırdı.
/// Anahtar biçimi değişmez; Türkiye'deki ilçeler için sonuç eskisiyle aynıdır (geçiş gerekmez).
public struct DayCalendar: Sendable, Equatable {
    public let timeZone: TimeZone

    /// Vakit tablosu yokken (ilk açılış, bakım) kullanılan takvim.
    public static let turkey = DayCalendar(timeZone: PrayerSchedule.turkeyTimeZone)

    public init(timeZone: TimeZone) {
        self.timeZone = timeZone
    }

    public var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// "yyyy-MM-dd" (tek biçim; anahtar dosyaları bu biçime bağlıdır, değiştirme).
    public static func isoKey(year: Int, month: Int, day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// "yyyy-MM-dd"
    public func key(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return Self.isoKey(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }
}

extension PrayerSchedule {
    /// `now` anında ilçenin takvimi: bugünün satırındaki ofset (yaz saati günlük satırda tutulur). Tablonun dışında
    /// en yakın satırın ofseti, tablo boşsa Türkiye.
    public func dayCalendar(at now: Date) -> DayCalendar {
        if let today = dayTimes(at: now) { return DayCalendar(timeZone: today.timeZone) }
        let nearest = (moments.first.map { now < $0.date } ?? true) ? days.first : days.last
        return nearest.map { DayCalendar(timeZone: $0.timeZone) } ?? .turkey
    }
}
