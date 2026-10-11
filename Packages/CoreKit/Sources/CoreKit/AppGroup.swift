import Foundation

/// App Group içinde paylaşılan sabitler.
public enum AppGroup {
    /// Apple Developer portalında tanımlanacak App Group kimliği.
    public static let identifier = "group.com.ugurboz.ilhamapp"

    /// App Group container klasörü. Simülatör/test ortamında App Group yoksa geçici klasöre düşer.
    public static var containerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("IlhamFallback", isDirectory: true)
    }
}
