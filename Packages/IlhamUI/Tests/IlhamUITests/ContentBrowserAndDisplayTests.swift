import ContentKit
import CoreKit
import Foundation
@testable import IlhamUI
import Testing

private func item(_ id: String, _ kind: ContentKind) -> ContentItem {
    ContentItem(id: id, kind: kind, arabic: nil, turkish: "Metin \(id)", reference: "Kaynak \(id)", attribution: "Test")
}

private let verses = (1...4).map { item("v-\($0)", .verse) }
private let hadiths = (1...3).map { item("h-\($0)", .hadith) }
private let library = verses + hadiths

// MARK: - Keşfet (kart gezgini)

@MainActor
@Test func browserStartsAtTodaysItemWithPositionText() {
    let model = ContentBrowserModel(items: library, todayIDs: ["v-3", "h-2"])
    #expect(model.filter == .all)
    #expect(model.items.count == 7)
    #expect(model.selectedID == "v-3")
    #expect(model.index == 2)
    #expect(model.positionText == "3 / 7")
    #expect(model.current?.id == "v-3")
}

@MainActor
@Test func browserFilterKeepsCurrentOrJumpsToTodayOfKind() {
    let model = ContentBrowserModel(items: library, todayIDs: ["v-3", "h-2"])
    model.setFilter(.hadith)
    #expect(model.items.map(\.id) == ["h-1", "h-2", "h-3"])
    #expect(model.items.allSatisfy { $0.kind == .hadith })
    #expect(model.selectedID == "h-2")
    #expect(model.positionText == "2 / 3")

    model.goNext()
    model.setFilter(.all) // h-3 tümünde de var: yerinde kalır
    #expect(model.selectedID == "h-3")
    #expect(model.positionText == "7 / 7")

    model.setFilter(.verse) // h-3 ayetlerde yok: günün ayetine
    #expect(model.selectedID == "v-3")
    #expect(model.positionText == "3 / 4")
}

@MainActor
@Test func browserPrevNextRespectBounds() {
    let model = ContentBrowserModel(items: library, todayIDs: ["v-1"], filter: .verse)
    #expect(model.index == 0)
    #expect(!model.canGoPrevious)
    model.goPrevious()
    #expect(model.index == 0)
    for _ in 0..<10 { model.goNext() }
    #expect(model.index == 3)
    #expect(!model.canGoNext)
    #expect(model.canGoPrevious)
    model.goPrevious()
    #expect(model.selectedID == "v-3")
}

@MainActor
@Test func browserFallsBackToFirstAndHandlesEmpty() {
    let model = ContentBrowserModel(items: library, todayIDs: ["yok"])
    #expect(model.selectedID == "v-1")
    #expect(model.positionText == "1 / 7")

    let empty = ContentBrowserModel(items: verses, todayIDs: [], filter: .hadith)
    #expect(empty.items.isEmpty)
    #expect(empty.selectedID == nil)
    #expect(empty.positionText == "0 / 0")
    #expect(!empty.canGoNext && !empty.canGoPrevious)
    empty.goNext()
    #expect(empty.current == nil)
}

@MainActor
@Test func browserSwipeSelectionUpdatesPosition() {
    let model = ContentBrowserModel(items: library, todayIDs: ["v-1"])
    model.selectedID = "h-1" // kaydırma (TabView seçimi)
    #expect(model.positionText == "5 / 7")
    #expect(model.canGoNext && model.canGoPrevious)
}

// MARK: - Gösterim tercihi

@MainActor
@Test func displayPreferencePersistsAcrossLaunches() {
    let store = makeStore()
    let model = makeModel(store: store)
    #expect(model.contentDisplayPreference.source == .daily)
    model.setContentDisplaySource(.favorites)
    #expect(model.contentDisplayPreference.source == .favorites)
    #expect(store.load(ContentDisplayPreference.self, from: ContentDisplayPreference.fileName)?.source == .favorites)
    #expect(makeModel(store: store).contentDisplayPreference.source == .favorites)
}

@MainActor
@Test func todayFollowsFavoritesPreferenceWithFallback() {
    let model = makeModel()
    model.contentItems = library
    let picker = DailyContentPicker()

    let daily = model.dailySelection(on: futureNow)
    #expect(daily.verse == picker.pick(from: verses, on: futureNow))
    #expect(daily.fallbackNote == nil)

    model.setContentDisplaySource(.favorites)
    let empty = model.dailySelection(on: futureNow)
    #expect(empty.cards == daily.cards) // favori yok: günlük seçime düşer
    #expect(empty.fallbackKinds == [.verse, .hadith])
    #expect(empty.fallbackNote == "Henüz favoriniz yok; günün içeriği gösteriliyor.")

    model.favorites.add("v-2")
    let favorites = model.dailySelection(on: futureNow)
    #expect(favorites.verse?.id == "v-2")
    #expect(favorites.hadith == daily.hadith)
    #expect(favorites.fallbackNote == "Favorilerinizde hadis yok; günün hadisi gösteriliyor.")
}

@Test func favoritesStateKeepsLegacyFileName() {
    #expect(FavoritesState.fileName == "favorites.json")
    #expect(FavoritesState.currentSchemaVersion == 1)
}
