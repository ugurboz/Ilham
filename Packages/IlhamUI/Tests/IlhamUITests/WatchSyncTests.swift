import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
private final class FakeWatchSession: WatchSessioning {
    var canSend = true
    var sent: [Data] = []
    var onBecameReady: (@MainActor () -> Void)?
    func send(_ data: Data) throws { sent.append(data) }
}

@MainActor
struct WatchSyncTests {
    @Test func appStartSendsTimesToWatchOnce() async throws {
        let session = FakeWatchSession()
        let model = makeModel()
        model.attachWatchSync(WatchSync(session: session))
        await model.start()
        let afterStart = session.sent.count // açılışta önce "veri yok", vakitler inince tablo gidebilir
        await model.sceneBecameActive()
        #expect(session.sent.count == afterStart) // aynı içerik tekrar gönderilmez
        let payload = try WatchPayload.decode(try #require(session.sent.last))
        #expect(payload.status == .ready)
        #expect(payload.timetable?.districtId == 9541)
    }

    @Test func districtChangeIsSent() async throws {
        let session = FakeWatchSession()
        let model = makeModel()
        model.attachWatchSync(WatchSync(session: session))
        await model.start()
        _ = await model.selectDistrict(kadikoy)
        let payload = try WatchPayload.decode(try #require(session.sent.last))
        #expect(payload.timetable?.districtId == 9551)
    }

    @Test func nothingIsSentWithoutAPairedWatch() async {
        let session = FakeWatchSession()
        session.canSend = false
        let model = makeModel()
        model.attachWatchSync(WatchSync(session: session))
        await model.start()
        #expect(session.sent.isEmpty)
    }

    @Test func readinessResendsEvenUnchangedContent() async {
        let session = FakeWatchSession()
        let model = makeModel()
        model.attachWatchSync(WatchSync(session: session))
        await model.start()
        let before = session.sent.count
        session.onBecameReady?() // ör. saat uygulaması yeni kuruldu
        #expect(session.sent.count == before + 1)
    }

    @Test func unchangedContentIsRefreshedAfterTwelveHours() throws {
        let session = FakeWatchSession()
        let sync = WatchSync(session: session)
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        sync.push(state: .maintenance(message: "Bakım"), now: now)
        sync.push(state: .maintenance(message: "Bakım"), now: now.addingTimeInterval(3600))
        #expect(session.sent.count == 1)
        sync.push(state: .maintenance(message: "Bakım"), now: now.addingTimeInterval(13 * 3600))
        #expect(session.sent.count == 2)
    }
}
