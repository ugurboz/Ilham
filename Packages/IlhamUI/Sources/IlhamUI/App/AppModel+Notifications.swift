import ContentKit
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
        now: Date,
        snippets: [String] = [],
        religiousSnippets: [ReligiousDay: String] = [:],
        religiousDays: [ReligiousDayOccurrence]? = nil,
        extra: [PlannedNotification] = [],
        offersKazaAction: Bool = false
    ) -> NotificationDecision {
        guard authorization == .authorized, case let .ready(_, schedule, _) = state else { return .removeAll }
        let planned = NotificationPlanner.plan(
            schedule: schedule,
            districtName: districtName,
            preferences: preferences,
            now: now,
            snippets: snippets,
            religiousSnippets: religiousSnippets,
            religiousDays: religiousDays,
            extra: extra,
            offersKazaAction: offersKazaAction
        )
        return planned.isEmpty ? .removeAll : .replace(planned)
    }

    /// Mevcut duruma göre kuyruğu kurar. Karar bir öncekiyle aynıysa sistem çağrısı yapılmaz.
    ///
    /// Tüm çağrılar tek bir zincirde sırayla çalışır (eşitleme adımları iç içe geçmesin).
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
        // Aynı tetikleyiciler (açılış, yenileme, ilçe değişimi, arka plan) Ramazan geri sayımını da günceller.
        await RamadanLiveActivity.sync(state: displayState, districtName: districtName, now: now())
        watchSync?.push(state: displayState, now: now())
    }

    private func applyNotificationDecision() async {
        let decision = Self.notificationDecision(
            for: displayState,
            districtName: districtName,
            preferences: notificationPreferences,
            authorization: notificationAuthorization,
            now: now(),
            snippets: Self.notificationSnippets(from: contentItems),
            religiousSnippets: ReligiousDayContent.snippets(from: contentItems),
            religiousDays: religiousDays,
            extra: notificationPreferences.remindsDailyGoal
                ? Self.dailyGoalReminders(now: now(), todayComplete: dailyGoal.today.isComplete, dayCalendar: dayCalendar) : [],
            offersKazaAction: kaza.state.isSetUp && kaza.totalRemaining > 0
        )
        guard decision != lastNotificationDecision else { return }
        switch decision {
        case .removeAll:
            await notificationScheduling.removeAll()
            lastNotificationDecision = decision
        case let .replace(planned):
            do {
                try await notificationScheduling.sync(with: planned)
                lastNotificationDecision = decision
            } catch {
                lastNotificationDecision = nil // bir dahaki fırsatta yeniden denensin
            }
        }
    }

    /// Günlük hedef hatırlatmaları: önümüzdeki günlerde 21:00 (ilçe saati). Bugünün hedefi tamamlandıysa bugünkü
    /// atlanır; işaretleme değişince kuyruk yeniden kurulur. Yalnızca 3 gün: 64'lük kuyrukta yer vakit
    /// bildirimlerine kalsın (uygulama açıldıkça ileri kayar).
    nonisolated static func dailyGoalReminders(now: Date, todayComplete: Bool, days: Int = 3,
                                               dayCalendar: DayCalendar = .turkey) -> [PlannedNotification] {
        let calendar = dayCalendar.calendar
        let today = calendar.startOfDay(for: now)
        return (0..<days).compactMap { offset -> PlannedNotification? in
            if offset == 0 && todayComplete { return nil }
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fire = calendar.date(bySettingHour: 21, minute: 0, second: 0, of: day), fire > now else { return nil }
            return PlannedNotification(
                identifier: "\(NotificationPlanner.identifierPrefix)hedef.\(dayCalendar.key(for: day))",
                fireDate: fire,
                title: "Günün ayeti ve hadisi",
                body: "Bugünün ayeti ve hadisi seni bekliyor. Okuyup işaretleyince serin devam eder.",
                sound: .silent
            )
        }
    }

    public func setDailyGoalReminder(_ enabled: Bool) async {
        var preferences = notificationPreferences
        preferences.remindsDailyGoal = enabled
        updatePreferences(preferences)
        await rescheduleNotifications()
    }

    /// Veri hattının yayınladığı (kontrol edilmiş) dini günler; henüz indirilmediyse `nil`.
    public var religiousDays: [ReligiousDayOccurrence]? { repository.cachedReligiousDays }

    /// Bildirimde okunabilecek kısalıkta ayet/hadisler: "metin" (kaynak).
    nonisolated static func notificationSnippets(from items: [ContentItem], maxLength: Int = 180) -> [String] {
        items
            .filter { $0.turkish.count <= maxLength }
            .sorted { $0.id < $1.id }
            .map { "\u{201C}\($0.turkish)\u{201D} (\($0.reference))" }
    }

    /// Bir vaktin bildirimini açar/kapatır; açarken izin henüz sorulmadıysa ister.
    public func setNotification(_ prayer: Prayer, enabled: Bool) async {
        var preferences = notificationPreferences
        preferences.update(prayer) { $0.isEnabled = enabled }
        updatePreferences(preferences)
        if enabled, notificationAuthorization == .notDetermined {
            await requestNotificationPermission()
        } else {
            await rescheduleNotifications()
        }
    }

    public func isNotificationEnabled(for prayer: Prayer) -> Bool {
        notificationPreferences.setting(for: prayer).isEnabled
    }

    public func notificationSetting(for prayer: Prayer) -> PrayerNotificationSetting {
        notificationPreferences.setting(for: prayer)
    }

    public func setNotificationSound(_ sound: NotificationSound, for prayer: Prayer) async {
        var preferences = notificationPreferences
        preferences.update(prayer) { $0.sound = sound }
        updatePreferences(preferences)
        await rescheduleNotifications()
    }

    public func setNotificationSoundForAll(_ sound: NotificationSound) async {
        var preferences = notificationPreferences
        for prayer in Prayer.allCases { preferences.update(prayer) { $0.sound = sound } }
        updatePreferences(preferences)
        await rescheduleNotifications()
    }

    /// `nil`: ön hatırlatma kapalı.
    public func setReminderMinutes(_ minutes: Int?, for prayer: Prayer) async {
        var preferences = notificationPreferences
        preferences.update(prayer) { $0.reminderMinutes = minutes }
        updatePreferences(preferences)
        await rescheduleNotifications()
    }

    public func setRemindsFriday(_ enabled: Bool) async {
        var preferences = notificationPreferences
        preferences.remindsFriday = enabled
        updatePreferences(preferences)
        await rescheduleNotifications()
    }

    public func setNotifiesReligiousDays(_ enabled: Bool) async {
        var preferences = notificationPreferences
        preferences.notifiesReligiousDays = enabled
        updatePreferences(preferences)
        await rescheduleNotifications()
    }

    public func setNotificationIncludesContent(_ includesContent: Bool) async {
        var preferences = notificationPreferences
        preferences.includesContent = includesContent
        updatePreferences(preferences)
        await rescheduleNotifications()
    }

    /// Sistem izin penceresini gösterir, sonucu okur ve kuyruğu yeniden kurar.
    public func requestNotificationPermission() async {
        _ = try? await notificationScheduling.requestAuthorization()
        notificationAuthorization = await notificationScheduling.authorizationStatus()
        await rescheduleNotifications()
    }

    private func updatePreferences(_ preferences: NotificationPreferences) {
        notificationPreferences = preferences
        store.saveReporting(preferences, to: NotificationPreferences.fileName)
    }
}

extension AppModel {
    /// Vakit bildirimindeki butona basıldı: vakit o gün için işaretlenir ya da o vaktin bir kazası düşülür.
    public func handleNotificationAction(_ action: String, prayer rawPrayer: String?, day: String?) {
        guard let rawPrayer, let prayer = Prayer(rawValue: rawPrayer) else { return }
        switch action {
        case NotificationPlanner.prayedAction:
            dailyGoal.markPrayed(prayer, dayKey: day ?? dayCalendar.key(for: now()))
        case NotificationPlanner.kazaAction:
            if let vakit = KazaState.Vakit(prayer: prayer) { kaza.pray(vakit) }
        default:
            break
        }
    }
}
