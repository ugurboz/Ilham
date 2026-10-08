import Foundation
import PrayerTimesKit

/// Vakitler ekranının belirli bir andaki görünümü. Saf hesaplanır; görünüm her dakika yeniden üretir.
struct TimesSnapshot {
    struct Row: Identifiable, Equatable {
        let prayer: Prayer
        let time: String
        let isCurrent: Bool

        var id: Prayer { prayer }
    }

    let today: DayTimes?
    let current: PrayerMoment?
    let next: PrayerMoment?
    let rows: [Row]
    let timeZone: TimeZone

    init(schedule: PrayerSchedule, now: Date) {
        let today = schedule.dayTimes(at: now)
        let timeZone = today?.timeZone ?? PrayerSchedule.turkeyTimeZone
        let current = schedule.current(at: now)
        self.today = today
        self.current = current
        self.next = schedule.next(after: now)
        self.timeZone = timeZone

        // Gece yarısından imsaka kadar "şu anki vakit" dünkü yatsıdır; bugünün listesinde vurgulanmaz.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let startOfToday = calendar.startOfDay(for: now)
        let currentToday = current.flatMap { $0.date >= startOfToday ? $0.prayer : nil }

        rows = today.map { day in
            Prayer.allCases.map { Row(prayer: $0, time: day.time(for: $0), isCurrent: $0 == currentToday) }
        } ?? []
    }

    /// Vaktin ilçe saatine göre "HH:mm" gösterimi.
    func timeText(for moment: PrayerMoment) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: Self.locale, timeZone: timeZone)
        style.calendar = Calendar(identifier: .gregorian)
        return moment.date.formatted(style)
    }

    /// "7 Ekim 2026 Çarşamba · 26 Rebîülâhir 1448"; hicri tarih veride yoksa yalnızca miladi.
    func dateText(for now: Date) -> String {
        let gregorian = now.formatted(Date.FormatStyle(date: .complete, time: .omitted, locale: Self.locale, timeZone: timeZone))
        guard let hijri = today?.hijriDate else { return gregorian }
        return "\(gregorian) · \(hijri.formatted)"
    }

    static let locale = Locale(identifier: "tr_TR")
}
