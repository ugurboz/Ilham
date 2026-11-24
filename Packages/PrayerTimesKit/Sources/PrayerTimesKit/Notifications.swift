import CoreKit
import Foundation
import UserNotifications

extension Prayer {
    public var displayName: String {
        switch self {
        case .imsak: "İmsak"
        case .gunes: "Güneş"
        case .ogle: "Öğle"
        case .ikindi: "İkindi"
        case .aksam: "Akşam"
        case .yatsi: "Yatsı"
        }
    }

    /// Her vakit için SF Symbol (uygulama, widget ve saat aynısını kullanır).
    public var symbolName: String {
        switch self {
        case .imsak: "moon.stars"
        case .gunes: "sunrise"
        case .ogle: "sun.max"
        case .ikindi: "sun.min"
        case .aksam: "sunset"
        case .yatsi: "moon"
        }
    }
}

/// Bildirim sesi. Uygulamaya ait sesler `Library/Sounds` altına kopyalanır (bkz. `NotificationSoundLibrary`).
///
/// iOS'ta bildirim titreşimi yalnızca sesi olan bildirimde çalar; telefon sessize alınmışsa da (Ayarlar > Sesler ve
/// Dokunuş > "Sessiz modda dokunuş" açıkken) titreşir. `vibrate` bu yüzden duyulmayan bir ses dosyası kullanır.
public enum NotificationSound: String, Codable, CaseIterable, Sendable {
    case ezan, standard, zil, esinti, damla, kristal, vibrate, silent

    public var displayName: String {
        switch self {
        case .ezan: "Ezan (ney, Hicaz)"
        case .standard: "iPhone varsayılanı"
        case .zil: "Zil"
        case .esinti: "Esinti"
        case .damla: "Damla"
        case .kristal: "Kristal"
        case .vibrate: "Yalnızca titreşim"
        case .silent: "Sessiz (titreşim de yok)"
        }
    }

    /// Kısa özet (Ayarlar listesindeki satır).
    public var shortName: String {
        switch self {
        case .ezan: "Ezan"
        case .vibrate: "Titreşim"
        case .silent: "Sessiz"
        default: displayName
        }
    }

    /// Ön hatırlatmada çalınacak ses: uzun ezan motifi "vakte 10 dakika" için uygun değil, kısa zil çalar.
    public var reminderSound: NotificationSound {
        self == .ezan ? .zil : self
    }

    /// `Library/Sounds` altındaki dosya adı; `nil` ise sistem sesi ya da sessiz.
    public var fileName: String? {
        switch self {
        case .standard, .silent: nil
        case .vibrate: "ilham-titresim.caf"
        default: "ilham-\(rawValue).caf"
        }
    }

    /// Bilinmeyen (ileride eklenmiş) bir değer okunursa varsayılan sese düşülür; ayar dosyası kaybolmaz.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = NotificationSound(rawValue: raw) ?? .standard
    }
}

/// Tek bir vaktin bildirim ayarı.
public struct PrayerNotificationSetting: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var sound: NotificationSound
    /// Vakitten kaç dakika önce ayrıca hatırlatılacağı; `nil` ise hatırlatma yok.
    public var reminderMinutes: Int?

    public init(isEnabled: Bool, sound: NotificationSound = .standard, reminderMinutes: Int? = nil) {
        self.isEnabled = isEnabled
        self.sound = sound
        self.reminderMinutes = reminderMinutes
    }

    /// Ayarlar'da sunulan "vakitten önce" seçenekleri (dakika).
    public static let reminderChoices = [5, 10, 15, 20, 30, 45, 60]
}

