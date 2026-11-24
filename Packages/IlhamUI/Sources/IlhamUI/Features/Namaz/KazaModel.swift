import CoreKit
import Foundation
import Observation
import PrayerTimesKit

/// Kaza namazı ve orucu takibi. Veriler yalnızca cihazda (App Group) tutulur.
///
/// Fıkhî esaslar (Diyanet ilmihali): kaza sayıları vakit adedidir (rekat değil); Hanefî mezhebinde vitir vaciptir ve
/// kazası gerekir; kadınlar hayız/nifas günlerinin namazını kaza etmez, orucunu kaza eder.
public struct KazaState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "kaza.json"

    public enum Vakit: String, Codable, CaseIterable, Sendable {
        case sabah, ogle, ikindi, aksam, yatsi, vitir

        public var title: String {
            switch self {
            case .sabah: "Sabah"
            case .ogle: "Öğle"
            case .ikindi: "İkindi"
            case .aksam: "Akşam"
            case .yatsi: "Yatsı"
            case .vitir: "Vitir"
            }
        }

        /// Vakit bildiriminden gelen vakit (güneş ezan vakti değildir).
        public init?(prayer: Prayer) {
            switch prayer {
            case .imsak: self = .sabah
            case .ogle: self = .ogle
            case .ikindi: self = .ikindi
            case .aksam: self = .aksam
            case .yatsi: self = .yatsi
            case .gunes: return nil
            }
        }

        public var note: String {
            switch self {
            case .sabah: "2 rekat farz"
            case .ogle, .ikindi, .yatsi: "4 rekat farz"
            case .aksam: "3 rekat farz"
            case .vitir: "3 rekat vacip (Hanefî)"
            }
        }
    }

    public enum Action: Codable, Equatable, Sendable {
        case prayed(Vakit), fasted, missedFast
    }

    public var isSetUp = false
    public var remaining: [Vakit: Int] = [:]
    public var remainingFasts = 0
    /// Gün anahtarı ("yyyy-MM-dd") -> o gün kılınan kazalar. Son 60 gün tutulur.
    public var prayedByDay: [String: [Vakit: Int]] = [:]
    public var fastedByDay: [String: Int] = [:]
    /// `prayedByDay` ve `fastedByDay`'in tuttuğu gün sayısı.
    static let keptDays = 60
    /// Ramazan'da "tutamadım" denilen günler (aynı gün iki kez eklenmesin).
    public var missedRamadanDays: Set<String> = []
    public var lastAction: Action?
    public var lastActionAt: Date?
    /// Plan: her vakitte kaç kaza.
    public var perVakitPerDay = 1
    /// Ramazan'lara göre girilen kaçırılan oruç günleri (hicri yıl → gün). Boşsa oruç sayısı tahmindir.
    public var missedFastsByYear: [Int: Int] = [:]
    /// Kurulumda girilen bilgiler; "Düzenle" açıldığında aynı tarihler görünsün, hesap varsayılanlardan yapılmasın.
    public var setupInput: SetupInput?
    /// Kurulumdan beri kılınan kazalar (toplam). Tarihler değiştirilip yeniden hesaplanınca kalan = hesap − kılınan.
    public var completed: [Vakit: Int] = [:]
    public var completedFasts = 0

    public struct SetupInput: Codable, Equatable, Sendable {
        public var birth: Date
        public var customPuberty: Date?
        public var start: Date
        public var isFemale: Bool
        public var periodDaysPerMonth: Int
        public var includesVitir: Bool

        public init(birth: Date, customPuberty: Date?, start: Date, isFemale: Bool, periodDaysPerMonth: Int,
                    includesVitir: Bool) {
            self.birth = birth
            self.customPuberty = customPuberty
            self.start = start
            self.isFemale = isFemale
            self.periodDaysPerMonth = periodDaysPerMonth
            self.includesVitir = includesVitir
        }
    }

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case isSetUp, remaining, remainingFasts, prayedByDay, fastedByDay, missedRamadanDays, lastAction, lastActionAt
        case perVakitPerDay, missedFastsByYear, setupInput, completed, completedFasts
    }

    /// Sonradan eklenen alanlar eski dosyalarda yoktur; eksik alan varsayılana düşer, kayıt kaybolmaz.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isSetUp = try c.decodeIfPresent(Bool.self, forKey: .isSetUp) ?? false
        remaining = try c.decodeIfPresent([Vakit: Int].self, forKey: .remaining) ?? [:]
        remainingFasts = try c.decodeIfPresent(Int.self, forKey: .remainingFasts) ?? 0
        prayedByDay = try c.decodeIfPresent([String: [Vakit: Int]].self, forKey: .prayedByDay) ?? [:]
        fastedByDay = try c.decodeIfPresent([String: Int].self, forKey: .fastedByDay) ?? [:]
        missedRamadanDays = try c.decodeIfPresent(Set<String>.self, forKey: .missedRamadanDays) ?? []
        lastAction = try c.decodeIfPresent(Action.self, forKey: .lastAction)
        lastActionAt = try c.decodeIfPresent(Date.self, forKey: .lastActionAt)
        perVakitPerDay = try c.decodeIfPresent(Int.self, forKey: .perVakitPerDay) ?? 1
        missedFastsByYear = try c.decodeIfPresent([Int: Int].self, forKey: .missedFastsByYear) ?? [:]
        setupInput = try c.decodeIfPresent(SetupInput.self, forKey: .setupInput)
        completed = try c.decodeIfPresent([Vakit: Int].self, forKey: .completed) ?? [:]
        completedFasts = try c.decodeIfPresent(Int.self, forKey: .completedFasts) ?? 0
    }
}

