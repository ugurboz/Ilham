import CoreKit
import Foundation
@testable import ContentKit
import Testing

private let t0 = Date(timeIntervalSince1970: 2_000_000_000)
private func at(_ hours: Double) -> Date { t0.addingTimeInterval(hours * 3600) }

private func message(_ id: String, revision: Int = 1, kind: PinnedMessage.Kind = .message, body: String = "Metin",
                     from start: Double = 0, to end: Double = 24, priority: Int = 0,
                     surfaces: PinnedMessage.Surfaces = .init(app: true, widget: .window, watch: true)) -> PinnedMessage {
    PinnedMessage(id: id, revision: revision, kind: kind, body: body, startsAt: at(start), endsAt: at(end),
                  priority: priority, surfaces: surfaces)
}

private let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    return encoder
}()

private func feedData(_ items: [PinnedMessage], schema: Int = 1) throws -> Data {
    try encoder.encode(PinnedFeed(schemaVersion: schema, generatedAt: t0, items: items))
}

// MARK: - Seçim ve yüzeyler

@Test func higherPriorityThenNewestWins() {
    let feed = PinnedFeed(generatedAt: t0, items: [
        message("a", from: 0, to: 48), message("b", from: 2, to: 48), message("c", from: 1, to: 48, priority: 5),
    ])
    #expect(feed.active(on: .app, at: at(3))?.id == "c")
    let equal = PinnedFeed(generatedAt: t0, items: [message("a", from: 0, to: 48), message("b", from: 2, to: 48)])
    #expect(equal.active(on: .app, at: at(3))?.id == "b")
    #expect(equal.active(on: .app, at: at(1))?.id == "a") // b henüz başlamadı
}

@Test func windowIsHalfOpen() {
    let feed = PinnedFeed(generatedAt: t0, items: [message("a", from: 1, to: 2)])
    #expect(feed.active(on: .app, at: at(0.99)) == nil)
    #expect(feed.active(on: .app, at: at(1)) != nil)
    #expect(feed.active(on: .app, at: at(2)) == nil)
}

@Test func widgetModesFollowPanelChoice() {
    let none = message("n", surfaces: .init(app: true, widget: .none))
    let until = message("u", from: 0, to: 48, surfaces: .init(app: true, widget: .until, widgetUntil: at(6)))
    #expect(!none.isVisible(on: .widget, at: at(1)))
    #expect(none.isVisible(on: .app, at: at(1)))
    #expect(until.isVisible(on: .widget, at: at(5)))
    #expect(!until.isVisible(on: .widget, at: at(6))) // widget'tan kalktı
    #expect(until.isVisible(on: .app, at: at(30))) // uygulamada sürüyor
}

@Test func watchAndAppAreIndependent() {
    let appOnly = message("a", surfaces: .init(app: true, widget: .none, watch: false))
    #expect(appOnly.isVisible(on: .app, at: at(1)))
    #expect(!appOnly.isVisible(on: .watch, at: at(1)))
}

@Test func boundariesLetWidgetsSwitchWithoutFetching() {
    let feed = PinnedFeed(generatedAt: t0, items: [
        message("a", from: 2, to: 10, surfaces: .init(app: true, widget: .until, widgetUntil: at(5))),
        message("b", from: 3, to: 8, surfaces: .init(app: true, widget: .none)),
    ])
    #expect(feed.boundaries(on: .widget, after: at(0)) == [at(2), at(3), at(5), at(8)])
    #expect(feed.boundaries(on: .app, after: at(2.5)) == [at(3), at(8), at(10)])
}

// MARK: - Doğrulama

@Test func invalidItemsAreDroppedNotTheWholeFeed() throws {
    let tooLong = message("long", body: String(repeating: "x", count: PinnedMessage.maxBodyLength + 1))
    let blank = message("blank", body: "  \n ")
    let backwards = message("back", from: 5, to: 4)
    let untilMissing = message("um", surfaces: .init(app: true, widget: .until, widgetUntil: nil))
    let feed = try PinnedFeed.decode(feedData([tooLong, blank, backwards, untilMissing, message("ok")]))
    #expect(feed.items.map(\.id) == ["ok"])
}

