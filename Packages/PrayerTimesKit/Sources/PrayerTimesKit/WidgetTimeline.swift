import Foundation

/// Widget için tek bir zaman dilimi: `date` anından itibaren `current` vakti içindeyiz, sıradaki `next`.
public struct PrayerWidgetSnapshot: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        case ready(current: PrayerMoment?, next: PrayerMoment, today: DayTimes?)
        case maintenance(message: String?)
        case noData
    }

    public let date: Date
    public let districtName: String?
    public let status: Status
}

/// Widget timeline'ını üretir. Her vakit sınırında yeni bir giriş olur; aradaki geri sayımı
/// `Text(timerInterval:)` sistem tarafında çizer, böylece widget pil tüketmeden saniye saniye ilerler.
public enum WidgetTimelinePlanner {
    /// - Returns: girişler ve WidgetKit'in yeniden timeline isteyeceği an.
    public static func entries(
        for state: PrayerDisplayState,
        now: Date,
        horizon: Int = 12,
        maintenanceUntil: Date? = nil
    ) -> (entries: [PrayerWidgetSnapshot], reloadAt: Date) {
        switch state {
        case .maintenance(let message):
            // Süreli kill-switch'te bitiş anında hemen yeniden çizilsin (vakitler geri gelir).
            let hourLater = now.addingTimeInterval(60 * 60)
            let reloadAt = maintenanceUntil.map { $0 > now ? min($0, hourLater) : hourLater } ?? hourLater
            return ([PrayerWidgetSnapshot(date: now, districtName: nil, status: .maintenance(message: message))], reloadAt)
        case .noData:
            return ([PrayerWidgetSnapshot(date: now, districtName: nil, status: .noData)], now.addingTimeInterval(60 * 60))
        case let .ready(timetable, schedule, _):
            let name = DistrictCatalog.District.titleCased(
                timetable.districtName, turkish: timetable.countryId == DistrictCatalog.District.turkeyCountryId
            )
            var entries: [PrayerWidgetSnapshot] = []
            // Şimdi + sonraki `horizon` vakit sınırı + aradaki yerel gece yarıları (orta widget'taki günün listesi değişsin).
            let prayerBoundaries = schedule.upcoming(after: now, limit: horizon).map(\.date)
            let horizonEnd = prayerBoundaries.last ?? now
            let midnights = schedule.days.compactMap { PrayerSchedule.makeDate(day: $0.date, time: "00:00", timeZone: $0.timeZone) }
                .filter { $0 > now && $0 < horizonEnd }
            let boundaries = [now] + Set(prayerBoundaries + midnights).sorted()
            for boundary in boundaries {
                guard let next = schedule.next(after: boundary) else {
                    entries.append(PrayerWidgetSnapshot(date: boundary, districtName: name, status: .noData))
                    break
                }
                entries.append(PrayerWidgetSnapshot(
                    date: boundary,
                    districtName: name,
                    status: .ready(current: schedule.current(at: boundary), next: next, today: schedule.dayTimes(at: boundary))
                ))
            }
            // 6 saatten seyrek yenilenmesin (kill-switch ve yeni veri kontrolü).
            let reloadAt = min(boundaries.last ?? now, now.addingTimeInterval(6 * 60 * 60))
            return (entries, reloadAt)
        }
    }
}
