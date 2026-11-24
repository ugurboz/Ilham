@testable import ContentKit
import Foundation
import Testing

@Test func bundledListIsCompleteAndSourced() throws {
    let esma = try EsmaulHusna.bundled()
    #expect(esma.names.count == 99)
    #expect(esma.names.map(\.number) == Array(1...99))
    #expect(esma.names.first?.name == "Allah")
    #expect(esma.names.last?.name == "es-Sabûr")
    #expect(esma.names.allSatisfy { !$0.arabic.isEmpty && !$0.meaning.isEmpty })
    #expect(esma.sourceURL.host() == "kurul.diyanet.gov.tr")
}

@Test func searchIgnoresTurkishCaseAndCircumflex() throws {
    let esma = try EsmaulHusna.bundled()
    #expect(esma.search("rahman").map(\.name).contains("er-Rahmân"))
    #expect(esma.search("RAHİM").map(\.name).contains("er-Rahîm"))
    #expect(esma.search("affeden").contains { $0.name == "el-Gafûr" || $0.name == "el-Afüvv" })
    #expect(esma.search("").count == 99)
}
