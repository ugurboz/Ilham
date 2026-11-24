import ContentKit
import CoreKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct AppModelTests {
    // MARK: - Başlangıç ve seed

    @Test func offlineFirstLaunchShowsIstanbulSeed() async {
        // 2026-10-07 06:00 İstanbul: seed bu günü kapsar.
        let notifications = FakeNotifications()
        let model = makeModel(client: FakeClient(), notifications: notifications, now: Date(timeIntervalSince1970: 1_791_342_000))
        await model.start()
        guard case .ready = model.displayState else { Issue.record("seed ile vakit gösterilmeli"); return }
        #expect(model.districtName == "İstanbul")
        #expect(model.refreshErrorMessage != nil) // çevrimdışı, engelleyici olmayan uyarı
        #expect(await notifications.lastPlan?.isEmpty == false)
    }

    @Test func reconnectingSyncsSilentlyOnlyWhenNeeded() async {
        let client = FakeClient()
        let model = makeModel(client: client, now: Date(timeIntervalSince1970: 1_791_342_000))
        await model.connectivityRestored()
        #expect(client.requestCount("manifest.json") == 0) // başlamadan önce bir şey yapmaz
        await model.start()
        let afterStart = client.requestCount("manifest.json")
        #expect(model.refreshErrorMessage != nil)
        // Bağlantı geldi: son deneme başarısız olduğu için uyarı göstermeden arka planda yeniden denenir.
        await model.connectivityRestored()
        #expect(client.requestCount("manifest.json") == afterStart + 1)

        // Son yenileme başarılıysa ve veri yeterliyse bağlantı gelişi ağa gitmez.
        let fresh = onlineClient()
        let synced = makeModel(client: fresh)
        await synced.start()
        let count = fresh.requestCount("manifest.json")
        await synced.connectivityRestored()
        #expect(fresh.requestCount("manifest.json") == count)
    }

    @Test func startRefreshesAndSchedulesWithoutSunrise() async {
        let notifications = FakeNotifications()
        let model = makeModel(notifications: notifications)
        await model.start()
        #expect(model.refreshErrorMessage == nil)
        let all = await notifications.lastPlan ?? []
        #expect(all.count <= 64) // iOS sınırı
        let plan = all.filter { !$0.identifier.contains(".hedef.") } // akşam hatırlatmaları hariç
        #expect(plan.count > 36) // eskiden 7 gün (35 + yenileme); artık kuyruk kapasiteye kadar dolar
        #expect(!plan.contains { $0.title == Prayer.gunes.displayName })
        #expect(plan.first?.title == Prayer.ogle.displayName) // 06:00'da güneş geçilir, sıradaki öğle
    }

    @Test func reminderAndContentSettingsReachThePlan() async {
        let notifications = FakeNotifications()
        let store = makeStore()
        let model = makeModel(store: store, notifications: notifications)
        model.contentItems = [ContentItem(id: "h-1", kind: .hadith, arabic: nil, turkish: "Kısa metin.", reference: "Buhârî, 1",
                                          attribution: "Sahîh-i Buhârî")]
        await model.start()
        await model.setReminderMinutes(10, for: .ogle)
        let plan = await notifications.lastPlan ?? []
        #expect(plan.contains { $0.title == "Öğle vaktine 10 dakika" })
        #expect(plan.first { $0.title == Prayer.ogle.displayName }?.body.contains("“Kısa metin.” (Buhârî, 1)") == true)
        #expect(makeModel(store: store).notificationSetting(for: .ogle).reminderMinutes == 10)

        await model.setNotificationIncludesContent(false)
        #expect(!(await notifications.lastPlan ?? []).contains { $0.body.contains("Kısa metin") })
    }

    @Test func startIsIdempotent() async {
        let notifications = FakeNotifications()
        let model = makeModel(notifications: notifications)
        await model.start()
        await model.start()
        #expect(await notifications.replaced.count == 1)
    }

    // MARK: - Bildirim kararları

    @Test func killSwitchRemovesAllNotifications() async {
        let client = onlineClient()
        let notifications = FakeNotifications()
        let model = makeModel(client: client, notifications: notifications)
        await model.start()
        #expect(await notifications.replaced.count == 1)
        let removedBefore = await notifications.removeAllCount

        client.set("manifest.json", manifest(version: "v2", killSwitch: true))
        #expect(await model.refresh())
        guard case .maintenance("Bakımdayız") = model.displayState else { Issue.record("bakım modu bekleniyordu"); return }
        #expect(await notifications.removeAllCount == removedBefore + 1)
    }

    @Test func noDataRemovesAllNotifications() {
        let decision = AppModel.notificationDecision(
            for: .noData, districtName: "İstanbul", preferences: .default, authorization: .authorized, now: futureNow
        )
        #expect(decision == .removeAll)
    }

    @Test func deniedPermissionRemovesAllNotifications() async {
        let notifications = FakeNotifications(status: .denied)
        let model = makeModel(notifications: notifications)
        await model.start()
        #expect(await notifications.replaced.isEmpty)
        #expect(await notifications.removeAllCount == 1) // aynı karar tekrar uygulanmaz
        await model.sceneBecameActive()
        #expect(await notifications.removeAllCount == 1)
    }

    @Test func allPrayersDisabledRemovesAll() async {
        let notifications = FakeNotifications()
        let model = makeModel(notifications: notifications)
        await model.start()
        let removedBefore = await notifications.removeAllCount
        for prayer in Prayer.allCases {
            await model.setNotification(prayer, enabled: false)
        }
        #expect(await notifications.removeAllCount == removedBefore + 1)
    }

    @Test func enablingSunrisePersistsAndReschedules() async {
        let store = makeStore()
        let notifications = FakeNotifications()
        let model = makeModel(store: store, notifications: notifications)
        await model.start()
        await model.setNotification(.gunes, enabled: true)

        #expect(model.isNotificationEnabled(for: .gunes))
        let saved = store.load(NotificationPreferences.self, from: NotificationPreferences.fileName)
        #expect(saved?.enabledPrayers.contains(.gunes) == true)
        #expect(await notifications.lastPlan?.contains { $0.title == Prayer.gunes.displayName } == true)
        #expect(makeModel(store: store).isNotificationEnabled(for: .gunes))
    }

    @Test func enablingNotificationAsksPermissionOnce() async {
        let notifications = FakeNotifications(status: .notDetermined)
        let model = makeModel(notifications: notifications)
        await model.start()
        #expect(await notifications.replaced.isEmpty)

        await model.setNotification(.gunes, enabled: true)
        #expect(await notifications.requestCount == 1)
        #expect(model.notificationAuthorization == .authorized)
        #expect(await notifications.replaced.count == 1)
    }

    // MARK: - Tanıtım

    @Test func onboardingIsShownOnceAndRequestsPermission() async {
        let store = makeStore()
        let notifications = FakeNotifications(status: .notDetermined)
        let model = makeModel(store: store, notifications: notifications)
        #expect(model.isOnboardingPresented)

        await model.completeOnboarding()
        #expect(model.isOnboardingPresented == false)
        #expect(await notifications.requestCount == 1)
        #expect(makeModel(store: store).isOnboardingPresented == false)
    }

    // MARK: - Konum ve ilçe

    @Test func locationSelectsDistrictAndRefreshes() async {
        let notifications = FakeNotifications()
        let model = makeModel(notifications: notifications, location: FakeLocation(.success(kadikoy)))
        await model.start()

        #expect(await model.useCurrentLocation())
        #expect(model.selection == DistrictSelection(districtId: 9551, origin: .location))
        #expect(model.districtName == "Kadıköy")
        #expect(model.cityName == "İstanbul")
        #expect(model.locationState == .succeeded(districtName: "Kadıköy"))
        #expect(await notifications.lastPlan?.first?.body.hasPrefix("Kadıköy") == true)
    }

    @Test func locationPermissionDeniedKeepsIstanbul() async {
        let model = makeModel(location: FakeLocation(.failure(LocationResolveError.permissionDenied)))
        await model.start()
        #expect(await model.useCurrentLocation() == false)
        #expect(model.locationState == .failed(.permissionDenied))
        #expect(model.selection == .fallback)
    }

    @Test func offlineLocationFindsDistrictButKeepsIstanbul() async {
        // Katalog uygulamaya gömülü olduğundan çevrimdışı da ilçe bulunur; vakitler inemeyince İstanbul korunur.
        let model = makeModel(client: FakeClient(), location: FakeLocation(.success(kadikoy)))
        await model.start()
        #expect(await model.useCurrentLocation() == false)
        #expect(model.locationState == .failed(.downloadFailed))
        #expect(model.selection == .fallback)
    }

    @Test func failedDistrictSwitchKeepsPreviousDistrict() async {
        let client = onlineClient()
        let notifications = FakeNotifications()
        let model = makeModel(client: client, notifications: notifications)
        await model.start()
        client.set("9551.json", nil)
        let replacedBefore = await notifications.replaced.count

        #expect(await model.selectDistrict(kadikoy) == false)
        guard case .ready = model.displayState else { Issue.record("önceki vakitler korunmalı"); return }
        #expect(model.selection.districtId == DistrictSelection.istanbulDistrictId)
        #expect(model.districtName == "İstanbul")
        #expect(model.refreshErrorMessage != nil)
        #expect(await notifications.replaced.count == replacedBefore)
    }

    @Test func locationDownloadFailureIsReportedAndKeepsOnboardingOpen() async {
        let client = onlineClient()
        let model = makeModel(client: client, location: FakeLocation(.success(kadikoy)))
        await model.start()
        client.set("9551.json", nil)

        #expect(await model.useCurrentLocation() == false)
        #expect(model.locationState == .failed(.downloadFailed))
        #expect(model.selection == .fallback)
        #expect(model.districtName == "İstanbul")
        #expect(model.isOnboardingPresented)
    }

    @Test func timetableOfAnotherDistrictIsNotShownUnderNewSelection() async throws {
        let store = makeStore()
        await makeModel(store: store).start() // İstanbul tablosu önbellekte
        try store.save(DistrictSelection(districtId: 9551, origin: .manual), to: DistrictSelection.fileName)

        let reopened = makeModel(store: store, client: FakeClient())
        guard case .noData = reopened.displayState else { Issue.record("eski ilçenin vakitleri gösterilmemeli"); return }
        #expect(reopened.districtName != "İstanbul")
    }

    // MARK: - Arka plan

    @Test func backgroundRefreshReportsSuccess() async {
        let client = onlineClient()
        let model = makeModel(client: client)
        #expect(await model.performBackgroundRefresh())
        client.set("manifest.json", nil)
        #expect(await model.performBackgroundRefresh() == false)
    }

    @Test func staleWarningWhenFewDaysLeft() async {
        // Tablo 2099-10-20'de bitiyor; 10-17'de 3 gün kalır.
        let model = makeModel(now: futureNow.addingTimeInterval(10 * 86_400))
        await model.start()
        #expect(model.isDataStale)
        let fresh = makeModel()
        await fresh.start()
        #expect(fresh.isDataStale == false)
    }

    @Test func expiryBannerOnlyWhenFewDaysLeftAndRefreshFails() async {
        // UX-04: veri azaldı ama sunucuya ulaşıldı → uyarı yok (kullanıcının yapabileceği bir şey yok).
        let client = onlineClient()
        let store = makeStore()
        let model = makeModel(store: store, client: client, now: futureNow.addingTimeInterval(10 * 86_400))
        await model.start()
        #expect(model.isDataStale)
        #expect(model.dataExpiryWarningDays == nil)

        // Yenileme başarısız (çevrimdışı) ve veri azaldı → kalan gün gösterilir.
        client.set("manifest.json", nil)
        _ = await model.refresh(force: true)
        #expect(model.dataExpiryWarningDays == 3)

        // Veri bol olsa bile çevrimdışılık tek başına uyarı göstermez.
        let offline = onlineClient()
        let plenty = makeModel(client: offline)
        await plenty.start()
        offline.set("manifest.json", nil)
        _ = await plenty.refresh(force: true)
        #expect(plenty.refreshErrorMessage != nil)
        #expect(plenty.dataExpiryWarningDays == nil)
    }
}
