import CoreKit
import Foundation

/// Koşullu GET (ETag / If-None-Match) soyutlaması; testlerde sahtesi verilir.
public protocol PinnedFeedFetching: Sendable {
    func fetch(_ url: URL, etag: String?) async throws -> PinnedFeedResponse
}

public enum PinnedFeedResponse: Sendable, Equatable {
    /// 304: önbellek güncel.
    case notModified
    case updated(Data, etag: String?)
}

public struct URLSessionPinnedFeedFetcher: PinnedFeedFetching {
    public init() {}

    public func fetch(_ url: URL, etag: String?) async throws -> PinnedFeedResponse {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        if let etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        switch http?.statusCode ?? 0 {
        case 304:
            return .notModified
        case 200..<300:
            return .updated(data, etag: http?.value(forHTTPHeaderField: "ETag"))
        case let status:
            throw PinnedFeedError.badStatus(status)
        }
    }
}

/// Sabitlenmiş mesajların tek kapısı: feed'i indirir, doğrular, App Group'a yazar.
///
/// Feed adresi uygulama Info.plist'indeki `IlhamPinnedFeedURL` anahtarından gelir; yoksa (sunucu henüz kurulmadıysa)
/// hiç istek atılmaz ve hiçbir mesaj gösterilmez. Okuma `nonisolated`: arayüz ve widget ağı beklemez.
public actor PinnedContentRepository {
    /// Açılış/öne gelme yenilemeleri arasında en az bu kadar beklenir (push ya da elle yenilemede beklenmez).
    public static let minimumInterval: TimeInterval = 15 * 60

    public static let defaultFeedURL: URL? = {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "IlhamPinnedFeedURL") as? String,
              let url = URL(string: value), url.scheme == "https" else { return nil }
        return url
    }()

    public nonisolated let store: AppGroupStore
    private let fetcher: any PinnedFeedFetching
    private let feedURL: URL?

    public init(store: AppGroupStore = AppGroupStore(), fetcher: any PinnedFeedFetching = URLSessionPinnedFeedFetcher(),
                feedURL: URL? = PinnedContentRepository.defaultFeedURL) {
        self.store = store
        self.fetcher = fetcher
        self.feedURL = feedURL
    }

    public nonisolated var cache: PinnedFeedCache? {
        store.load(PinnedFeedCache.self, from: PinnedFeedCache.fileName)
    }

    public nonisolated var feed: PinnedFeed { cache?.feed ?? .empty }

    public nonisolated func active(on surface: PinnedSurface, at date: Date) -> PinnedMessage? {
        feed.active(on: surface, at: date)
    }

    /// Feed'i yeniler. Değiştiyse `true`.
    ///
    /// Bilinmeyen şema ya da ağ hatasında önbellek olduğu gibi kalır (eski sürüm uygulama yeni sunucuda kör kalmaz,
    /// yalnızca yeni mesajları görmez). Feed'den çıkarılan (geri çekilen) mesaj bir sonraki yenilemede kaybolur.
    @discardableResult
    public func refresh(now: Date = Date(), force: Bool = false) async throws -> Bool {
        guard let feedURL else { return false }
        let cached = cache
        if !force, let cached, now.timeIntervalSince(cached.checkedAt) < Self.minimumInterval { return false }
        switch try await fetcher.fetch(feedURL, etag: cached?.feed == nil ? nil : cached?.etag) {
        case .notModified:
            if let cached {
                try store.save(PinnedFeedCache(feed: cached.feed, etag: cached.etag, checkedAt: now),
                               to: PinnedFeedCache.fileName)
            }
            return false
        case let .updated(data, etag):
            let feed = try PinnedFeed.decode(data)
            try store.save(PinnedFeedCache(feed: feed, etag: etag, checkedAt: now), to: PinnedFeedCache.fileName)
            return feed != cached?.feed
        }
    }
}
