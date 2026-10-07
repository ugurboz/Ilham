import Foundation
import PrayerTimesKit

/// Bildirim kuyruğu için verilen karar. Saf hesaplanır ki test edilebilsin.
enum NotificationDecision: Equatable, Sendable {
    /// Bizim kurduğumuz tüm bekleyen bildirimler silinir.
    case removeAll
    /// Kuyruk verilen liste ile baştan kurulur.
    case replace([PlannedNotification])
}

extension AppModel {
    /// Bakım, veri yokluğu veya izin yokluğunda kuyruk boşaltılır; aksi halde planlayıcının listesi kurulur.
    nonisolated static func notificationDecision(
        for state: PrayerDisplayState,
        districtName: String,
        preferences: NotificationPreferences,
        authorization: NotificationAuthorization,
        now: Date
    ) -> NotificationDecision {
        guard authorization == .authorized, case let .ready(_, schedule, _) = state else { return .removeAll }
        let planned = NotificationPlanner.plan(
            schedule: schedule,
            districtName: districtName,
            preferences: preferences,
            now: now
        )
        return planned.isEmpty ? .removeAll : .replace(planned)
    }

    /// Mevcut duruma göre kuyruğu kurar. Karar bir öncekiyle aynıysa sistem çağrısı yapılmaz.
    ///
    /// Tüm çağrılar tek bir zincirde sırayla çalışır (sil-sonra-ekle adımları iç içe geçmesin).
    /// Karar, sırası geldiğinde güncel durumdan hesaplanır; böylece son çağrı her zaman en son durumu yansıtır.
    func rescheduleNotifications() async {
        let previous = notificationTask
        let task = Task {
            await previous?.value
            await applyNotificationDecision()
        }
        notificationTask = task
        await task.value
        if notificationTask == task { notificationTask = nil }
    }

    private func applyNotificationDecision() async {
        let decision = Self.notificationDecision(
            for: displayState,
            districtName: districtName,
            preferences: notificationPreferences,
            authorization: notificationAuthorization,
            now: now()
        )
        guard decision != lastNotificationDecision else { return }
        switch decision {
        case .removeAll:
            await notificationScheduling.removeAll()
            lastNotificationDecision = decision
        case let .replace(planned):
            do {
                try await notificationScheduling.replaceAll(with: planned)
                lastNotificationDecision = decision
            } catch {
                lastNotificationDecision = nil // bir dahaki fırsatta yeniden denensin
            }
        }
    }

    /// Bir vaktin bildirimini açar/kapatır; açarken izin henüz sorulmadıysa ister.
    public func setNotification(_ prayer: Prayer, enabled: Bool) async {
        var preferences = notificationPreferences
        if enabled {
            preferences.enabledPrayers.insert(prayer)
        } else {
            preferences.enabledPrayers.remove(prayer)
        }
        updatePreferences(preferences)
        if enabled, notificationAuthorization == .notDetermined {
            await requestNotificationPermission()
        } else {
            await rescheduleNotifications()
        }
    }

    public func isNotificationEnabled(for prayer: Prayer) -> Bool {
        notificationPreferences.enabledPrayers.contains(prayer)
    }

    /// Sistem izin penceresini gösterir, sonucu okur ve kuyruğu yeniden kurar.
    public func requestNotificationPermission() async {
        _ = try? await notificationScheduling.requestAuthorization()
        notificationAuthorization = await notificationScheduling.authorizationStatus()
        await rescheduleNotifications()
    }

    private func updatePreferences(_ preferences: NotificationPreferences) {
        notificationPreferences = preferences
        try? store.save(preferences, to: NotificationPreferences.fileName)
    }
}