/// Kullanıcının bildirim tercihleri. App Group'ta tutulur.
public struct NotificationPreferences: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 2
    public static let fileName = "notification-preferences.json"

    /// `Prayer.rawValue` -> ayar. Kaydı olmayan vakit varsayılana düşer.
    public var settings: [String: PrayerNotificationSetting]
    /// Vakit bildiriminin metnine kısa bir ayet/hadis eklensin mi.
    public var includesContent: Bool
    /// Kandil, bayram ve Ramazan gibi dini günlerde sabah bildirim gönderilsin mi.
    public var notifiesReligiousDays: Bool
    /// Günlük hedef tamamlanmadıysa akşam nazik hatırlatma.
    public var remindsDailyGoal: Bool
    /// Cuma günü öğleden bir saat önce "Hayırlı Cumalar" hatırlatması.
    public var remindsFriday: Bool

    public init(settings: [Prayer: PrayerNotificationSetting], includesContent: Bool = true, notifiesReligiousDays: Bool = true,
                remindsDailyGoal: Bool = true, remindsFriday: Bool = true) {
        self.settings = Dictionary(uniqueKeysWithValues: settings.map { ($0.key.rawValue, $0.value) })
        self.includesContent = includesContent
        self.notifiesReligiousDays = notifiesReligiousDays
        self.remindsDailyGoal = remindsDailyGoal
        self.remindsFriday = remindsFriday
    }

    private enum CodingKeys: String, CodingKey {
        case settings, includesContent, notifiesReligiousDays, remindsDailyGoal, remindsFriday
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        settings = try container.decode([String: PrayerNotificationSetting].self, forKey: .settings)
        includesContent = try container.decodeIfPresent(Bool.self, forKey: .includesContent) ?? true
        notifiesReligiousDays = try container.decodeIfPresent(Bool.self, forKey: .notifiesReligiousDays) ?? true
        remindsDailyGoal = try container.decodeIfPresent(Bool.self, forKey: .remindsDailyGoal) ?? true
        remindsFriday = try container.decodeIfPresent(Bool.self, forKey: .remindsFriday) ?? true
    }

    public init(enabledPrayers: Set<Prayer>, includesContent: Bool = true, sound: NotificationSound = .standard) {
        self.init(settings: Dictionary(uniqueKeysWithValues: Prayer.allCases.map {
            ($0, PrayerNotificationSetting(isEnabled: enabledPrayers.contains($0), sound: sound))
        }), includesContent: includesContent)
    }

    public func setting(for prayer: Prayer) -> PrayerNotificationSetting {
        settings[prayer.rawValue]
            ?? PrayerNotificationSetting(isEnabled: Self.defaultEnabled.contains(prayer), sound: Self.defaultSound)
    }

    public mutating func update(_ prayer: Prayer, _ change: (inout PrayerNotificationSetting) -> Void) {
        var value = setting(for: prayer)
        change(&value)
        settings[prayer.rawValue] = value
    }

    public var enabledPrayers: Set<Prayer> {
        Set(Prayer.allCases.filter { setting(for: $0).isEnabled })
    }

    static let defaultEnabled: Set<Prayer> = [.imsak, .ogle, .ikindi, .aksam, .yatsi]

    /// Yeni kurulumlarda vakit bildiriminin sesi. Kayıtlı tercihi olan kullanıcının seçimi değişmez.
    public static let defaultSound: NotificationSound = .ezan

    /// Varsayılan: 5 vakit (güneş ezan vakti değildir), ezan sesi, ön hatırlatma yok, içerik açık.
    public static let `default` = NotificationPreferences(enabledPrayers: defaultEnabled, sound: defaultSound)

    /// Şema 1 dosyasındaki açık vakitler korunur (bkz. `migrate`); dosya yoksa varsayılan.
    public static func load(from store: AppGroupStore) -> NotificationPreferences {
        store.load(NotificationPreferences.self, from: fileName) ?? .default
    }

    /// Şema 1: yalnızca açık vakitler vardı.
    public static func migrate(fromSchemaVersion version: Int, value: Data) throws -> NotificationPreferences? {
        guard version == LegacyNotificationPreferencesV1.currentSchemaVersion else { return nil }
        let legacy = try JSONDecoder().decode(LegacyNotificationPreferencesV1.self, from: value)
        return NotificationPreferences(enabledPrayers: legacy.enabledPrayers)
    }
}

/// Şema 1: yalnızca açık vakitler.
struct LegacyNotificationPreferencesV1: VersionedStorable {
    static let currentSchemaVersion = 1
    var enabledPrayers: Set<Prayer>
}

