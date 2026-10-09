import ContentKit
import Foundation
@testable import IlhamUI
import Testing

@MainActor
struct CollectionsTests {
    private func item(_ id: String) -> ContentItem {
        ContentItem(id: id, kind: .hadith, arabic: nil, turkish: "Metin \(id)", reference: "Ref", attribution: "test")
    }

    @Test func createToggleRenameDeleteAndPersist() {
        let store = makeStore()
        var counter = 0
        let model = CollectionsModel(store: store) { counter += 1; return "c\(counter)" }
        #expect(model.create(named: "   ") == nil)
        let sabir = model.create(named: " Sabır ", with: "h-1")
        #expect(sabir == "c1")
        model.toggle("h-2", in: "c1")
        #expect(model.items(of: "c1", in: [item("h-1"), item("h-2")]).map(\.id) == ["h-2", "h-1"])
        model.toggle("h-1", in: "c1")
        #expect(!model.contains("h-1", in: "c1"))
        model.rename("c1", to: "Sabır ve Şükür")

        let reloaded = CollectionsModel(store: store)
        #expect(reloaded.collections.map(\.name) == ["Sabır ve Şükür"])
        #expect(reloaded.isInAnyCollection("h-2"))
        reloaded.delete("c1")
        #expect(CollectionsModel(store: store).collections.isEmpty)
    }

    @Test func missingItemsAreSkipped() {
        let model = CollectionsModel(store: makeStore()) { "c" }
        model.create(named: "Dua", with: "silinmis")
        model.toggle("h-1", in: "c")
        #expect(model.items(of: "c", in: [item("h-1")]).map(\.id) == ["h-1"])
    }
}
