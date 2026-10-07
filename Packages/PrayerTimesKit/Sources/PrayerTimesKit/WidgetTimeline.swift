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
        horizon: Int = 12
    ) -> (entries: [PrayerWidgetSnapshot], reloadAt: Date) {
        switch state {
        case .maintenance(let message):
            return ([PrayerWidgetSnapshot(date: now, districtName: nil, status: .maintenance(message: message))],
                    now.addingTimeInterval(60 * 60))
        case .noData:
            return ([PrayerWidgetSnapshot(date: now, districtName: nil, status: .noData)], now.addingTimeInterval(60 * 60))
        case let .ready(timetable, schedule, _):
            let name = DistrictCatalog.District.titleCased(
                timetable.districtName, turkish: timetable.countryId == DistrictCatalog.District.turkeyCountryId
            )
            var entries: [PrayerWidgetSnapshot] = []
            // Şimdi + sonraki `horizon` vakit sınırı.
            let boundaries = [now] + schedule.upcoming(after: now, limit: horizon).map(\.date)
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
            // Gece yarısı tarih değişir (bugünün satırı); 6 saatten seyrek de yenilenmesin.
            let reloadAt = min(boundaries.last ?? now, now.addingTimeInterval(6 * 60 * 60))
            return (entries, reloadAt)
        }
    }
}
