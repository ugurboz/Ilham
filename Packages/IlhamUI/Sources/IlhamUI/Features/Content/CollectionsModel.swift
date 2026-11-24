import ContentKit
import CoreKit
import Foundation
import Observation

/// Kullanıcının adlandırılmış içerik listeleri ("Sabır", "Dua", "Aile"…). App Group'ta tutulur.
/// Bir içerik birden fazla koleksiyonda olabilir; favorilerden bağımsızdır.
public struct CollectionsState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "collections.json"

    public struct Collection: Codable, Equatable, Identifiable, Sendable {
        public let id: String
        public var name: String
        /// İçerik kimlikleri; en son eklenen başta.
        public var itemIDs: [String]
    }

    public var collections: [Collection] = []
}

@MainActor
@Observable
public final class CollectionsModel {
    public private(set) var collections: [CollectionsState.Collection]
    @ObservationIgnored private let store: AppGroupStore
    @ObservationIgnored private let makeID: () -> String

    public init(store: AppGroupStore, makeID: @escaping () -> String = { UUID().uuidString }) {
        self.store = store
        self.makeID = makeID
        collections = store.load(CollectionsState.self, from: CollectionsState.fileName)?.collections ?? []
    }

    /// Boş ad kabul edilmez; baştaki/sondaki boşluk atılır. Oluşturulan koleksiyonun kimliğini döner.
    @discardableResult
    public func create(named name: String, with itemID: String? = nil) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let id = makeID()
        collections.append(.init(id: id, name: trimmed, itemIDs: itemID.map { [$0] } ?? []))
        save()
        return id
    }

    public func rename(_ id: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = collections.firstIndex(where: { $0.id == id }) else { return }
        collections[index].name = trimmed
        save()
    }

    public func delete(_ id: String) {
        collections.removeAll { $0.id == id }
        save()
    }

    public func contains(_ itemID: String, in id: String) -> Bool {
        collections.first { $0.id == id }?.itemIDs.contains(itemID) ?? false
    }

    /// İçerik koleksiyondaysa çıkarır, değilse başa ekler.
    public func toggle(_ itemID: String, in id: String) {
        guard let index = collections.firstIndex(where: { $0.id == id }) else { return }
        if let position = collections[index].itemIDs.firstIndex(of: itemID) {
            collections[index].itemIDs.remove(at: position)
        } else {
            collections[index].itemIDs.insert(itemID, at: 0)
        }
        save()
    }

    public func remove(_ itemIDs: [String], from id: String) {
        guard let index = collections.firstIndex(where: { $0.id == id }) else { return }
        collections[index].itemIDs.removeAll { itemIDs.contains($0) }
        save()
    }

    /// Koleksiyondaki içerikler (veri setinde artık olmayanlar atlanır).
    public func items(of id: String, in items: [ContentItem]) -> [ContentItem] {
        guard let collection = collections.first(where: { $0.id == id }) else { return [] }
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return collection.itemIDs.compactMap { byID[$0] }
    }

    public func isInAnyCollection(_ itemID: String) -> Bool {
        collections.contains { $0.itemIDs.contains(itemID) }
    }

    private func save() {
        store.saveReporting(CollectionsState(collections: collections), to: CollectionsState.fileName)
    }
}
