@testable import ContentKit
import Foundation
import Testing

@Suite struct BundledLibraryTests {
    let library: ContentLibrary

    init() throws {
        library = try ContentLibrary.bundled()
    }

    @Test func loadsEnoughVerses() {
        #expect(library.items(of: .verse).count >= 300)
    }

    @Test func loadsEnoughHadiths() {
        #expect(library.items(of: .hadith).count >= 100)
    }

    @Test func hadithReferencesAreBukhariOrMuslim() {
        for item in library.items(of: .hadith) {
            #expect(item.reference.hasPrefix("Buhârî") || item.reference.hasPrefix("Müslim"), "\(item.id): \(item.reference)")
            #expect(item.id.hasPrefix("h-"), "\(item.id) hadis kimliği h- ile başlamalı")
        }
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

    @Test func hadithsAreOptional() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("ContentKitTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let verses = try #require(Bundle.module.url(forResource: "verses", withExtension: "json"))
        try FileManager.default.copyItem(at: verses, to: directory.appendingPathComponent("verses.json"))

        let onlyVerses = try ContentLibrary.bundled(in: try #require(Bundle(url: directory)))
        #expect(onlyVerses.items(of: .hadith).isEmpty)
        #expect(onlyVerses.items.count == library.items(of: .verse).count)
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

@Test func bundledDuasAreComplete() throws {
    let duas = try DuaLibrary.bundled()
    #expect(duas.categories.count >= 5)
    for category in duas.categories {
        #expect(!category.items.isEmpty, "\(category.id) boş")
        for item in category.items {
            #expect(!item.turkish.isEmpty && !item.reference.isEmpty)
            if item.kind == .verse { #expect(item.arabic?.isEmpty == false, "\(item.id) Arapçasız") }
        }
    }
}
