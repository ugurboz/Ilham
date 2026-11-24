@testable import ContentKit
import Testing

@Test func bundledMealHasAllSurahsAndVerses() throws {
    let meal = try QuranMeal.bundled()
    #expect(meal.surahs.count == 114)
    #expect(meal.surahs.map(\.verseCount).reduce(0, +) == 6236)
    #expect(meal.surah(2)?.verseCount == 286)
    #expect(meal.surah(1)?.name == "Fâtiha")
    #expect(meal.surah(1)?.block(containing: 3)?.label == "2–4")
    #expect(meal.source.contains("Diyanet"))
    for surah in meal.surahs {
        #expect(surah.verses.first?.from == 1)
        #expect(surah.verses.last?.to == surah.verseCount)
    }
}

@Test func searchIgnoresCaseAndCircumflex() throws {
    let meal = try QuranMeal.bundled()
    let results = meal.search("ALEMLERIN RABBI")
    #expect(results.first?.surah == 1)
    #expect(meal.search("al").isEmpty)
}

@Test func everyBlockCarriesItsArabicVerses() throws {
    let meal = try QuranMeal.bundled()
    #expect(meal.arabicSource?.contains("Diyanet") == true)
    for surah in meal.surahs {
        for verse in surah.verses {
            #expect(verse.arabic?.count == verse.to - verse.from + 1, "\(surah.number):\(verse.label)")
        }
    }
    let fatiha = try #require(meal.surah(1)?.block(containing: 3))
    #expect(fatiha.arabicText?.hasSuffix("\u{FD3F}4\u{FD3E}") == true)
    #expect(fatiha.arabicText?.contains("\u{FD3F}2\u{FD3E}") == true)
}

@Test func quranSearchFoldsTurkishLettersLikeContentSearch() throws {
    let meal = try QuranMeal.bundled()
    let plain = meal.search("sukredin").map(\.id)
    #expect(!plain.isEmpty)
    #expect(plain == meal.search("şükredin").map(\.id))
    #expect(meal.search("ŞÜKREDİN").map(\.id) == plain)
}
