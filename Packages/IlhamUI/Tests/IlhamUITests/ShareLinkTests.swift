import ContentKit
@testable import IlhamUI
import Testing

struct ShareLinkTests {
    @Test func sharedVerseEndsWithAppStoreLink() {
        let item = ContentItem(id: "v-1", kind: .verse, arabic: nil, turkish: "Metin.", reference: "Bakara 2:155",
                               attribution: "Diyanet")
        #expect(item.shareText == "Metin.\n— Bakara 2:155\n\nİlham ile paylaşıldı: https://apps.apple.com/tr/app/id6821627022")
    }
}
