@testable import ContentKit
import CoreText
import Foundation
import Testing

/// Ayet ve duaların Arapçası Diyanet metnidir ve Diyanet'in mushaf yazı tipiyle gösterilir.
struct QuranFontTests {
    private func arabicTexts() throws -> [String] {
        let verses = try ContentLibrary.bundled().items(of: .verse)
        let duas = try DuaLibrary.bundled().categories.flatMap(\.items).filter { $0.kind == .verse }
        return (verses + duas).compactMap(\.arabic)
    }

    @Test func fontRegistersAndCoversEveryCharacter() throws {
        QuranFont.registerIfNeeded()
        let font = CTFontCreateWithName(QuranFont.name as CFString, 20, nil)
        #expect(CTFontCopyPostScriptName(font) as String == QuranFont.name)
        var scalars = Set<UInt16>()
        for text in try arabicTexts() {
            for unit in text.utf16 where unit != 0x20 { scalars.insert(unit) }
        }
        let missing = scalars.filter { unit in
            var character = unit
            var glyph: CGGlyph = 0
            return !CTFontGetGlyphsForCharacters(font, &character, &glyph, 1)
        }
        #expect(missing.isEmpty, "yazı tipinde olmayan karakterler: \(missing.map { String($0, radix: 16) })")
    }

    @Test func versesUseDiyanetTextAndAttribution() throws {
        let verses = try ContentLibrary.bundled().items(of: .verse)
        #expect(verses.allSatisfy { $0.attribution.contains("Diyanet") && !$0.attribution.contains("Tanzil") })
        // Tanzil Uthmani metnindeki vasıl elifi (ٱ) Diyanet yazımında yoktur.
        #expect(try arabicTexts().allSatisfy { !$0.contains("\u{0671}") })
    }
}
