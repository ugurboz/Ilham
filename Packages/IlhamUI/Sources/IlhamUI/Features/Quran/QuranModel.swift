import ContentKit
import CoreKit
import Foundation
import Observation
#if os(iOS)
import UIKit
#endif

#if os(iOS)
/// Bellek uyarısı gözlemcisini tutar ve nesne bırakıldığında otomatik olarak kaldırır.
/// `NotificationCenter.removeObserver` iş parçacığı güvenli olduğu için `@unchecked Sendable` güvenlidir.
private final class MemoryWarningObserver: @unchecked Sendable {
    private let center: NotificationCenter
    private let token: any NSObjectProtocol

    init(center: NotificationCenter, onWarning: @escaping @MainActor () -> Void) {
        self.center = center
        token = center.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated { onWarning() }
        }
    }

    deinit {
        center.removeObserver(token)
    }
}
#endif

/// Kur'an okuma durumu: kaldığı yer, yer imleri ve metin seçimi. Cihazda (App Group) tutulur.
public struct QuranReadingState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "quran-reading.json"

    public struct Position: Codable, Equatable, Hashable, Sendable {
        public var surah: Int
        public var verse: Int
    }

    public struct Bookmark: Codable, Equatable, Hashable, Sendable {
        public var position: Position
        public var savedAt: Date
    }

    /// Okuma ekranında gösterilecek metin.
    public enum TextMode: String, Codable, CaseIterable, Sendable {
        case turkish, arabic, both

        public var title: String {
            switch self {
            case .turkish: "Türkçe"
            case .arabic: "Arapça"
            case .both: "İkisi"
            }
        }

        public var showsArabic: Bool { self != .turkish }
        public var showsTurkish: Bool { self != .arabic }
    }

    public var lastRead: Position?
    public var bookmarks: [Bookmark] = []
    public var textMode: TextMode = .turkish

    public init() {}

    private enum CodingKeys: String, CodingKey { case lastRead, bookmarks, textMode }

    /// Sonradan eklenen alanlar eski dosyalarda yoktur; varsayılana düşer, kaldığı yer ve yer imleri korunur.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lastRead = try c.decodeIfPresent(Position.self, forKey: .lastRead)
        bookmarks = try c.decodeIfPresent([Bookmark].self, forKey: .bookmarks) ?? []
        textMode = (try? c.decodeIfPresent(TextMode.self, forKey: .textMode)) ?? .turkish
    }
}

@MainActor
@Observable
public final class QuranModel {
    public private(set) var state: QuranReadingState
    public private(set) var meal: QuranMeal?
    public private(set) var loadFailed = false
    @ObservationIgnored public private(set) var isVisible = false
    @ObservationIgnored private let store: AppGroupStore
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    #if os(iOS)
    @ObservationIgnored private var memoryWarningObserver: MemoryWarningObserver?
    #endif

    public init(
        store: AppGroupStore,
        now: @escaping @Sendable () -> Date = { Date() },
        notificationCenter: NotificationCenter = .default
    ) {
        self.store = store
        self.now = now
        state = store.load(QuranReadingState.self, from: QuranReadingState.fileName) ?? QuranReadingState()
        #if os(iOS)
        memoryWarningObserver = MemoryWarningObserver(center: notificationCenter) { [weak self] in
            guard let self else { return }
            self.releaseMealIfIdle(isVisible: self.isVisible)
        }
        #endif
    }

    /// Ekran görünürlüğünü günceller.
    public func setVisible(_ visible: Bool) {
        isVisible = visible
    }

    /// Ekran görünür değilken çözülmüş meal verisini bellekten bırakır; okuma konumu ve yer imleri korunur.
    public func releaseMealIfIdle(isVisible: Bool) {
        guard !isVisible else { return }
        meal = nil
    }

    /// Meal (~1 MB) ilk açılışta arka planda bir kez çözülür.
    public func load() async {
        guard meal == nil else { return }
        do {
            meal = try await Task.detached(priority: .userInitiated) { try QuranMeal.bundled() }.value
        } catch {
            loadFailed = true
        }
    }

    /// Okunan yer; diske kısa bir gecikmeyle yazılır (kaydırırken her satırda yazmamak için).
    public func markRead(surah: Int, verse: Int) {
        let position = QuranReadingState.Position(surah: surah, verse: verse)
        guard state.lastRead != position else { return }
        state.lastRead = position
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    public func isBookmarked(surah: Int, verse: Int) -> Bool {
        state.bookmarks.contains { $0.position == .init(surah: surah, verse: verse) }
    }

    public func toggleBookmark(surah: Int, verse: Int) {
        let position = QuranReadingState.Position(surah: surah, verse: verse)
        if let index = state.bookmarks.firstIndex(where: { $0.position == position }) {
            state.bookmarks.remove(at: index)
        } else {
            state.bookmarks.insert(.init(position: position, savedAt: now()), at: 0)
        }
        save()
    }

    public func setTextMode(_ mode: QuranReadingState.TextMode) {
        guard state.textMode != mode else { return }
        state.textMode = mode
        save()
    }

    public func save() {
        saveTask?.cancel()
        store.saveReporting(state, to: QuranReadingState.fileName)
    }
}
