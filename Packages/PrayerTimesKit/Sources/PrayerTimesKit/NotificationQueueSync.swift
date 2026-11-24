import CryptoKit
import Foundation
import UserNotifications

/// Bekleyen yerel bildirim kuyruğunun soyutlaması (testlerde sahtesi verilir; `UNUserNotificationCenter`
/// bundle'sız `swift test` ortamında çöker).
public protocol PendingNotificationCenter: Sendable {
    /// Bizim (`NotificationPlanner.identifierPrefix`) kurduğumuz bekleyen bildirimler: kimlik → parmak izi.
    func pendingFingerprints() async -> [String: String]
    /// Aynı kimlikte bekleyen bildirim varsa sistem onu yerinde değiştirir.
    func add(_ notification: PlannedNotification, fingerprint: String) async throws
    func remove(identifiers: [String]) async
}

/// Kuyruğu sil-baştan-kur yerine farkla günceller.
///
/// Eski yöntem önce tüm bildirimleri siliyor, sonra tek tek ekliyordu; süreç arada askıya alınırsa (arka plan süresi
/// biterse) kullanıcı bildirimsiz kalıyordu. Şimdi sıra şöyle: eksik ve değişmiş olanlar eklenir (aynı kimlik
/// yerinde değişir), sonra artık istenmeyenler silinir. Her an kuyrukta ya eski ya yeni bildirim vardır.
///
/// iOS en yakın 64 bildirimi tutup fazlasını düşürür: eskiler henüz silinmemişken eklenen ileri tarihli bildirimler
/// düşmüş olabilir. Bu yüzden silmeden sonra kuyruk yeniden okunur ve eksik kalanlar bir kez daha eklenir.
public enum NotificationQueueSync {
    public struct Changes: Equatable, Sendable {
        public let upserts: [PlannedNotification]
        public let removals: [String]
    }

    public static func changes(pending: [String: String], desired: [PlannedNotification]) -> Changes {
        let desiredIDs = Set(desired.map(\.identifier))
        return Changes(
            upserts: desired.filter { pending[$0.identifier] != fingerprint(of: $0) },
            removals: pending.keys.filter { !desiredIDs.contains($0) }.sorted()
        )
    }

    public static func apply(_ desired: [PlannedNotification], to center: any PendingNotificationCenter, now: Date) async throws {
        let future = desired.filter { $0.fireDate > now }
        let changes = changes(pending: await center.pendingFingerprints(), desired: future)
        for notification in changes.upserts {
            try await center.add(notification, fingerprint: fingerprint(of: notification))
        }
        if !changes.removals.isEmpty {
            await center.remove(identifiers: changes.removals)
        }
        let present = await center.pendingFingerprints()
        for notification in future where present[notification.identifier] == nil {
            try await center.add(notification, fingerprint: fingerprint(of: notification))
        }
    }

    /// İçeriğin özeti: ses, metin ya da buton değişince aynı kimlikli bildirim yeniden kurulur.
    public static func fingerprint(of notification: PlannedNotification) -> String {
        let info: String = notification.userInfo
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "&")
        let fields: [String] = [
            notification.identifier,
            String(notification.fireDate.timeIntervalSince1970),
            notification.title,
            notification.body,
            notification.sound.rawValue,
            String(notification.isTimeSensitive),
            notification.categoryIdentifier ?? "",
            info,
        ]
        let digest = SHA256.hash(data: Data(fields.joined(separator: "\u{1F}").utf8))
        return digest.prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    /// Parmak izinin bildirim `userInfo`'sundaki anahtarı.
    public static let fingerprintKey = "ilham.fp"
}

/// `UNUserNotificationCenter` uyarlaması.
struct SystemNotificationCenter: PendingNotificationCenter {
    func pendingFingerprints() async -> [String: String] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        var result: [String: String] = [:]
        for request in requests where request.identifier.hasPrefix(NotificationPlanner.identifierPrefix) {
            result[request.identifier] = request.content.userInfo[NotificationQueueSync.fingerprintKey] as? String ?? ""
        }
        return result
    }

    func add(_ notification: PlannedNotification, fingerprint: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = NotificationScheduler.content(for: notification.sound)
        #if os(iOS)
        if notification.isTimeSensitive { content.interruptionLevel = .timeSensitive }
        #endif
        if let category = notification.categoryIdentifier { content.categoryIdentifier = category }
        var info: [String: String] = notification.userInfo
        info[NotificationQueueSync.fingerprintKey] = fingerprint
        content.userInfo = info

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: notification.fireDate)
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: notification.identifier, content: content, trigger: trigger))
    }

    func remove(identifiers: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }
}