public struct PlannedNotification: Sendable, Equatable {
    public let identifier: String
    public let fireDate: Date
    public let title: String
    public let body: String
    public let sound: NotificationSound
    /// Vakit bildirimleri "zamana duyarlı"dır: Odak modlarında da gelir.
    public let isTimeSensitive: Bool
    /// Bildirim üzerindeki butonlar (`NotificationPlanner.prayerCategory` vb.); `nil` ise buton yok.
    public let categoryIdentifier: String?
    /// Butona basılınca hangi vaktin hangi gün işaretleneceği ("prayer", "day").
    public let userInfo: [String: String]

    public init(identifier: String, fireDate: Date, title: String, body: String, sound: NotificationSound = .standard,
                isTimeSensitive: Bool = false, categoryIdentifier: String? = nil, userInfo: [String: String] = [:]) {
        self.identifier = identifier
        self.fireDate = fireDate
        self.title = title
        self.body = body
        self.sound = sound
        self.isTimeSensitive = isTimeSensitive
        self.categoryIdentifier = categoryIdentifier
        self.userInfo = userInfo
    }
}

/// Hangi bildirimlerin kurulacağını hesaplayan saf mantık.
///
/// iOS en fazla 64 bekleyen yerel bildirime izin verir (fazlasını sessizce düşürür). 63 yer öncelik sırasıyla
/// doldurulur, 1 yer "uygulamayı aç" hatırlatmasına kalır:
/// 1. vakit bildirimleri ve ön hatırlatmaları zaman sırasıyla, kapsanan süre olabildiğince uzun olsun diye;
/// 2. dini gün, Cuma ve günlük hedef bildirimleri yalnızca bu sürenin içindeyse ve yer kaldıysa.
/// Kapsam bir vakit bildiriminde biter; vaktini kaybetmiş tek başına bir ön hatırlatma kurulmaz.
/// Uygulama her açıldığında / arka planda yenilendiğinde kuyruk ileri kaydırılır (rolling).
public enum NotificationPlanner {
    public static let identifierPrefix = "ilham."
    public static let maxPendingNotifications = 63
    static let refreshReminderIdentifier = "ilham.refresh-reminder"
    /// "Uygulamayı aç" hatırlatması son vakit bildiriminden bu kadar önce gelir: kullanıcının açmak için bir günü olur.
    public static let refreshReminderLead: TimeInterval = 24 * 60 * 60

    /// Vakit bildirimindeki butonlar: yalnızca "Kıldım" ya da "Kıldım" + "Bir kaza kıldım".
    public static let prayerCategory = "ilham.prayer"
    public static let prayerWithKazaCategory = "ilham.prayer.kaza"
    public static let prayedAction = "ilham.prayed"
    public static let kazaAction = "ilham.kaza"
    public static let prayerInfoKey = "prayer"
    public static let dayInfoKey = "day"

    /// Dini gün bildiriminin ilçe saatiyle saati.
    public static let religiousDayHour = 10

