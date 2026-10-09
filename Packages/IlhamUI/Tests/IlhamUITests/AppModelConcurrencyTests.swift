import CoreKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

/// Çakışan çağrıların (yenileme, ilçe seçimi, bildirim kurulumu) sırası ve son durumu.
@MainActor
struct AppModelConcurrencyTests {
    @Test func forcedRefreshIsNotLostWhenJoiningNonForcedRefresh() async {
        let client = onlineClient()
        let model = makeModel(client: client)
        await model.start()
        let timetableFetches = client.requestCount("9541.json")

        client.hold("manifest.json")
        let normal = Task { await model.refresh() }
        await waitUntil { client.isWaiting("manifest.json") }
        let releaser = Task { client.release("manifest.json") } // zorlamalı çağrı katıldıktan sonra çalışır
        #expect(await model.refresh(force: true))
        await releaser.value

        #expect(await normal.value)
        // Zorlamasız yenileme sürüm aynı diye tabloyu indirmez; zorlamalı olan indirmeli.
        #expect(client.requestCount("9541.json") == timetableFetches + 1)
        #expect(model.isRefreshing == false)
    }

    @Test func lastRequestedDistrictWins() async {
        let client = onlineClient()
        let notifications = FakeNotifications()
        let model = makeModel(client: client, notifications: notifications)
        await model.start()

        client.hold("9551.json")
        let first = Task { await model.selectDistrict(kadikoy) }
        await waitUntil { client.isWaiting("9551.json") }
        let releaser = Task { client.release("9551.json") }
        #expect(await model.selectDistrict(istanbul))
        await releaser.value

        #expect(await first.value == false) // geç biten ilk seçim uygulanmaz
        #expect(model.selection.districtId == DistrictSelection.istanbulDistrictId)
        #expect(model.repository.selection.districtId == DistrictSelection.istanbulDistrictId)
        #expect(model.districtName == "İstanbul")
        #expect(model.isRefreshing == false)
        #expect(await notifications.lastPlan?.first?.body.hasPrefix("İstanbul") == true)
    }

    @Test func supersededQueuedSelectionNeverHitsNetwork() async {
        let client = onlineClient()
        let model = makeModel(client: client)
        await model.start()
        let istanbulFetches = client.requestCount("9541.json")

        client.hold("9551.json")
        let first = Task { await model.selectDistrict(kadikoy) }
        await waitUntil { client.isWaiting("9551.json") }
        let second = Task { await model.selectDistrict(istanbul) }
        await waitUntil { model.selectionGeneration == 2 }
        let releaser = Task { client.release("9551.json") }
        #expect(await model.selectDistrict(kadikoy))
        await releaser.value

        #expect(await first.value == false)
        #expect(await second.value == false)
        #expect(client.requestCount("9541.json") == istanbulFetches)
        #expect(model.selection.districtId == kadikoy.id)
        #expect(model.districtName == "Kadıköy")
    }

    @Test func notificationReschedulesAreSerializedAndLatestStateWins() async {
        let notifications = FakeNotifications()
        let model = makeModel(notifications: notifications)
        await model.start()

        await notifications.holdReplace()
        let toggle = Task { await model.setNotification(.gunes, enabled: true) }
        await waitUntil { await notifications.isHoldingReplace }
        // Eski planın kurulumu askıdayken ilçe değişir; yeni kurulum sırasını beklemeli.
        let switching = Task { await model.selectDistrict(kadikoy) }
        await waitUntil { model.selection.districtId == kadikoy.id }
        await notifications.releaseReplace()
        await toggle.value
        #expect(await switching.value)

        #expect(await notifications.maxInFlight == 1)
        let plan = await notifications.lastPlan ?? []
        #expect(plan.first?.body.hasPrefix("Kadıköy") == true)
        #expect(plan.contains { $0.title == Prayer.gunes.displayName })
    }
}
