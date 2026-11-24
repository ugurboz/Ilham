import Foundation

/// Widget, Live Activity ve bildirimlerden uygulamanın açılacağı yer: `ilham://<hedef>`.
///
/// Şema `Config/Ilham-Info.plist` içinde kayıtlıdır (yalnızca sekme seçer; veri değiştirmez).
/// Bilinmeyen bir URL yok sayılır (uygulama olduğu yerde açılır).
public enum AppDestination: String, CaseIterable, Sendable {
    case today, content, quran, namaz, settings

    public static let scheme = "ilham"

    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = rawValue
        return components.url ?? URL(fileURLWithPath: "/")
    }

    public init?(url: URL) {
        guard url.scheme == Self.scheme, let host = url.host(), let destination = Self(rawValue: host) else { return nil }
        self = destination
    }
}
