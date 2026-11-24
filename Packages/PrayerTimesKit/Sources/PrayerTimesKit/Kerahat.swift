import Foundation

/// Kerâhet (namaz kılınması mekruh) vakitleri.
///
/// Kaynak: Din İşleri Yüksek Kurulu, "Mekruh vakitler hangileridir?" fetvası (Merğînânî, el-Hidâye, 1/42). Mutedil
/// bölgeler için: güneşin doğmasından 40–50 dk sonrasına kadar; öğle vaktinin girmesine yaklaşık 10 dk kala öğleye
/// kadar; güneşin batmasına 40–50 dk kala akşama kadar. Aralığın üst sınırı (50 dk) alınır: kerâhet içinde kalan bir
/// an hiçbir zaman "kılınabilir" gösterilmez. Değerler yaklaşıktır; uygulama bunu metinde belirtir.
public enum Kerahat {
    public enum Kind: String, Sendable, CaseIterable {
        /// Güneş doğarken.
        case sunrise
        /// Güneş tam tepedeyken (öğleden önce).
        case zenith
        /// Güneş batarken (yalnızca o günün ikindisinin farzı kılınabilir).
        case sunset

        public var title: String {
            switch self {
            case .sunrise: "Güneş doğarken"
            case .zenith: "Güneş tam tepedeyken"
            case .sunset: "Güneş batarken"
            }
        }

        /// Kısa hüküm (Hanefî; fetvadaki ifadelerle).
        public var note: String {
            switch self {
            case .sunrise, .zenith:
                "Bu vakitte namaz kılınmaz; kaza ve vitir de kılınamaz."
            case .sunset:
                "Yalnızca o günün ikindi namazının farzı kılınabilir; ikindiyi mazeretsiz bu vakte bırakmak mekruhtur."
            }
        }
    }

    public struct Window: Sendable, Equatable {
        public let kind: Kind
        public let start: Date
        public let end: Date
    }

    public static let sunriseMinutes: TimeInterval = 50
    public static let zenithMinutes: TimeInterval = 10
    public static let sunsetMinutes: TimeInterval = 50

    /// O günün üç kerâhet aralığı, sıralı.
    public static func windows(on day: DayTimes) -> [Window] {
        guard let gunes = PrayerSchedule.makeDate(day: day, prayer: .gunes),
              let ogle = PrayerSchedule.makeDate(day: day, prayer: .ogle),
              let aksam = PrayerSchedule.makeDate(day: day, prayer: .aksam) else { return [] }
        return [
            Window(kind: .sunrise, start: gunes, end: gunes.addingTimeInterval(sunriseMinutes * 60)),
            Window(kind: .zenith, start: ogle.addingTimeInterval(-zenithMinutes * 60), end: ogle),
            Window(kind: .sunset, start: aksam.addingTimeInterval(-sunsetMinutes * 60), end: aksam),
        ]
    }

    /// `date` bir kerâhet aralığındaysa o aralık (yarı açık: [başlangıç, bitiş)).
    public static func current(in schedule: PrayerSchedule, at date: Date) -> Window? {
        guard let day = schedule.dayTimes(at: date) else { return nil }
        return windows(on: day).first { date >= $0.start && date < $0.end }
    }
}
