import ContentKit
import CoreKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

private final class StubFetcher: PinnedFeedFetching, @unchecked Sendable {
    let data: Data
    init(_ data: Data) { self.data = data }
    func fetch(_ url: URL, etag: String?) async throws -> PinnedFeedResponse { .updated(data, etag: "1") }
}

@MainActor
struct PinnedMessageTests {
    private func feed(revision: Int = 1, app: Bool = true) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let message = PinnedMessage(id: "m1", revision: revision, kind: .message, title: "Başımız sağ olsun", body: "Taziye",
                                    startsAt: futureNow.addingTimeInterval(-3600), endsAt: futureNow.addingTimeInterval(86_400),
                                    surfaces: .init(app: app, widget: .window))
        return try encoder.encode(PinnedFeed(generatedAt: futureNow, items: [message]))
    }

    private func model(_ data: Data) -> AppModel {
        UserDefaults.standard.removeObject(forKey: AppModel.hiddenPinnedKey)
        let store = makeStore()
        let pinned = PinnedContentRepository(store: store, fetcher: StubFetcher(data),
                                             feedURL: URL(string: "https://example.invalid/pinned.json"))
        return AppModel(repository: PrayerDataRepository(store: store, client: onlineClient()),
                        notificationScheduling: FakeNotifications(), pinnedRepository: pinned, now: { futureNow })
    }

    @Test func startShowsActiveMessage() async throws {
        let model = model(try feed())
        await model.start()
        #expect(model.visiblePinnedMessage(at: futureNow)?.title == "Başımız sağ olsun")
    }

    @Test func appSurfaceOffHidesItFromToday() async throws {
        let model = model(try feed(app: false))
        await model.start()
        #expect(model.visiblePinnedMessage(at: futureNow) == nil)
    }

    @Test func hideForTodayLastsUntilANewRevision() async throws {
        let model = model(try feed())
        await model.start()
        let message = try #require(model.visiblePinnedMessage(at: futureNow))
        model.hidePinnedForToday(message)
        #expect(model.visiblePinnedMessage(at: futureNow) == nil)
        let updated = PinnedMessage(id: "m1", revision: 2, kind: .message, title: "Güncel", body: "Taziye",
                                    startsAt: message.startsAt, endsAt: message.endsAt, surfaces: message.surfaces)
        model.pinnedFeed = PinnedFeed(generatedAt: futureNow, items: [updated])
        #expect(model.visiblePinnedMessage(at: futureNow)?.title == "Güncel") // yeni revizyon yeniden görünür
    }
}
