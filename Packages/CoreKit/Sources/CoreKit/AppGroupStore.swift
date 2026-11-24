import Foundation
import OSLog

/// Şema sürümü taşıyan, diske yazılabilen değer.
public protocol VersionedStorable: Codable, Sendable {
    /// Bu tipin güncel şema sürümü. Uyuşmayan dosya önce `migrate` ile taşınmaya çalışılır, olmazsa okunmaz (nil döner).
    static var currentSchemaVersion: Int { get }

    /// Eski şemadaki kaydı güncel tipe taşır. `value`, zarfın içindeki değerin ham JSON'udur.
    /// Taşınamıyorsa `nil` döner (dosya yedeklenir, çağıran boş durumla devam eder). Varsayılan: taşıma yok.
    static func migrate(fromSchemaVersion version: Int, value: Data) throws -> Self?
}

extension VersionedStorable {
    public static func migrate(fromSchemaVersion version: Int, value: Data) throws -> Self? { nil }
}

/// App Group içinde atomik JSON okuma/yazma. App ve widget aynı dosyaları güvenle paylaşır.
///
/// - Yazma: geçici dosyaya yazılıp tek adımda yerine konur (`.atomic`), yarım dosya oluşmaz.
/// - Okuma: dosya yoksa, bozuksa veya şema sürümü farklıysa `nil` döner; çağıran bundle verisine düşer.
///   Dosya var ama okunamıyorsa, çağıran boş durumla devam edip üstüne yazmadan önce bir yedeği
///   (`<ad>.unreadable.json`) alınır; kullanıcı verisi sessizce kaybolmaz.
public struct AppGroupStore: Sendable {
    private struct Envelope<Value: Codable>: Codable {
        let schemaVersion: Int
        let savedAt: Date
        let value: Value
    }

    public let directory: URL

    public init(directory: URL = AppGroup.containerURL) {
        self.directory = directory
    }

    public func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName, isDirectory: false)
    }

    /// Kayıt başarısız olunca gönderilir (`userInfo[fileNameKey]`); uygulama kullanıcıya bir kez sakin bir uyarı gösterir.
    public static let saveFailedNotification = Notification.Name("com.ugurboz.ilhamapp.store.saveFailed")
    public static let fileNameKey = "fileName"
    private static let logger = Logger(subsystem: "com.ugurboz.ilhamapp", category: "Storage")

    /// Kullanıcı verisini kaydeder; hata yutulmaz: loglanır ve `saveFailedNotification` gönderilir.
    /// Kaydı çağıranın akışını durdurmaz (ekrandaki durum korunur, bir sonraki değişiklikte yeniden yazılır).
    @discardableResult
    public func saveReporting<Value: VersionedStorable>(_ value: Value, to fileName: String) -> Bool {
        do {
            try save(value, to: fileName)
            return true
        } catch {
            Self.logger.error("Kaydedilemedi \(fileName, privacy: .public): \(String(describing: error), privacy: .public)")
            NotificationCenter.default.post(name: Self.saveFailedNotification, object: nil,
                                            userInfo: [Self.fileNameKey: fileName])
            return false
        }
    }

    public func save<Value: VersionedStorable>(_ value: Value, to fileName: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let envelope = Envelope(schemaVersion: Value.currentSchemaVersion, savedAt: Date(), value: value)
        let data = try Self.encoder.encode(envelope)
        try data.write(to: url(for: fileName), options: [.atomic])
    }

    public func load<Value: VersionedStorable>(_ type: Value.Type, from fileName: String) -> Value? {
        loadEntry(type, from: fileName)?.value
    }

    /// Değer ve kaydedildiği an (ör. "en son ne zaman doğrulandı" kontrolleri için).
    public func loadEntry<Value: VersionedStorable>(_ type: Value.Type, from fileName: String) -> (value: Value, savedAt: Date)? {
        guard let data = try? Data(contentsOf: url(for: fileName)) else { return nil }
        if let envelope = try? Self.decoder.decode(Envelope<Value>.self, from: data),
           envelope.schemaVersion == Value.currentSchemaVersion {
            return (envelope.value, envelope.savedAt)
        }
        if let migrated = migrated(Value.self, from: data) { return migrated }
        Self.logger.notice("Okunamadı, yedeklendi: \(fileName, privacy: .public)")
        preserveUnreadable(data, fileName: fileName)
        return nil
    }

    /// Farklı şemadaki zarfın değerini `Value.migrate` ile taşır. Taşınan değer bir sonraki kayıtta güncel şemayla yazılır.
    private func migrated<Value: VersionedStorable>(_ type: Value.Type, from data: Data) -> (value: Value, savedAt: Date)? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = object["schemaVersion"] as? Int, version != Value.currentSchemaVersion,
              let rawValue = object["value"],
              let valueData = try? JSONSerialization.data(withJSONObject: rawValue, options: [.fragmentsAllowed])
        else { return nil }
        do {
            guard let value = try Value.migrate(fromSchemaVersion: version, value: valueData) else { return nil }
            let savedAt = (object["savedAt"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()
            return (value, savedAt)
        } catch {
            Self.logger.error("Şema \(version) taşınamadı: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Okunamayan dosyanın yedeği. İlk okunamayan sürüm korunur (sonraki boş kayıtlar yedeği ezmez).
    public func unreadableBackupURL(for fileName: String) -> URL {
        url(for: (fileName as NSString).deletingPathExtension + ".unreadable.json")
    }

    private func preserveUnreadable(_ data: Data, fileName: String) {
        let backup = unreadableBackupURL(for: fileName)
        guard !FileManager.default.fileExists(atPath: backup.path) else { return }
        try? data.write(to: backup, options: [.atomic])
    }

    public func remove(_ fileName: String) throws {
        let fileURL = url(for: fileName)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.removeItem(at: fileURL)
        }
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
