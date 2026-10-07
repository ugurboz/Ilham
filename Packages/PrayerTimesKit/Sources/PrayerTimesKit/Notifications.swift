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

/// Kullanıcının bildirim tercihleri. App Group'ta tutulur.
public struct NotificationPreferences: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "notification-preferences.json"

    public var enabledPrayers: Set<Prayer>

    public init(enabledPrayers: Set<Prayer>) {
        self.enabledPrayers = enabledPrayers
    }

    /// Varsayılan: 5 vakit (güneş ezan vakti değildir).
    public static let `default` = NotificationPreferences(enabledPrayers: [.imsak, .ogle, .ikindi, .aksam, .yatsi])
}

public struct PlannedNotification: Sendable, Equatable {
    public let identifier: String
    public let fireDate: Date
    public let title: String
    public let body: String
}

/// Hangi bildirimlerin kurulacağını hesaplayan saf mantık.
///
/// iOS en fazla 64 bekleyen yerel bildirime izin verir. 35 vakit (7 gün × 5) + 1 "uygulamayı aç" hatırlatması kurulur;
/// uygulama her açıldığında / arka planda yenilendiğinde kuyruk baştan kurulur (rolling).
public enum NotificationPlanner {
    public static let identifierPrefix = "ilham."
    public static let maxPrayerNotifications = 35
    static let refreshReminderIdentifier = "ilham.refresh-reminder"

    public static func plan(
        schedule: PrayerSchedule,
        districtName: String,
        preferences: NotificationPreferences,
        now: Date,
        limit: Int = maxPrayerNotifications
    ) -> [PlannedNotification] {
        let moments = schedule.moments
            .lazy
            .filter { $0.date > now && preferences.enabledPrayers.contains($0.prayer) }
            .prefix(limit)

        var planned: [PlannedNotification] = moments.map { moment in
            PlannedNotification(
                identifier: "\(identifierPrefix)\(moment.prayer.rawValue).\(Int(moment.date.timeIntervalSince1970))",
                fireDate: moment.date,
                title: moment.prayer.displayName,
                body: "\(districtName) için \(moment.prayer.displayName.lowercased(with: Locale(identifier: "tr_TR"))) vakti girdi."
            )
        }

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
            content.sound = .default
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
