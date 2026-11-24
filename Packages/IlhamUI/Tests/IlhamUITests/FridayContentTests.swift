import ContentKit
@testable import IlhamUI
import Testing

struct FridayContentTests {
    @Test func fridayHadithIsInTheBundledLibrary() throws {
        let item = try #require(FridayContent.item(in: try ContentLibrary.bundled().items))
        #expect(item.kind == .hadith)
        #expect(item.turkish.contains("Cuma günü"))
    }

    @Test func shareTextOpensWithGreetingAndEndsWithAppStoreLink() {
        let item = ContentItem(id: "h-1", kind: .hadith, arabic: nil, turkish: "Metin.", reference: "Buhârî, 6400",
                               attribution: "Sahîh-i Buhârî")
        #expect(FridayContent.shareText(for: item)
            == "Hayırlı Cumalar\n\nMetin.\n— Buhârî, 6400\n\nİlham ile paylaşıldı: https://apps.apple.com/tr/app/id6821627022")
    }
}
