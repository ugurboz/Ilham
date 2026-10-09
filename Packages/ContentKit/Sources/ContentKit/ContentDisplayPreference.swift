import CoreKit
import Foundation

/// "Ana ekranda ve widget'ta gösterilecek içerik" tercihi. App Group'ta tutulur; app yazar, widget okur.
public struct ContentDisplayPreference: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "content-display.json"

    public enum Source: String, Codable, Sendable, CaseIterable {
        /// Tüm içerikten tarihe bağlı deterministik seçim (varsayılan).
        case daily
        /// Yalnızca favorilerden tarihe bağlı deterministik seçim; favori yoksa `daily`'ye düşer.
        case favorites
    }

    public var source: Source

    public init(source: Source = .daily) {
        self.source = source
    }

    public static let `default` = ContentDisplayPreference()
}
