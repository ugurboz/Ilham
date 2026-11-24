import Foundation
import OSLog

/// App Group içinde paylaşılan sabitler.
public enum AppGroup {
    /// Apple Developer portalında tanımlanacak App Group kimliği.
    public static let identifier = "group.com.ugurboz.ilhamapp"

    /// App Group container klasörü. Simülatör/test ortamında (imzasız derleme) App Group yoksa geçici klasöre düşer;
    /// yayın derlemesinde bu, uygulama ile widget'ın veriyi paylaşamadığı anlamına gelir ve bir kez loglanır.
    public static var containerURL: URL {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) { return url }
        logMissingContainerOnce
        return FileManager.default.temporaryDirectory.appendingPathComponent("IlhamFallback", isDirectory: true)
    }

    private static let logMissingContainerOnce: Void = {
        Logger(subsystem: "com.ugurboz.ilhamapp", category: "Storage")
            .fault("App Group bulunamadı (\(identifier, privacy: .public)); geçici klasör kullanılıyor, widget veriyi göremez.")
    }()
}
