import Foundation

/// Tarihe bağlı deterministik "günün içeriği" seçimi.
/// Aynı gün için app ve widget her zaman aynı kaydı gösterir; rastgelelik veya ağ yok.
public struct DailyContentPicker: Sendable {
    private let calendar: Calendar

    public init(timeZone: TimeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    public func pick(from items: [ContentItem], on date: Date) -> ContentItem? {
        guard !items.isEmpty else { return nil }
        let sorted = items.sorted { $0.id < $1.id } // dosya sırası değişse de sonuç sabit kalsın
        // Ardışık günlerde aynı sureden ayet gelmesin: adım, eleman sayısıyla aralarında asal olduğundan
        // her kayıt `count` günde bir kez gösterilir (tam permütasyon).
        let step = Self.coprimeStep(for: sorted.count)
        return sorted[(dayIndex(for: date) % sorted.count) * step % sorted.count]
    }

    static func coprimeStep(for count: Int) -> Int {
        guard count > 2 else { return 1 }
        var step = max(1, Int(Double(count) * 0.381_966)) // altın oran: kayıtları listeye dengeli yayar
        while gcd(step, count) != 1 { step += 1 }
        return step
    }

    private static func gcd(_ lhs: Int, _ rhs: Int) -> Int {
        rhs == 0 ? lhs : gcd(rhs, lhs % rhs)
    }

    /// Sabit bir referans günden itibaren geçen gün sayısı.
    func dayIndex(for date: Date) -> Int {
        let reference = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1)) ?? .distantPast
        let start = calendar.startOfDay(for: reference)
        let today = calendar.startOfDay(for: date)
        return max(0, calendar.dateComponents([.day], from: start, to: today).day ?? 0)
    }
}
