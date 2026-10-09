import ContentKit
import Foundation
@testable import IlhamUI
import Testing

@MainActor
struct ShareCardTests {
    @Test func rendersPNGForVerseAndHadith() throws {
        let items = try ContentLibrary.bundled().items
        for kind in [ContentKind.verse, .hadith] {
            let item = try #require(items.first { $0.kind == kind })
            let data = try #require(ShareCardView.pngData(for: item))
            #expect(data.starts(with: [0x89, 0x50, 0x4E, 0x47])) // PNG imzası
            if let dir = ProcessInfo.processInfo.environment["ILHAM_SHARE_CARD_DIR"] {
                try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(kind).png"))
            }
        }
    }
}
