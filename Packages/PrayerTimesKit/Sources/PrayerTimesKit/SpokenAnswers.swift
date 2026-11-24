import CoreKit
import Foundation

/// Siri ve Kestirmeler'in sesli/yazılı cevapları. Saf mantık: aynı durumdan aynı cümle (test edilebilir).
public enum SpokenAnswers {
    /// "Öğle ezanı 12:58'de, 1 saat 20 dakika sonra."
    public static func nextPrayer(_ state: PrayerDisplayState, now: Date) -> String {
        switch state {
        case let .maintenance(message):
            return message ?? "Vakitler şu an gösterilemiyor."
        case .noData:
            return "Vakitler henüz indirilmedi. İlham'ı internete bağlıyken açın."
        case let .ready(timetable, schedule, _):
            guard let next = schedule.next(after: now) else { return "Vakit verisi bitti. İlham'ı açın." }
            let district = DistrictCatalog.District.titleCased(
                timetable.districtName, turkish: timetable.countryId == DistrictCatalog.District.turkeyCountryId)
            let what = next.prayer == .gunes ? "Güneş doğuşu" : "\(next.prayer.displayName) ezanı"
            return "\(district) için \(what) \(TurkishSuffix.attach(.locative, to: next.localTime)), "
                + "\(duration(from: now, to: next.date)) sonra."
        }
    }

    /// Ramazan'da iftar ya da sahur; dışında kısa bir açıklama ve sıradaki vakit.
    public static func iftar(_ state: PrayerDisplayState, now: Date) -> String {
        guard case let .ready(_, schedule, _) = state else { return nextPrayer(state, now: now) }
        guard let status = Ramadan.status(in: schedule, at: now) else {
            return "Şu an Ramazan değil. " + nextPrayer(state, now: now)
        }
        let remaining = duration(from: now, to: status.target)
        switch status.phase {
        case .fasting:
            return "İftar \(TurkishSuffix.attach(.locative, to: status.iftarTime)), \(remaining) sonra. "
                + "Ramazan'ın \(status.fastDay). günü."
        case .sahur:
            return "Sahur imsakla, \(TurkishSuffix.attach(.locative, to: status.imsakTime)) bitiyor; \(remaining) var."
        }
    }

    /// "1 saat 20 dakika", "45 dakika", "1 dakikadan az".
    static func duration(from start: Date, to end: Date) -> String {
        let minutes = Int((end.timeIntervalSince(start) / 60).rounded(.down))
        guard minutes >= 1 else { return "1 dakikadan az" }
        let hours = minutes / 60, rest = minutes % 60
        switch (hours, rest) {
        case (0, _): return "\(rest) dakika"
        case (_, 0): return "\(hours) saat"
        default: return "\(hours) saat \(rest) dakika"
        }
    }
}
