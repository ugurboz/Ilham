import Foundation

/// Ekranda ve widget'ta gösterilecek kayıt.
public struct DisplayedContent: Equatable, Sendable {
    public let item: ContentItem
    /// Tercih "favorilerden" iken bu türde favori olmadığı için günlük seçime düşüldü mü?
    public let isFallback: Bool

    public init(item: ContentItem, isFallback: Bool) {
        self.item = item
        self.isFallback = isFallback
    }
}

/// Kütüphane + favoriler + tercih + tür + tarihten gösterilecek kaydı seçen saf fonksiyon.
/// App ("Bugün" kartları) ve widget aynı sonucu bulsun diye tek yerde tutulur.
public enum DisplayedContentSelector {
    /// - Parameters:
    ///   - kind: Yalnızca bu türdeki kayıtlar aday olur.
    ///   - items: Kütüphanedeki tüm kayıtlar.
    ///   - favoriteIDs: Favori kimlikleri (kütüphanede olmayanlar yok sayılır).
    ///   - source: Kullanıcı tercihi.
    ///   - date: Gün (İstanbul gün dönümü, `picker` belirler).
    /// - Returns: Bu türde hiç kayıt yoksa `nil`.
    public static func select(
        kind: ContentKind,
        from items: [ContentItem],
        favoriteIDs: [String],
        source: ContentDisplayPreference.Source,
        on date: Date,
        picker: DailyContentPicker = DailyContentPicker()
    ) -> DisplayedContent? {
        let candidates = items.filter { $0.kind == kind }
        if source == .favorites {
            let favoriteSet = Set(favoriteIDs)
            let favorites = candidates.filter { favoriteSet.contains($0.id) }
            if let item = picker.pick(from: favorites, on: date) {
                return DisplayedContent(item: item, isFallback: false)
            }
            return picker.pick(from: candidates, on: date).map { DisplayedContent(item: $0, isFallback: true) }
        }
        return picker.pick(from: candidates, on: date).map { DisplayedContent(item: $0, isFallback: false) }
    }
}
