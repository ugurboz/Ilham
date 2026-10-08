import CoreKit
import Foundation

/// Favori içerik kimlikleri; en son eklenen başta. App Group'ta tutulur; app yazar, widget okur.
///
/// Dosya adı ve JSON şekli (`{"entries":[{"id":…,"addedAt":…}]}`) önceki sürümlerle aynıdır; değiştirilirse
/// `currentSchemaVersion` artırılmalıdır (aksi halde kayıtlı favoriler okunamaz).
public struct FavoritesState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "favorites.json"

    public struct Entry: Codable, Sendable, Equatable {
        /// `ContentItem.id`.
        public let id: String
        public let addedAt: Date

        public init(id: String, addedAt: Date) {
            self.id = id
            self.addedAt = addedAt
        }
    }

    public var entries: [Entry]

    public init(entries: [Entry] = []) {
        self.entries = entries
    }

    /// Kayıtlı favori kimlikleri (sıra korunur).
    public var ids: [String] { entries.map(\.id) }
}
