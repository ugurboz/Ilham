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
        return sorted[dayIndex(for: date) % sorted.count]
    }

    /// Sabit bir referans günden itibaren geçen gün sayısı.
    func dayIndex(for date: Date) -> Int {
        let reference = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1)) ?? .distantPast
        let start = calendar.startOfDay(for: reference)
        let today = calendar.startOfDay(for: date)
        return max(0, calendar.dateComponents([.day], from: start, to: today).day ?? 0)
    }
}