    /// - Parameters:
    ///   - snippets: vakit bildirimine eklenebilecek kısa metinler; seçim bildirim saatine göre sabittir.
    ///   - religiousSnippets: dini güne özel kısa metin (ör. Kadir Gecesi için ilgili hadis).
    public static func plan(
        schedule: PrayerSchedule,
        districtName: String,
        preferences: NotificationPreferences,
        now: Date,
        snippets: [String] = [],
        religiousSnippets: [ReligiousDay: String] = [:],
        religiousDays: [ReligiousDayOccurrence]? = nil,
        extra: [PlannedNotification] = [],
        offersKazaAction: Bool = false
    ) -> [PlannedNotification] {
        let locale = Locale(identifier: "tr_TR")
        let moments = schedule.moments.filter { $0.date > now && preferences.setting(for: $0.prayer).isEnabled }

        var core: [PlannedNotification] = []
        for moment in moments {
            let setting = preferences.setting(for: moment.prayer)
            let name = moment.prayer.displayName
            var body = "\(districtName) için \(name.lowercased(with: locale)) vakti girdi."
            if preferences.includesContent, !snippets.isEmpty {
                let index = Int(moment.date.timeIntervalSince1970 / 60) % snippets.count
                body += "\n\n" + snippets[index]
            }
            core.append(PlannedNotification(
                identifier: "\(identifierPrefix)\(moment.prayer.rawValue).\(Int(moment.date.timeIntervalSince1970))",
                fireDate: moment.date,
                title: name,
                body: body,
                sound: setting.sound,
                isTimeSensitive: true,
                categoryIdentifier: moment.prayer == .gunes ? nil : (offersKazaAction ? prayerWithKazaCategory : prayerCategory),
                userInfo: moment.prayer == .gunes ? [:] : [prayerInfoKey: moment.prayer.rawValue, dayInfoKey: moment.day]
            ))
            if let reminder = reminder(for: moment, setting: setting, districtName: districtName, now: now) {
                core.append(reminder)
            }
        }
        core.sort { $0.fireDate < $1.fireDate }
        guard let dataEnd = core.last?.fireDate else { return [] }

        var secondary: [PlannedNotification] = []
        if preferences.notifiesReligiousDays {
            secondary += religiousDayNotifications(schedule: schedule, now: now, until: dataEnd, snippets: religiousSnippets,
                                                   occurrences: religiousDays ?? ReligiousCalendar.occurrences(in: schedule.days))
        }
        if preferences.remindsFriday {
            secondary += fridayReminders(schedule: schedule, districtName: districtName, now: now, until: dataEnd,
                                         sound: preferences.setting(for: .ogle).sound.reminderSound)
        }
        secondary += extra.filter { $0.fireDate > now && $0.fireDate <= dataEnd }
        secondary.sort { $0.fireDate < $1.fireDate }

        var planned = fill(core: core, secondary: secondary, capacity: maxPendingNotifications)
        guard let lastPrayer = planned.last(where: isPrayerNotification)?.fireDate else { return [] }

        // Kuyruk biterse kullanıcı sessizce bildirimsiz kalmasın. Hatırlatma son vakitten bir gün önce gelir ki
        // uygulamayı açmaya vakit kalsın; kapsam bir günden kısaysa son vakitten hemen sonra. Odak modlarında da
        // gelir (zamana duyarlı): kaçarsa sonrasında hiç vakit bildirimi gelmez. Hep listenin sonundadır.
        let early = lastPrayer.addingTimeInterval(-refreshReminderLead)
        planned.append(PlannedNotification(
            identifier: refreshReminderIdentifier,
            fireDate: early > now.addingTimeInterval(60 * 60) ? early : lastPrayer.addingTimeInterval(60),
            title: "Vakit bildirimleri duraklayacak",
            body: "Bildirimlerin devam etmesi için İlham'ı açın.",
            isTimeSensitive: true
        ))
        return planned
    }

    /// Ezan bildirimi mi (ön hatırlatma, dini gün, hedef değil).
    static func isPrayerNotification(_ notification: PlannedNotification) -> Bool {
        notification.isTimeSensitive && notification.identifier != refreshReminderIdentifier
    }

    /// `core`'un en uzun önekini (kendi kapsamındaki ikincil bildirimlerle birlikte) kapasiteye sığdırır.
    /// Kapsam son sığan vakit bildiriminde kesilir; ondan sonraki ön hatırlatma ve ikincil bildirimler atılır.
    static func fill(core: [PlannedNotification], secondary: [PlannedNotification], capacity: Int) -> [PlannedNotification] {
        var used = 0
        var secondaryTaken = 0
        var coreTaken = 0
        var lastPrayerIndex: Int?
        for (index, item) in core.enumerated() {
            var needed = 1
            var next = secondaryTaken
            while next < secondary.count, secondary[next].fireDate <= item.fireDate {
                next += 1
                needed += 1
            }
            guard used + needed <= capacity else { break }
            used += needed
            secondaryTaken = next
            coreTaken = index + 1
            if isPrayerNotification(item) { lastPrayerIndex = index }
        }
        guard let lastPrayerIndex else { return [] }
        let horizon = core[lastPrayerIndex].fireDate
        let kept = core[..<min(coreTaken, lastPrayerIndex + 1)]
        let extras = secondary[..<secondaryTaken].filter { $0.fireDate <= horizon }
        return (kept + extras).sorted { $0.fireDate < $1.fireDate }
    }
}

