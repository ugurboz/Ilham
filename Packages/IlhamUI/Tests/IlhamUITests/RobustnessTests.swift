import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct RobustnessTests {
    @Test func unpublishedDistrictShowsPickerPromptUntilAnotherIsChosen() async {
        let store = makeStore()
        let client = onlineClient()
        let model = makeModel(store: store, client: client)
        await model.start()
        #expect(await model.selectDistrict(kadikoy))
        client.setNotFound("9551.json") // Kadıköy yayından kalktı
        client.set("manifest.json", manifest(version: "v2", catalogSha: sha(catalogData)))
        _ = await model.refresh(force: true)
        #expect(model.isDistrictUnpublished)
        guard case .ready = model.displayState else { Issue.record("kayıtlı vakitler gösterilmeye devam etmeli"); return }
        #expect(await model.selectDistrict(istanbul))
        #expect(!model.isDistrictUnpublished)
    }

    @Test func backgroundRefreshSchedulesFromCacheBeforeTheNetwork() async {
        let store = makeStore()
        let client = onlineClient()
        await makeModel(store: store, client: client).start() // önceki çalıştırma: tablo diskte
        // Uygulama arka planda yeni süreçte uyandı; ağ yavaş.
        let notifications = FakeNotifications()
        let model = makeModel(store: store, client: client, notifications: notifications)
        client.set("manifest.json", manifest(version: "v2", catalogSha: sha(catalogData)))
        client.hold("manifest.json")
        let refresh = Task { await model.performBackgroundRefresh() }
        await waitUntil { client.isWaiting("manifest.json") }
        #expect(await notifications.lastPlan?.isEmpty == false) // ağ beklenirken kuyruk kurulmuş
        client.release("manifest.json")
        _ = await refresh.value
    }
}
