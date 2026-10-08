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
}

/// Bildirim sesi. iOS yerel bildirimlerinde özel ses dosyası olmadan sistem sesi ya da sessiz seçilebilir.
public enum NotificationSound: String, Codable, CaseIterable, Sendable {
    case standard, silent

    public var displayName: String {
        switch self {
        case .standard: "Standart ses"
        case .silent: "Sessiz"
        }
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

    public init(settings: [Prayer: PrayerNotificationSetting], includesContent: Bool = true) {
        self.settings = Dictionary(uniqueKeysWithValues: settings.map { ($0.key.rawValue, $0.value) })
        self.includesContent = includesContent
    }

    public init(enabledPrayers: Set<Prayer>, includesContent: Bool = true) {
        self.init(settings: Dictionary(uniqueKeysWithValues: Prayer.allCases.map {
            ($0, PrayerNotificationSetting(isEnabled: enabledPrayers.contains($0)))
        }), includesContent: includesContent)
    }

    public func setting(for prayer: Prayer) -> PrayerNotificationSetting {
        settings[prayer.rawValue] ?? PrayerNotificationSetting(isEnabled: Self.defaultEnabled.contains(prayer))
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

    /// Varsayılan: 5 vakit (güneş ezan vakti değildir), standart ses, ön hatırlatma yok, içerik açık.
    public static let `default` = NotificationPreferences(enabledPrayers: defaultEnabled)

    /// Şema 2 okunamazsa şema 1 dosyasındaki açık vakitler korunur.
    public static func load(from store: AppGroupStore) -> NotificationPreferences {
        if let current = store.load(NotificationPreferences.self, from: fileName) { return current }
        if let legacy = store.load(LegacyNotificationPreferencesV1.self, from: fileName) {
            return NotificationPreferences(enabledPrayers: legacy.enabledPrayers)
        }
        return .default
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
    public let isSilent: Bool

    public init(identifier: String, fireDate: Date, title: String, body: String, isSilent: Bool = false) {
        self.identifier = identifier
        self.fireDate = fireDate
        self.title = title
        self.body = body
        self.isSilent = isSilent
    }
}

/// Hangi bildirimlerin kurulacağını hesaplayan saf mantık.
///
/// iOS en fazla 64 bekleyen yerel bildirime izin verir. En fazla 35 vakit (varsayılanla 7 gün × 5) ve bunların
/// ön hatırlatmaları kurulur; toplam 63'ü geçmez, 1 yer "uygulamayı aç" hatırlatmasına kalır.
/// Uygulama her açıldığında / arka planda yenilendiğinde kuyruk baştan kurulur (rolling).
public enum NotificationPlanner {
    public static let identifierPrefix = "ilham."
    public static let maxPrayerNotifications = 35
    public static let maxPendingNotifications = 63
    static let refreshReminderIdentifier = "ilham.refresh-reminder"

    /// - Parameter snippets: vakit bildirimine eklenebilecek kısa metinler; seçim bildirim saatine göre sabittir.
    public static func plan(
        schedule: PrayerSchedule,
        districtName: String,
        preferences: NotificationPreferences,
        now: Date,
        snippets: [String] = [],
        limit: Int = maxPrayerNotifications
    ) -> [PlannedNotification] {
        let locale = Locale(identifier: "tr_TR")
        let moments = schedule.moments
            .lazy
            .filter { $0.date > now && preferences.setting(for: $0.prayer).isEnabled }
            .prefix(limit)

        var planned: [PlannedNotification] = []
        for moment in moments {
            let setting = preferences.setting(for: moment.prayer)
            let name = moment.prayer.displayName
            var body = "\(districtName) için \(name.lowercased(with: locale)) vakti girdi."
            if preferences.includesContent, !snippets.isEmpty {
                let index = Int(moment.date.timeIntervalSince1970 / 60) % snippets.count
                body += "\n\n" + snippets[index]
            }
            planned.append(PlannedNotification(
                identifier: "\(identifierPrefix)\(moment.prayer.rawValue).\(Int(moment.date.timeIntervalSince1970))",
                fireDate: moment.date,
                title: name,
                body: body,
                isSilent: setting.sound == .silent
            ))
            if let minutes = setting.reminderMinutes, minutes > 0 {
                let fireDate = moment.date.addingTimeInterval(-Double(minutes) * 60)
                if fireDate > now {
                    planned.append(PlannedNotification(
                        identifier: "\(identifierPrefix)\(moment.prayer.rawValue).before\(minutes)."
                            + "\(Int(moment.date.timeIntervalSince1970))",
                        fireDate: fireDate,
                        title: "\(name) vaktine \(minutes) dakika",
                        body: "\(districtName) için \(name.lowercased(with: locale)) vakti \(moment.localTime)'de giriyor.",
                        isSilent: setting.sound == .silent
                    ))
                }
            }
        }
        planned.sort { $0.fireDate < $1.fireDate }
        if planned.count > maxPendingNotifications { planned = Array(planned.prefix(maxPendingNotifications)) }

        // Kuyruk biterse kullanıcı sessizce bildirimsiz kalmasın: son bildirimden sonra bir hatırlatma.
        if let last = planned.last {
            planned.append(PlannedNotification(
                identifier: refreshReminderIdentifier,
                fireDate: last.fireDate.addingTimeInterval(60 * 60),
                title: "Vakit bildirimleri duraklayacak",
                body: "Bildirimlerin devam etmesi için İlham'ı açın."
            ))
        }
        return planned
    }
}

/// `UNUserNotificationCenter` üzerinde kuyruğu kuran ince katman.
public struct NotificationScheduler: Sendable {
    public init() {}

    public func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// Bizim kurduğumuz bekleyen bildirimleri silip verilen listeyi kurar. Başka kaynaklı bildirimlere dokunmaz.
    public func replaceAll(with planned: [PlannedNotification]) async throws {
        let center = UNUserNotificationCenter.current()
        let ours = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(NotificationPlanner.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        for notification in planned {
            let content = UNMutableNotificationContent()
            content.title = notification.title
            content.body = notification.body
            content.sound = notification.isSilent ? nil : .default
            var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: notification.fireDate)
            components.calendar = calendar
            components.timeZone = calendar.timeZone
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try await center.add(UNNotificationRequest(identifier: notification.identifier, content: content, trigger: trigger))
        }
    }

    public func removeAll() async {
        let center = UNUserNotificationCenter.current()
        let ours = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(NotificationPlanner.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)
    }
}