extension NotificationPlanner {
    /// Vakitten önce hatırlatma (ayarlıysa ve henüz geçmediyse).
    static func reminder(for moment: PrayerMoment, setting: PrayerNotificationSetting, districtName: String,
                         now: Date) -> PlannedNotification? {
        guard let minutes = setting.reminderMinutes, minutes > 0 else { return nil }
        let fireDate = moment.date.addingTimeInterval(-Double(minutes) * 60)
        guard fireDate > now else { return nil }
        let name = moment.prayer.displayName
        return PlannedNotification(
            identifier: "\(identifierPrefix)\(moment.prayer.rawValue).before\(minutes).\(Int(moment.date.timeIntervalSince1970))",
            fireDate: fireDate,
            title: "\(name) vaktine \(minutes) dakika",
            body: "\(districtName) için \(name.lowercased(with: Locale(identifier: "tr_TR"))) vakti \(TurkishSuffix.attach(.locative, to: moment.localTime)) giriyor.",
            sound: setting.sound.reminderSound
        )
    }
}

extension NotificationPlanner {
    /// Vakit bildirimlerinin kapsadığı süre içindeki dini günler; aynı güne düşenler tek bildirimde birleşir.
    static func religiousDayNotifications(schedule: PrayerSchedule, now: Date, until horizon: Date,
                                          snippets: [ReligiousDay: String],
                                          occurrences: [ReligiousDayOccurrence]) -> [PlannedNotification] {
        let byDate = Dictionary(grouping: occurrences, by: \.date)
        return schedule.days.compactMap { day -> PlannedNotification? in
            guard let occurrences = byDate[day.date], !occurrences.isEmpty,
                  let fireDate = PrayerSchedule.makeDate(day: day.date, time: String(format: "%02d:00", religiousDayHour),
                                                         timeZone: day.timeZone),
                  fireDate > now, fireDate <= horizon
            else { return nil }
            let days = occurrences.map(\.day)
            let title = days.map(\.title).joined(separator: " · ")
            var body = days.contains(where: \.isNight)
                ? "Bu gece \(days.first(where: \.isNight)?.title ?? title). Hayırlı geceler."
                : "Bugün \(title)."
            if let snippet = days.lazy.compactMap({ snippets[$0] }).first {
                body += "\n\n" + snippet
            }
            return PlannedNotification(identifier: "\(identifierPrefix)gun.\(day.date)", fireDate: fireDate, title: title, body: body)
        }
    }
}

/// `UNUserNotificationCenter` üzerinde kuyruğu kuran ince katman.
public struct NotificationScheduler: Sendable {
    public init() {}

    public func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// Bekleyen kuyruğu verilen listeye getirir (bkz. `NotificationQueueSync`). Başka kaynaklı bildirimlere dokunmaz.
    public func sync(with planned: [PlannedNotification]) async throws {
        try await NotificationQueueSync.apply(planned, to: SystemNotificationCenter(), now: Date())
    }

    static func content(for sound: NotificationSound) -> UNNotificationSound? {
        switch sound {
        case .silent: nil
        case .standard: .default
        default:
            #if os(watchOS)
            // watchOS dosyadan ses yüklemez; saat bildirim kurmaz zaten (iPhone'dakiler yansır).
            .default
            #else
            sound.fileName.map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default
            #endif
        }
    }

    /// Vakit bildirimlerindeki butonları kaydeder. Uygulama açılışında bir kez çağrılır.
    public func registerCategories() {
        let prayed = UNNotificationAction(identifier: NotificationPlanner.prayedAction, title: "Kıldım", options: [])
        let kaza = UNNotificationAction(identifier: NotificationPlanner.kazaAction, title: "Bir kaza kıldım", options: [])
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: NotificationPlanner.prayerCategory, actions: [prayed], intentIdentifiers: []),
            UNNotificationCategory(identifier: NotificationPlanner.prayerWithKazaCategory, actions: [prayed, kaza], intentIdentifiers: []),
        ])
    }

    public func removeAll() async {
        let center = UNUserNotificationCenter.current()
        let ours = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(NotificationPlanner.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)
    }
}