/// Kurulumdaki tahmin. Saf ve test edilebilir.
public enum KazaEstimator {
    public struct Input: Sendable, Equatable {
        public var puberty: Date
        public var start: Date
        public var isFemale: Bool
        public var periodDaysPerMonth: Int
        public var includesVitir: Bool

        public init(puberty: Date, start: Date, isFemale: Bool, periodDaysPerMonth: Int, includesVitir: Bool) {
            self.puberty = puberty
            self.start = start
            self.isFemale = isFemale
            self.periodDaysPerMonth = periodDaysPerMonth
            self.includesVitir = includesVitir
        }
    }

    public struct Result: Sendable, Equatable {
        public var perVakit: Int
        public var fasts: Int
    }

    /// Diyanet İslam İlmihali: ergenlik erkeklerde 12–15, kızlarda 9–15 yaş arasında olur; 15 yaşını bitiren, belirti
    /// görülmese de ergen sayılır. Varsayılan buluğ tarihi bu yüzden doğumdan 15 yıl sonrasıdır.
    public static let defaultPubertyAge = 15

    public static func minimumPubertyAge(isFemale: Bool) -> Int { isFemale ? 9 : 12 }

    public static func pubertyDate(birth: Date, age: Int = defaultPubertyAge) -> Date {
        Calendar(identifier: .gregorian).date(byAdding: .year, value: age, to: birth) ?? birth
    }

    /// Kullanıcının girebileceği buluğ tarihi aralığı (bugünden ileri gitmez).
    public static func pubertyRange(birth: Date, isFemale: Bool, now: Date) -> ClosedRange<Date> {
        let upper = min(pubertyDate(birth: birth), now)
        let lower = min(pubertyDate(birth: birth, age: minimumPubertyAge(isFemale: isFemale)), upper)
        return lower...upper
    }

    public static func estimate(_ input: Input) -> Result {
        let days = max(0, Int((input.start.timeIntervalSince(input.puberty) / 86_400).rounded()))
        // Kadınlar hayız günlerinin namazını kaza etmez (ayda ortalama gün × ay sayısı).
        let periodDays = input.isFemale ? Int((Double(days) / 30.44 * Double(min(max(input.periodDaysPerMonth, 0), 15))).rounded()) : 0
        // Buluğdan namaza başlanan güne kadar tamamlanan Ramazanların gün sayısı (29 ya da 30).
        // Hayız günlerinin orucu kaza edilir, düşülmez.
        let fasts = ramadans(after: input.puberty, until: input.start).reduce(0) { $0 + $1.days }
        return Result(perVakit: max(0, days - periodDays), fasts: fasts)
    }

    public struct RamadanYear: Hashable, Sendable {
        /// Hicri yıl (ör. 1440).
        public let hijriYear: Int
        /// Ramazan'ın başladığı miladi gün (Ümmü'l-Kurâ takvimine göre; Diyanet ilanıyla ±1 gün farklı olabilir).
        public let start: Date
        /// Ramazan'ın gün sayısı (29 ya da 30).
        public var days: Int = 30
    }

    /// Buluğ tarihinden sonra başlayıp bugüne kadar tamamlanmış Ramazanlar, eskiden yeniye.
    public static func ramadans(after puberty: Date, until now: Date) -> [RamadanYear] {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current
        guard puberty < now else { return [] }
        let first = hijri.component(.year, from: puberty), last = hijri.component(.year, from: now)
        return (first...last).compactMap { year in
            guard let start = hijri.date(from: DateComponents(year: year, month: 9, day: 1)),
                  let end = hijri.date(from: DateComponents(year: year, month: 10, day: 1)),
                  start >= puberty, end <= now else { return nil }
            let days = Int((end.timeIntervalSince(start) / 86_400).rounded())
            return RamadanYear(hijriYear: year, start: start, days: min(max(days, 29), 30))
        }
    }

    /// Kalan kazaların, her vakitte günde `perDay` kaza ile kaç günde biteceği (en çok kalan vakte göre).
    public static func daysToFinish(remaining: [KazaState.Vakit: Int], perDay: Int) -> Int {
        guard perDay > 0, let most = remaining.values.max(), most > 0 else { return 0 }
        return Int((Double(most) / Double(perDay)).rounded(.up))
    }
}

@MainActor
@Observable
public final class KazaModel {
    public private(set) var state: KazaState
    @ObservationIgnored private let store: AppGroupStore
    @ObservationIgnored private let now: @Sendable () -> Date
    /// Kurulum değişince (bildirimlerdeki "Bir kaza kıldım" butonu açılıp kapansın diye).
    @ObservationIgnored var onSetUp: () -> Void = {}

