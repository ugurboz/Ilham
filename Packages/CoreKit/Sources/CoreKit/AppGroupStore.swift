import Foundation

/// Şema sürümü taşıyan, diske yazılabilen değer.
public protocol VersionedStorable: Codable, Sendable {
    /// Bu tipin güncel şema sürümü. Uyuşmayan dosya okunmaz (nil döner).
    static var currentSchemaVersion: Int { get }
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
        guard
            let envelope = try? Self.decoder.decode(Envelope<Value>.self, from: data),
            envelope.schemaVersion == Value.currentSchemaVersion
        else {
            preserveUnreadable(data, fileName: fileName)
            return nil
        }
        return (envelope.value, envelope.savedAt)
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