@Test func unknownKindInOneItemKeepsTheOthers() throws {
    var json = String(decoding: try feedData([message("ok")]), as: UTF8.self)
    json = json.replacingOccurrences(of: "\"items\":[", with: "\"items\":[{\"id\":\"x\",\"kind\":\"poll\"},")
    let feed = try PinnedFeed.decode(Data(json.utf8))
    #expect(feed.items.map(\.id) == ["ok"])
}

@Test func newestRevisionWinsAndCountIsCapped() throws {
    var items = [message("a", revision: 1, body: "eski"), message("a", revision: 3, body: "yeni"),
                 message("a", revision: 2, body: "orta")]
    items += (0..<15).map { message("m\($0)", from: Double($0)) }
    let feed = try PinnedFeed.decode(feedData(items))
    #expect(feed.items.first { $0.id == "a" }?.body == "yeni")
    #expect(feed.items.count == PinnedFeed.maxItems)
}

@Test func futureSchemaIsRejected() throws {
    #expect(throws: PinnedFeedError.unsupportedSchema(2)) { try PinnedFeed.decode(feedData([], schema: 2)) }
}

// MARK: - Depo

private final class FakeFetcher: PinnedFeedFetching, @unchecked Sendable {
    private let lock = NSLock()
    var response: PinnedFeedResponse = .notModified
    var error: (any Error)?
    private(set) var requests: [String?] = []

    func fetch(_ url: URL, etag: String?) async throws -> PinnedFeedResponse {
        try lock.withLock {
            requests.append(etag)
            if let error { throw error }
            return response
        }
    }
}

private func makeStore() -> AppGroupStore {
    AppGroupStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
}

private let feedURL = URL(string: "https://example.invalid/feed/v1/pinned.json")

@Test func noURLMeansNoRequestAndNoMessage() async throws {
    let fetcher = FakeFetcher()
    let repo = PinnedContentRepository(store: makeStore(), fetcher: fetcher, feedURL: nil)
    #expect(try await repo.refresh(now: t0) == false)
    #expect(fetcher.requests.isEmpty)
    #expect(repo.active(on: .app, at: t0) == nil)
}

@Test func refreshCachesUsesETagAndRespectsInterval() async throws {
    let fetcher = FakeFetcher()
    fetcher.response = .updated(try feedData([message("a")]), etag: "\"v1\"")
    let repo = PinnedContentRepository(store: makeStore(), fetcher: fetcher, feedURL: feedURL)
    #expect(try await repo.refresh(now: t0) == true)
    #expect(repo.active(on: .app, at: at(1))?.id == "a")

    #expect(try await repo.refresh(now: t0.addingTimeInterval(60)) == false) // 15 dk dolmadı: istek yok
    #expect(fetcher.requests.count == 1)

    fetcher.response = .notModified
    #expect(try await repo.refresh(now: at(1)) == false)
    #expect(fetcher.requests.last == "\"v1\"") // koşullu istek
    #expect(repo.active(on: .app, at: at(1))?.id == "a")
}

@Test func retractedMessageDisappearsOnNextFetch() async throws {
    let fetcher = FakeFetcher()
    fetcher.response = .updated(try feedData([message("a")]), etag: "1")
    let repo = PinnedContentRepository(store: makeStore(), fetcher: fetcher, feedURL: feedURL)
    _ = try await repo.refresh(now: t0)
    fetcher.response = .updated(try feedData([]), etag: "2")
    #expect(try await repo.refresh(now: at(1), force: true) == true)
    #expect(repo.active(on: .app, at: at(1)) == nil)
}

@Test func failuresKeepThePreviousCache() async throws {
    let fetcher = FakeFetcher()
    fetcher.response = .updated(try feedData([message("a")]), etag: "1")
    let repo = PinnedContentRepository(store: makeStore(), fetcher: fetcher, feedURL: feedURL)
    _ = try await repo.refresh(now: t0)

    fetcher.response = .updated(try feedData([], schema: 9), etag: "9")
    await #expect(throws: PinnedFeedError.unsupportedSchema(9)) { try await repo.refresh(now: at(1), force: true) }
    fetcher.error = URLError(.notConnectedToInternet)
    await #expect(throws: URLError.self) { try await repo.refresh(now: at(2), force: true) }
    #expect(repo.active(on: .app, at: at(2))?.id == "a")
}
