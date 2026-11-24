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

    @Test func releaseMealIfIdleReleasesWhenHiddenAndPreservesState() async {
        let model = QuranModel(store: makeStore())
        await model.load()
        #expect(model.meal?.surahs.count == 114)

        model.markRead(surah: 2, verse: 255)
        model.toggleBookmark(surah: 1, verse: 1)
        model.setTextMode(.both)

        model.releaseMealIfIdle(isVisible: false)
        #expect(model.meal == nil)
        #expect(model.state.lastRead == .init(surah: 2, verse: 255))
        #expect(model.isBookmarked(surah: 1, verse: 1))
        #expect(model.state.textMode == .both)

        await model.load()
        #expect(model.meal?.surahs.count == 114)
    }

    @Test func releaseMealIfIdleKeepsMealWhenVisible() async {
        let model = QuranModel(store: makeStore())
        await model.load()
        #expect(model.meal != nil)

        model.releaseMealIfIdle(isVisible: true)
        #expect(model.meal != nil)
    }

    @Test func setVisibleTracksVisibilityForMemoryRelease() async {
        let model = QuranModel(store: makeStore())
        await model.load()
        model.setVisible(true)
        #expect(model.isVisible)
        model.releaseMealIfIdle(isVisible: model.isVisible)
        #expect(model.meal != nil)

        model.setVisible(false)
        #expect(!model.isVisible)
        model.releaseMealIfIdle(isVisible: model.isVisible)
        #expect(model.meal == nil)
    }
}
