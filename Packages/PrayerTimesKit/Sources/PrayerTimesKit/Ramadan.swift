import Foundation

/// Ramazan: oruç durumu (sahur/iftar geri sayımı) ve imsakiye. Ay, Diyanet'in tabloda ilan ettiği hicri tarihten
/// okunur, hesaplanmaz. Sahur imsak vaktinde biter, iftar akşam ezanıyladır.
public enum Ramadan {
    public static let hijriMonth = 9

    public struct Status: Sendable, Equatable {
        public enum Phase: Sendable, Equatable {
            /// İmsaktan önce: sahur bekleniyor (iftardan sonraki gece de bu evrededir).
            case sahur
            /// İmsakla akşam arası: iftar bekleniyor.
            case fasting
        }

        public let phase: Phase
        /// Söz konusu orucun Ramazan'daki günü (Diyanet hicri günü).
        public let fastDay: Int
        /// O orucun günü ("yyyy-MM-dd").
        public let date: String
        /// Sahur için imsak, oruç için akşam anı.
        public let target: Date
        /// Geri sayımın başladığı an (ilerleme çubuğu için): oruçta imsak, sahurda önceki günün akşamı (biliniyorsa).
        public let start: Date?
        /// O günün imsak ve akşam saati, tablodaki haliyle ("05:37").
        public let imsakTime: String
        public let iftarTime: String
    }

    /// `now` anındaki Ramazan durumu; Ramazan değilse ya da ilk sahurun gecesi değilse `nil`.
    public static func status(in schedule: PrayerSchedule, at now: Date) -> Status? {
        let days = schedule.days
        guard let today = schedule.dayTimes(at: now), let index = days.firstIndex(of: today),
              let imsak = PrayerSchedule.makeDate(day: today, prayer: .imsak),
              let aksam = PrayerSchedule.makeDate(day: today, prayer: .aksam)
        else { return nil }
        let previousAksam = index > 0 ? PrayerSchedule.makeDate(day: days[index - 1], prayer: .aksam) : nil

        if now < imsak {
            return make(.sahur, day: today, target: imsak, start: previousAksam)
        }
        if now < aksam {
            return make(.fasting, day: today, target: aksam, start: imsak)
        }
        guard index + 1 < days.count, let nextImsak = PrayerSchedule.makeDate(day: days[index + 1], prayer: .imsak)
        else { return nil }
        return make(.sahur, day: days[index + 1], target: nextImsak, start: aksam)
    }

    private static func make(_ phase: Status.Phase, day: DayTimes, target: Date, start: Date?) -> Status? {
        guard let hijri = day.hijriDate, hijri.month == hijriMonth else { return nil }
        return Status(phase: phase, fastDay: hijri.day, date: day.date, target: target, start: start,
                      imsakTime: day.imsak, iftarTime: day.aksam)
    }

    /// Tablodaki ilk (bugün süren ya da sıradaki) Ramazan'ın günleri. Veri yıllık tablo geldikçe tamamlanır.
    public static func imsakiye(in days: [DayTimes], from todayISO: String?) -> [DayTimes] {
        var block: [DayTimes] = []
        for day in days {
            if day.hijriDate?.month == hijriMonth {
                block.append(day)
            } else if let last = block.last {
                // Bugünden önce biten Ramazan (ör. tablonun başındaki dünkü kayıt) atlanır.
                if todayISO.map({ last.date >= $0 }) ?? true { return block }
                block = []
            }
        }
        if let last = block.last, todayISO.map({ last.date >= $0 }) ?? true { return block }
        return []
    }

    /// İmsakiye eksiksiz mi: 1 Ramazan'dan başlıyor ve ardından Şevval geliyor.
    public static func isComplete(_ imsakiye: [DayTimes], in days: [DayTimes]) -> Bool {
        guard let first = imsakiye.first?.hijriDate, first.day == 1, let last = imsakiye.last,
              let index = days.firstIndex(of: last), index + 1 < days.count
        else { return false }
        return days[index + 1].hijriDate?.month == hijriMonth % 12 + 1
    }
}
