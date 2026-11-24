@testable import ContentKit
import Testing

private let items = [
    ContentItem(id: "v1", kind: .verse, arabic: "فَٱذْكُرُونِىٓ أَذْكُرْكُمْ", turkish: "O halde beni anın, ben de sizi anayım.",
                reference: "Bakara 2:152", attribution: "t"),
    ContentItem(id: "h1", kind: .hadith, arabic: nil, turkish: "Ameller ancak niyetlere göredir. Şükür ve Sabır.",
                reference: "Buhârî, 1", attribution: "t"),
]

@Test func turkishSearchIgnoresCaseAccentsAndOrder() {
    #expect(ContentSearch.search("NİYETLERE", in: items).map(\.id) == ["h1"])
    #expect(ContentSearch.search("sukur sabir", in: items).map(\.id) == ["h1"])
    #expect(ContentSearch.search("sabır şükür", in: items).map(\.id) == ["h1"])
    #expect(ContentSearch.search("buhari 1", in: items).map(\.id) == ["h1"])
    #expect(ContentSearch.search("bakara 2 152", in: items).map(\.id) == ["v1"])
    #expect(ContentSearch.search("  ", in: items).isEmpty)
}

@Test func arabicSearchIgnoresHarakat() {
    #expect(ContentSearch.search("اذكروني", in: items).map(\.id) == ["v1"])
    #expect(ContentSearch.search("أذكركم", in: items).map(\.id) == ["v1"])
}

@Test func prebuiltIndexMatchesOneShotSearch() throws {
    let items = try ContentLibrary.bundled().items
    let index = ContentSearchIndex(items: items)
    #expect(index.count == items.count)
    for query in ["namaz", "sabır şükür", "buhari 1", "الحمد", "  ", "Âl-i İmrân"] {
        #expect(index.search(query).map(\.id) == ContentSearch.search(query, in: items).map(\.id))
    }
}