    public init(store: AppGroupStore, now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.now = now
        state = store.load(KazaState.self, from: KazaState.fileName) ?? KazaState()
    }

    var storeForTests: AppGroupStore { store }

    /// Seçili ilçenin takvimi (AppModel bağlar); vakit tablosu yokken Türkiye.
    @ObservationIgnored var dayCalendar: @MainActor () -> DayCalendar = { .turkey }

    private var todayKey: String { dayCalendar().key(for: now()) }

    public var totalRemaining: Int { state.remaining.values.reduce(0, +) }
    public func todayCount(_ vakit: KazaState.Vakit) -> Int { state.prayedByDay[todayKey]?[vakit] ?? 0 }
    public var todayTotal: Int { state.prayedByDay[todayKey]?.values.reduce(0, +) ?? 0 }
    public var todayFasts: Int { state.fastedByDay[todayKey] ?? 0 }
    public var isTodayRamadanMissed: Bool { state.missedRamadanDays.contains(todayKey) }

    public func finishDate(perDay: Int) -> Date? {
        let days = KazaEstimator.daysToFinish(remaining: state.remaining, perDay: perDay)
        guard days > 0 else { return nil }
        return Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: now())
    }

    /// Kalan sayıları kaydeder. `input` verilirse kurulum bilgileri de saklanır (sonraki düzenlemede geri yüklenir).
    public func setUp(perVakit: [KazaState.Vakit: Int], fasts: Int, missedFastsByYear: [Int: Int]? = nil,
                      input: KazaState.SetupInput? = nil) {
        update { state in
            // Sıfır girilen vakit de saklanır: satırı görünür kalır, vitirin takip edildiği anlaşılır.
            state.remaining = perVakit.mapValues { max(0, $0) }
            state.remainingFasts = max(0, fasts)
            if let missedFastsByYear { state.missedFastsByYear = missedFastsByYear.filter { $0.value > 0 } }
            if let input { state.setupInput = input }
            state.isSetUp = true
        }
        onSetUp()
    }

    /// Kaza takibini tamamen siler; ekran "Başla" haline döner. Geri alınamaz.
    public func reset() {
        update { $0 = KazaState() }
        onSetUp()
    }

    public func pray(_ vakit: KazaState.Vakit) {
        guard (state.remaining[vakit] ?? 0) > 0 else { return }
        let key = todayKey
        update { state in
            state.remaining[vakit, default: 0] -= 1
            state.completed[vakit, default: 0] += 1
            state.prayedByDay[key, default: [:]][vakit, default: 0] += 1
            state.lastAction = .prayed(vakit)
        }
    }

    public func fasted() {
        guard state.remainingFasts > 0 else { return }
        let key = todayKey
        update { state in
            state.remainingFasts -= 1
            state.completedFasts += 1
            state.fastedByDay[key, default: 0] += 1
            state.lastAction = .fasted
        }
    }

    /// Ramazan'da bugünün orucu tutulamadı: kaza orucu bir artar (gün başına bir kez).
    public func missedRamadanFast() {
        let key = todayKey
        guard !state.missedRamadanDays.contains(key) else { return }
        update { state in
            state.remainingFasts += 1
            state.missedRamadanDays.insert(key)
            state.lastAction = .missedFast
        }
    }

    public func undo() {
        guard let action = state.lastAction else { return }
        let key = todayKey
        update { state in
            switch action {
            case let .prayed(vakit):
                state.remaining[vakit, default: 0] += 1
                state.completed[vakit] = max(0, (state.completed[vakit] ?? 0) - 1)
                if let count = state.prayedByDay[key]?[vakit], count > 0 { state.prayedByDay[key]?[vakit] = count - 1 }
            case .fasted:
                state.remainingFasts += 1
                state.completedFasts = max(0, state.completedFasts - 1)
                if let count = state.fastedByDay[key], count > 0 { state.fastedByDay[key] = count - 1 }
            case .missedFast:
                state.remainingFasts = max(0, state.remainingFasts - 1)
                state.missedRamadanDays.remove(key)
            }
            state.lastAction = nil
        }
    }

    public func setPlan(perVakitPerDay: Int) {
        update { $0.perVakitPerDay = min(max(perVakitPerDay, 1), 10) }
    }

    private func update(_ change: (inout KazaState) -> Void) {
        change(&state)
        if state.lastAction != nil { state.lastActionAt = now() }
        // Günlük geçmiş son 60 gün tutulur; iki liste aynı tarihten budanır (eskiden oruç geçmişi kılınan namaz
        // günlerine bağlıydı: yalnız oruç işaretleyen biri tek namaz işaretleyince eski oruç günleri siliniyordu).
        let cutoff = dayCalendar().key(for: now().addingTimeInterval(-Double(KazaState.keptDays) * 86_400))
        state.prayedByDay = state.prayedByDay.filter { $0.key >= cutoff }
        state.fastedByDay = state.fastedByDay.filter { $0.key >= cutoff }
        store.saveReporting(state, to: KazaState.fileName)
    }
}
