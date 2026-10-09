import PrayerTimesKit
import UserNotifications

/// Bildirim merkezinin delegesi: uygulama açıkken de vakit bildirimini gösterir ve bildirimdeki butonları işler.
/// Yalnızca uygulama hedefinde oluşturulur (`UNUserNotificationCenter`, bundle'sız `swift test` ortamında çöker).
public final class NotificationActionHandler: NSObject, UNUserNotificationCenterDelegate, Sendable {
    private let model: AppModel

    @MainActor
    public init(model: AppModel) {
        self.model = model
        super.init()
        UNUserNotificationCenter.current().delegate = self
        NotificationScheduler().registerCategories()
    }

    public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification)
        async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        let info = response.notification.request.content.userInfo
        let prayer = info[NotificationPlanner.prayerInfoKey] as? String
        let day = info[NotificationPlanner.dayInfoKey] as? String
        await MainActor.run { model.handleNotificationAction(action, prayer: prayer, day: day) }
    }
}
