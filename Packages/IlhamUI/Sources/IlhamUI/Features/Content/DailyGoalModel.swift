import CoreKit
import Foundation
import Observation
import PrayerTimesKit

/// Günlük hedef ve seri. App Group'ta tutulur.
///
/// Gün, seçili ilçenin takvimine göre "yyyy-MM-dd" (bkz. `DayCalendar`). Hedef: günün ayetini ve hadisini okumak
/// (ikisi de işaretlenince gün tamamlanır, seri bir artar). Vakitler ayrıca işaretlenebilir; seriyi etkilemez.
public struct DailyGoalState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "daily-goal.json"

    public enum Item: String, Codable, CaseIterable, Sendable {
        case verse, hadith
    }

    public struct Day: Codable, Equatable, Sendable {
        public var items: Set<Item> = []
        public var prayers: Set<Prayer> = []

        public var isComplete: Bool { items.isSuperset(of: Item.allCases) }
    }

    /// Gün anahtarı -> o günün işaretleri. Yalnızca son `keptDays` gün saklanır.
    public var days: [String: Day] = [:]

    static let keptDays = 120
}

@MainActor
@Observable
public final class DailyGoalModel {
    public private(set) var state: DailyGoalState
    @ObservationIgnored private let store: AppGroupStore
    @ObservationIgnored private let now: @Sendable () -> Date
    /// Günün tamamlanma durumu değişince (akşam hatırlatmasını kaldırmak/geri koymak için bildirimler yeniden kurulur).
    @ObservationIgnored var onChange: () -> Void = {}
    /// Seçili ilçenin takvimi (AppModel bağlar); vakit tablosu yokken Türkiye.
    @ObservationIgnored var dayCalendar: @MainActor () -> DayCalendar = { .turkey }

    public init(store: AppGroupStore, now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.now = now
        state = store.load(DailyGoalState.self, from: DailyGoalState.fileName) ?? DailyGoalState()
    }

    /// Haftalık noktaların gün adları bu saat dilimiyle yazılır.
    public var timeZone: TimeZone { dayCalendar().timeZone }

    public var today: DailyGoalState.Day { state.days[dayCalendar().key(for: now())] ?? .init() }

    public func isDone(_ item: DailyGoalState.Item) -> Bool { today.items.contains(item) }
    public func isDone(_ prayer: Prayer) -> Bool { today.prayers.contains(prayer) }

    public func toggle(_ item: DailyGoalState.Item) {
        update { day in
            if day.items.contains(item) { day.items.remove(item) } else { day.items.insert(item) }
        }
    }

    public func toggle(_ prayer: Prayer) {
        update { day in
            if day.prayers.contains(prayer) { day.prayers.remove(prayer) } else { day.prayers.insert(prayer) }
        }
    }

    /// Bugün dahil (bugün tamamlandıysa) ardışık tamamlanan gün sayısı. Bugün henüz tamamlanmadıysa seri dünden
    /// sayılır ve bozulmuş sayılmaz.
    public var streak: Int {
        Self.streak(in: state, endingAt: now(), dayCalendar: dayCalendar())
    }

    nonisolated static func streak(in state: DailyGoalState, endingAt date: Date, dayCalendar: DayCalendar = .turkey) -> Int {
        let calendar = dayCalendar.calendar
        var day = date
        if state.days[dayCalendar.key(for: day)]?.isComplete != true {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while state.days[dayCalendar.key(for: day)]?.isComplete == true {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    public struct WeekDay: Sendable {
        public let date: Date
        public let isComplete: Bool
        public let isToday: Bool
        public let isFuture: Bool
    }

    /// Bu haftanın (pazartesiden pazara) günleri: tarih ve tamamlanma.
    public var week: [WeekDay] {
        let dayCalendar = dayCalendar()
        var calendar = dayCalendar.calendar
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: now())
        guard let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        return (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            return WeekDay(date: date, isComplete: state.days[dayCalendar.key(for: date)]?.isComplete == true,
                           isToday: calendar.isDate(date, inSameDayAs: today), isFuture: date > today)
        }
    }

    /// Bildirimdeki "Kıldım" butonu: vakit, bildirimin ait olduğu gün için işaretlenir (geri alınmaz, tekrar basmak etkisizdir).
    public func markPrayed(_ prayer: Prayer, dayKey: String) {
        guard state.days[dayKey]?.prayers.contains(prayer) != true else { return }
        update(key: dayKey) { $0.prayers.insert(prayer) }
    }

    private func update(key: String? = nil, _ change: (inout DailyGoalState.Day) -> Void) {
        let key = key ?? dayCalendar().key(for: now())
        var day = state.days[key] ?? .init()
        let wasComplete = day.isComplete
        change(&day)
        state.days[key] = day
        if state.days.count > DailyGoalState.keptDays {
            let kept = state.days.keys.sorted().suffix(DailyGoalState.keptDays)
            state.days = state.days.filter { kept.contains($0.key) }
        }
        store.saveReporting(state, to: DailyGoalState.fileName)
        // Bildirim kuyruğunu yalnızca günün tamamlanma durumu etkiler (akşam hatırlatması); vakit işaretlerinde
        // 64'lük kuyruğu yeniden hesaplamaya gerek yok.
        if day.isComplete != wasComplete { onChange() }
    }
}
