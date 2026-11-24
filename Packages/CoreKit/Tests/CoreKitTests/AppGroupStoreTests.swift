@testable import CoreKit
import Foundation
import Testing

private struct Sample: VersionedStorable, Equatable {
    static let currentSchemaVersion = 1
    var name: String
    var count: Int
}

private struct SampleV2: VersionedStorable {
    static let currentSchemaVersion = 2
    var name: String
    var count: Int
}

private func makeStore() -> AppGroupStore {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    return AppGroupStore(directory: dir)
}

@Test func saveAndLoadRoundTrip() throws {
    let store = makeStore()
    let value = Sample(name: "Subhanallah", count: 33)
    try store.save(value, to: "sample.json")
    #expect(store.load(Sample.self, from: "sample.json") == value)
}

@Test func missingFileReturnsNil() {
    #expect(makeStore().load(Sample.self, from: "yok.json") == nil)
}

@Test func corruptFileReturnsNil() throws {
    let store = makeStore()
    try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
    try Data("bozuk".utf8).write(to: store.url(for: "sample.json"))
    #expect(store.load(Sample.self, from: "sample.json") == nil)
}

@Test func schemaMismatchReturnsNil() throws {
    let store = makeStore()
    try store.save(Sample(name: "a", count: 1), to: "sample.json")
    #expect(store.load(SampleV2.self, from: "sample.json") == nil)
}

@Test func unreadableFileIsBackedUpBeforeOverwrite() throws {
    let store = makeStore()
    try store.save(Sample(name: "seri", count: 40), to: "sample.json")
    let original = try Data(contentsOf: store.url(for: "sample.json"))
    // Yeni sürüm dosyayı okuyamaz (şema farklı) → boş durumla devam edip üstüne yazar.
    #expect(store.load(SampleV2.self, from: "sample.json") == nil)
    try store.save(SampleV2(name: "", count: 0), to: "sample.json")
    #expect(store.load(SampleV2.self, from: "sample.json") != nil) // artık okunabilir; yedek ezilmemeli
    let backup = try Data(contentsOf: store.unreadableBackupURL(for: "sample.json"))
    #expect(backup == original)
    #expect(!FileManager.default.fileExists(atPath: store.unreadableBackupURL(for: "yok.json").path))
}

/// Şema 1'den taşınabilen şema 2: `count` alanı `total` oldu.
private struct SampleV2Migrating: VersionedStorable, Equatable {
    static let currentSchemaVersion = 2
    var name: String
    var total: Int

    static func migrate(fromSchemaVersion version: Int, value: Data) throws -> SampleV2Migrating? {
        guard version == 1 else { return nil }
        let old = try JSONDecoder().decode(Sample.self, from: value)
        return SampleV2Migrating(name: old.name, total: old.count)
    }
}

@Test func olderSchemaIsMigratedWithoutBackup() throws {
    let store = makeStore()
    try store.save(Sample(name: "seri", count: 40), to: "sample.json")
    #expect(store.load(SampleV2Migrating.self, from: "sample.json") == SampleV2Migrating(name: "seri", total: 40))
    #expect(!FileManager.default.fileExists(atPath: store.unreadableBackupURL(for: "sample.json").path))
}

@Test func migrationFailureFallsBackToBackup() throws {
    let store = makeStore()
    try store.save(SampleV2(name: "x", count: 1), to: "sample.json") // şema 2 ama farklı alanlar
    #expect(store.load(SampleV2Migrating.self, from: "sample.json") == nil)
    #expect(FileManager.default.fileExists(atPath: store.unreadableBackupURL(for: "sample.json").path))
}

@Test func saveReportingPostsFailureAndReturnsFalse() async throws {
    // Klasör yerine dosya: yazma başarısız olur.
    let blocker = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try Data().write(to: blocker)
    let store = AppGroupStore(directory: blocker)
    let received = PersistenceFailureProbe()
    let token = NotificationCenter.default.addObserver(forName: AppGroupStore.saveFailedNotification, object: nil,
                                                       queue: nil) { note in
        received.record(note.userInfo?[AppGroupStore.fileNameKey] as? String)
    }
    defer { NotificationCenter.default.removeObserver(token) }
    #expect(!store.saveReporting(Sample(name: "a", count: 1), to: "sample.json"))
    #expect(received.fileNames == ["sample.json"])
    #expect(makeStore().saveReporting(Sample(name: "a", count: 1), to: "sample.json"))
}

private final class PersistenceFailureProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var names: [String] = []
    var fileNames: [String] { lock.withLock { names } }
    func record(_ name: String?) { lock.withLock { names.append(name ?? "?") } }
}
