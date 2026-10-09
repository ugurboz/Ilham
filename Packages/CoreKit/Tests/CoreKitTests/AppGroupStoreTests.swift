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
