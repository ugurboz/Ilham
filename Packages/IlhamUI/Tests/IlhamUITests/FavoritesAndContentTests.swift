import ContentKit
import CoreKit
import Foundation
@testable import IlhamUI
import Testing

private func item(_ id: String, _ kind: ContentKind) -> ContentItem {
    ContentItem(id: id, kind: kind, arabic: nil, turkish: "Metin \(id)", reference: "Kaynak \(id)", attribution: "Test")
}

private let verses = (1...7).map { item("v-\($0)", .verse) }
private let hadiths = (1...5).map { item("h-\($0)", .hadith) }

/// Her çağrıda bir saniye ilerleyen saat (eklenme tarihleri sıralı olsun).
private final class TickingClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_800_000_000)

    func next() -> Date {
        lock.withLock {
            current = current.addingTimeInterval(1)
            return current
        }
    }
}

// MARK: - Favoriler

@MainActor
@Test func favoritesAddMostRecentFirstAndPersist() throws {
    let store = makeStore()
    let clock = TickingClock()
    let model = FavoritesModel(store: store) { clock.next() }
    model.add("v-1")
    model.add("h-2")
    model.add("v-1") // tekrar eklenmez
    #expect(model.entries.map(\.id) == ["h-2", "v-1"])
    let first = try #require(model.entries.last)
    let second = try #require(model.entries.first)
    #expect(second.addedAt > first.addedAt)

    let reloaded = FavoritesModel(store: store)
    #expect(reloaded.entries == model.entries)
    #expect(store.load(FavoritesState.self, from: FavoritesState.fileName)?.entries.map(\.id) == ["h-2", "v-1"])
}

@MainActor
@Test func favoritesToggleAndRemovePersist() {
    let store = makeStore()
    let model = FavoritesModel(store: store)
    #expect(model.toggle("v-3"))
    #expect(model.isFavorite("v-3"))
    #expect(model.toggle("v-3") == false)
    #expect(!model.isFavorite("v-3"))
    model.add("v-1")
    model.add("v-2")
    model.remove("v-1")
    #expect(FavoritesModel(store: store).entries.map(\.id) == ["v-2"])
}

@MainActor
@Test func favoritesResolveContentAndDeleteByOffsets() {
    let store = makeStore()
    let model = FavoritesModel(store: store)
    model.add("v-1")
    model.add("silinmis-kayit") // kütüphanede yok: gösterilmez ama korunur
    model.add("h-1")
    model.add("v-2")
    let rows = model.favorites(in: verses + hadiths)
    #expect(rows.map(\.id) == ["v-2", "h-1", "v-1"])
    #expect(rows.map(\.item.kind) == [.verse, .hadith, .verse])

    model.remove(atOffsets: IndexSet(integer: 1), in: rows) // h-1
    #expect(model.entries.map(\.id) == ["v-2", "silinmis-kayit", "v-1"])
    #expect(FavoritesModel(store: store).entries.map(\.id) == ["v-2", "silinmis-kayit", "v-1"])
}

@MainActor
@Test func appModelExposesPersistentFavorites() {
    let store = makeStore()
    makeModel(store: store).favorites.add("v-1")
    #expect(makeModel(store: store).favorites.isFavorite("v-1"))
}

// MARK: - Günün içeriği

@Test func dailyContentPicksVerseAndHadithIndependently() {
    let picker = DailyContentPicker()
    for offset in 0..<10 {
        let date = futureNow.addingTimeInterval(Double(offset) * 86_400)
        let selection = DailyContentSelection(items: hadiths + verses, date: date, picker: picker)
        #expect(selection.verse == picker.pick(from: verses, on: date))
        #expect(selection.hadith == picker.pick(from: hadiths, on: date))
        #expect(selection.verse?.kind == .verse)
        #expect(selection.hadith?.kind == .hadith)
        // Hadis eklemek günün ayetini değiştirmez.
        #expect(DailyContentSelection(items: verses, date: date, picker: picker).verse == selection.verse)
        #expect(selection.cards.map(\.kind) == [.verse, .hadith])
    }
}

@Test func dailyContentHidesHadithWhenNone() {
    let selection = DailyContentSelection(items: verses, date: futureNow)
    #expect(selection.hadith == nil)
    #expect(selection.cards.count == 1)
    #expect(selection.cards.first?.kind == .verse)
    #expect(DailyContentSelection(items: [], date: futureNow).cards.isEmpty)
}

@Test func contentKindTitles() {
    #expect(ContentKind.verse.badgeTitle == "Ayet")
    #expect(ContentKind.hadith.badgeTitle == "Hadis")
    #expect(ContentKind.hadith.dailyTitle == "Günün Hadisi")
}
