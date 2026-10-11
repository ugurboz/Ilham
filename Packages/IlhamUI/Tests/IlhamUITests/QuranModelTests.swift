import CoreKit
import Foundation
@testable import IlhamUI
import Testing

@MainActor
struct QuranModelTests {
    @Test func bookmarksAndPositionPersist() async throws {
        let store = makeStore()
        let model = QuranModel(store: store)
        model.toggleBookmark(surah: 2, verse: 255)
        model.toggleBookmark(surah: 1, verse: 1)
        model.markRead(surah: 18, verse: 10)
        model.save()
        #expect(model.isBookmarked(surah: 2, verse: 255))

        let reopened = QuranModel(store: store)
        #expect(reopened.state.bookmarks.map(\.position.surah) == [1, 2])
        #expect(reopened.state.lastRead == .init(surah: 18, verse: 10))
        reopened.toggleBookmark(surah: 2, verse: 255)
        #expect(!reopened.isBookmarked(surah: 2, verse: 255))
    }

    @Test func textModePersistsAndOldFilesDefaultToTurkish() throws {
        let store = makeStore()
        let model = QuranModel(store: store)
        #expect(model.state.textMode == .turkish)
        model.setTextMode(.arabic)
        #expect(QuranModel(store: store).state.textMode == .arabic)
        #expect(QuranReadingState.TextMode.both.showsArabic && QuranReadingState.TextMode.both.showsTurkish)
        // Metin seçimi eklenmeden önce kaydedilmiş dosya.
        let legacy = #"{"lastRead":{"surah":2,"verse":5},"bookmarks":[]}"#
        let state = try JSONDecoder().decode(QuranReadingState.self, from: Data(legacy.utf8))
        #expect(state.textMode == .turkish && state.lastRead == .init(surah: 2, verse: 5))
    }

    @Test func loadsBundledMeal() async {
        let model = QuranModel(store: makeStore())
        await model.load()
        #expect(model.meal?.surahs.count == 114)
        #expect(!model.loadFailed)
    }

    @Test func surahNameSearchIgnoresTurkishCharacters() {
        #expect(QuranSearchText.matches("Fâtiha", "fatiha"))
        #expect(QuranSearchText.matches("İsrâ", "ISRA"))
        #expect(QuranSearchText.matches("Şuarâ", "suara"))
    }
}
