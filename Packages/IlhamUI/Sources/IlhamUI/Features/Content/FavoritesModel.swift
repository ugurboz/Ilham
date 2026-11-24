import ContentKit
import CoreKit
import Foundation
import Observation

/// Favori ayet ve hadisler. Sıra korunur (en son eklenen başta); her değişiklik App Group'a atomik yazılır
/// ve "Günün Ayeti" widget'ı yenilenir (gösterim tercihi "Favorilerimden" olabilir).
/// Kalıcı biçim `ContentKit.FavoritesState`'tir (widget da okur).
@MainActor
@Observable
public final class FavoritesModel {
    /// Favori listesindeki bir satır: içerik ve eklenme tarihi.
    public struct Favorite: Identifiable, Equatable, Sendable {
        public let item: ContentItem
        public let addedAt: Date
        public var id: String { item.id }
    }

    public private(set) var entries: [FavoritesState.Entry]
    @ObservationIgnored private let store: AppGroupStore
    @ObservationIgnored private let now: @Sendable () -> Date

    public init(store: AppGroupStore, now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.now = now
        entries = store.load(FavoritesState.self, from: FavoritesState.fileName)?.entries ?? []
    }

    public func isFavorite(_ id: String) -> Bool {
        entries.contains { $0.id == id }
    }

    /// Başa ekler; zaten favoriyse bir şey yapmaz.
    public func add(_ id: String) {
        guard !isFavorite(id) else { return }
        entries.insert(FavoritesState.Entry(id: id, addedAt: now()), at: 0)
        persist()
    }

    public func remove(_ id: String) {
        guard isFavorite(id) else { return }
        entries.removeAll { $0.id == id }
        persist()
    }

    /// Favoriyse çıkarır, değilse ekler. Yeni durumu döner.
    @discardableResult
    public func toggle(_ id: String) -> Bool {
        if isFavorite(id) {
            remove(id)
            return false
        }
        add(id)
        return true
    }

    /// Kayıtları içerikle eşler (sıra korunur). Kütüphanede artık olmayan kimlikler gösterilmez ama silinmez
    /// (veri seti güncellenince geri gelebilir).
    public func favorites(in items: [ContentItem]) -> [Favorite] {
        let byId = Dictionary(items.map { ($0.id, $0) }) { first, _ in first }
        return entries.compactMap { entry in
            byId[entry.id].map { Favorite(item: $0, addedAt: entry.addedAt) }
        }
    }

    /// Listede gösterilen satırlardan silme (kaydırarak silme).
    public func remove(atOffsets offsets: IndexSet, in favorites: [Favorite]) {
        let ids = Set(offsets.compactMap { favorites.indices.contains($0) ? favorites[$0].id : nil })
        guard !ids.isEmpty else { return }
        entries.removeAll { ids.contains($0.id) }
        persist()
    }

    /// Kimlikler (sıra korunur); gösterilecek içeriği seçmek için.
    public var ids: [String] { entries.map(\.id) }

    private func persist() {
        store.saveReporting(FavoritesState(entries: entries), to: FavoritesState.fileName)
        WidgetReloader.reloadDailyContent()
    }
}
