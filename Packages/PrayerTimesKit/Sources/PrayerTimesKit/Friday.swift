import CoreKit
import Foundation

/// Cuma günü bilgisi. Cuma namazı öğle vaktinde kılınır; saat ilçenin o günkü öğle vaktidir.
public struct FridayStatus: Equatable, Sendable {
    /// "yyyy-MM-dd" (ilçenin takvimiyle).
    public let date: String
    /// Öğle vakti, "HH:mm".
    public let prayerTime: String
    public let prayerDate: Date

    public func hasPrayerStarted(at now: Date) -> Bool { now >= prayerDate }
}

public enum Friday {
    /// Tablodaki gün Cuma mı (ilçenin takvimiyle; saat dilimi farkı günü değiştirmez).
    public static func isFriday(_ day: DayTimes) -> Bool {
        guard let noon = PrayerSchedule.makeDate(day: day.date, time: "12:00", timeZone: day.timeZone) else { return false }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = day.timeZone
        return calendar.component(.weekday, from: noon) == 6
    }

    /// İlçede bugün Cuma ise gün boyunca döner; değilse `nil`.
    public static func status(in schedule: PrayerSchedule, at now: Date) -> FridayStatus? {
        guard let today = schedule.dayTimes(at: now), isFriday(today),
              let prayerDate = PrayerSchedule.makeDate(day: today, prayer: .ogle) else { return nil }
        return FridayStatus(date: today.date, prayerTime: today.ogle, prayerDate: prayerDate)
    }
}

extension NotificationPlanner {
    /// Cuma hatırlatması öğle vaktinden bu kadar önce gelir: camiye gitmeye vakit kalsın.
    public static let fridayReminderLead: TimeInterval = 60 * 60

    /// `now` ile `horizon` arasındaki Cumalar için "Hayırlı Cumalar" hatırlatması.
    static func fridayReminders(schedule: PrayerSchedule, districtName: String, now: Date, until horizon: Date,
                                sound: NotificationSound) -> [PlannedNotification] {
        schedule.days.filter(Friday.isFriday).compactMap { day -> PlannedNotification? in
            guard let noon = PrayerSchedule.makeDate(day: day, prayer: .ogle) else { return nil }
            let fireDate = noon.addingTimeInterval(-fridayReminderLead)
            guard fireDate > now, fireDate <= horizon else { return nil }
            return PlannedNotification(
                identifier: "\(identifierPrefix)cuma.\(day.date)",
                fireDate: fireDate,
                title: "Hayırlı Cumalar",
                body: "\(districtName) için öğle vakti \(TurkishSuffix.attach(.locative, to: day.ogle)) giriyor; "
                    + "Cuma namazına hazırlanabilirsiniz.",
                sound: sound
            )
        }
    }
}
