@testable import ContentKit
import CoreKit
import Foundation
import Testing

private func item(_ id: String, _ kind: ContentKind) -> ContentItem {
    ContentItem(id: id, kind: kind, arabic: nil, turkish: "Metin \(id)", reference: "Ref \(id)", attribution: "test")
}

private let verses = (1...9).map { item("v-\($0)", .verse) }
private let hadiths = (1...6).map { item("h-\($0)", .hadith) }
private let library = verses + hadiths
private let start = Date(timeIntervalSince1970: 1_800_000_000)
private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

private func shown(
    _ kind: ContentKind, favorites: [String], source: ContentDisplayPreference.Source, on date: Date
) -> DisplayedContent? {
    DisplayedContentSelector.select(kind: kind, from: library, favoriteIDs: favorites, source: source, on: date)
}

@Test func dailySourceMatchesPickerPerKind() {
    let picker = DailyContentPicker()
    for offset in 0..<20 {
        let verse = DisplayedContentSelector.select(kind: .verse, from: library, favoriteIDs: ["v-1"], source: .daily, on: day(offset))
        #expect(verse == DisplayedContent(item: picker.pick(from: verses, on: day(offset)) ?? verses[0], isFallback: false))
        let hadith = DisplayedContentSelector.select(kind: .hadith, from: library, favoriteIDs: [], source: .daily, on: day(offset))
        #expect(hadith?.item.kind == .hadith)
        #expect(hadith?.item == picker.pick(from: hadiths, on: day(offset)))
    }
}

@Test func favoritesSourcePicksOnlyFavoritesOfKind() {
    let favorites = ["h-2", "v-3", "v-7", "silinmis"]
    var seen: Set<String> = []
    for offset in 0..<20 {
        let verse = shown(.verse, favorites: favorites, source: .favorites, on: day(offset))
        #expect(verse?.isFallback == false)
        #expect(["v-3", "v-7"].contains(verse?.item.id ?? ""))
        seen.insert(verse?.item.id ?? "")
        let hadith = shown(.hadith, favorites: favorites, source: .favorites, on: day(offset))
        #expect(hadith == DisplayedContent(item: hadiths[1], isFallback: false))
    }
    #expect(seen == ["v-3", "v-7"]) // favoriler günden güne döner
}

@Test func favoritesSourceFallsBackToDailyWhenNoFavoritesOfKind() {
    let picker = DailyContentPicker()
    for favorites in [[], ["h-1"], ["kutuphanede-yok"]] {
        let shown = shown(.verse, favorites: favorites, source: .favorites, on: day(3))
        #expect(shown?.isFallback == true)
        #expect(shown?.item == picker.pick(from: verses, on: day(3)))
    }
}

@Test func selectionIsDeterministicAndOrderIndependent() {
    let favorites = ["v-2", "v-5", "v-8"]
    for offset in 0..<10 {
        let first = shown(.verse, favorites: favorites, source: .favorites, on: day(offset))
        let again = DisplayedContentSelector.select(
            kind: .verse, from: library.reversed(), favoriteIDs: favorites.reversed(), source: .favorites, on: day(offset)
        )
        #expect(first == again)
    }
}

@Test func emptyKindReturnsNil() {
    #expect(DisplayedContentSelector.select(kind: .hadith, from: verses, favoriteIDs: [], source: .daily, on: start) == nil)
    #expect(DisplayedContentSelector.select(kind: .hadith, from: verses, favoriteIDs: ["v-1"], source: .favorites, on: start) == nil)
}

// MARK: - Kalıcılık

private func makeStore() -> AppGroupStore {
    AppGroupStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("ContentKitTests-\(UUID().uuidString)"))
}

@Test func legacyFavoritesFileStillDecodes() throws {
    let store = makeStore()
    try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
    // Önceki sürümün (IlhamUI.FavoritesState) yazdığı dosya.
    let legacy = """
    {"schemaVersion":1,"savedAt":"2026-10-01T08:00:00Z","value":{"entries":[
      {"id":"hadith-bukhari-13","addedAt":"2026-10-01T07:59:00Z"},
      {"id":"verse-2-286","addedAt":"2026-09-30T20:00:00Z"}
    ]}}
    """
    try Data(legacy.utf8).write(to: store.url(for: "favorites.json"))
    #expect(FavoritesState.fileName == "favorites.json")
    let state = try #require(store.load(FavoritesState.self, from: FavoritesState.fileName))
    #expect(state.ids == ["hadith-bukhari-13", "verse-2-286"])
    #expect(state.entries[1].addedAt == Date(timeIntervalSince1970: 1_790_798_400))
}

@Test func favoritesRoundTripKeepsShape() throws {
    let store = makeStore()
    let state = FavoritesState(entries: [FavoritesState.Entry(id: "v-1", addedAt: start)])
    try store.save(state, to: FavoritesState.fileName)
    #expect(store.load(FavoritesState.self, from: FavoritesState.fileName) == state)
    let raw = try JSONSerialization.jsonObject(with: Data(contentsOf: store.url(for: FavoritesState.fileName))) as? [String: Any]
    let value = raw?["value"] as? [String: Any]
    let entries = value?["entries"] as? [[String: Any]]
    #expect(Set(entries?.first?.keys.map { $0 } ?? []) == ["id", "addedAt"])
}

@Test func displayPreferencePersistsAndDefaultsToDaily() throws {
    let store = makeStore()
    #expect(store.load(ContentDisplayPreference.self, from: ContentDisplayPreference.fileName) == nil)
    #expect(ContentDisplayPreference.default.source == .daily)
    try store.save(ContentDisplayPreference(source: .favorites), to: ContentDisplayPreference.fileName)
    #expect(store.load(ContentDisplayPreference.self, from: ContentDisplayPreference.fileName)?.source == .favorites)
}
