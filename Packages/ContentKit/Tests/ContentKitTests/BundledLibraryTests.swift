import Foundation
import Testing
@testable import ContentKit

@Suite struct BundledLibraryTests {
    let library: ContentLibrary

    init() throws {
        library = try ContentLibrary.bundled()
    }

    @Test func loadsEnoughVerses() {
        #expect(library.items(of: .verse).count >= 300)
    }

    @Test func idsAreUnique() {
        let ids = library.items.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func noEmptyTexts() {
        for item in library.items {
            #expect(!(item.arabic ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(item.id) arapça boş")
            #expect(!item.turkish.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(item.id) meal boş")
            #expect(!item.reference.isEmpty && !item.attribution.isEmpty, "\(item.id) referans/atıf boş")
        }
    }

    @Test func pickerIsStableWithinADay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Istanbul"))
        let morning = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7, hour: 0, minute: 5)))
        let night = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7, hour: 23, minute: 55)))
        let nextDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 8, hour: 12)))

        let picker = DailyContentPicker()
        let verses = library.items(of: .verse)
        let today = try #require(picker.pick(from: verses, on: morning))
        #expect(picker.pick(from: verses, on: night) == today)
        #expect(picker.pick(from: verses.shuffled(), on: night) == today)
        #expect(picker.pick(from: verses, on: nextDay) != today)
    }
}
