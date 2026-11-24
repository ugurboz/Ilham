import ContentKit
@testable import IlhamUI
import Testing

/// UX-09: dualar "Kaydettiklerim"de kayboluyordu; favoriler yalnızca ayet+hadis listesiyle eşleniyordu.
@MainActor
struct ContentCorpusTests {
    @Test func corpusIncludesEveryDuaExactlyOnce() throws {
        let duas = try DuaLibrary.bundled().categories.flatMap(\.items)
        let corpus = ContentCorpus.all([])
        #expect(Set(corpus.map(\.id)) == Set(duas.map(\.id)))
        #expect(corpus.count == Set(corpus.map(\.id)).count)
    }

    @Test func dailyItemsWinOverDuplicateDuaIDs() throws {
        let dua = try #require(try DuaLibrary.bundled().categories.first?.items.first)
        let corpus = ContentCorpus.all([dua])
        #expect(corpus.filter { $0.id == dua.id }.count == 1)
    }
}
