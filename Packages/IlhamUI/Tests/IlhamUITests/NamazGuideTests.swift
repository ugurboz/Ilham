@testable import IlhamUI
import Testing

struct NamazGuideTests {
    private func unit(_ guide: String, _ title: String) throws -> PrayerUnit {
        let guide = try #require(NamazGuide.all.first { $0.id == guide })
        return try #require(guide.units.first { $0.title == title })
    }

    private func standing(_ unit: PrayerUnit, rekat: Int) throws -> GuideStep {
        try #require(unit.steps.first { $0.rekat == "\(rekat). rekat" && $0.title == "Kıyam" })
    }

    private func names(_ step: GuideStep) -> [String] { step.reads.map(\.recitation.name) }

    @Test func coversAllPrayersWithDiyanetRekatCounts() {
        let counts = Dictionary(uniqueKeysWithValues: NamazGuide.all.map { ($0.id, $0.units.map(\.rekats)) })
        #expect(counts["sabah"] == [2, 2])
        #expect(counts["ogle"] == [4, 4, 2])
        #expect(counts["ikindi"] == [4, 4])
        #expect(counts["aksam"] == [3, 2])
        #expect(counts["yatsi"] == [4, 4, 2])
        #expect(counts["vitir"] == [3])
        #expect(counts["cuma"] == [4, 2, 4])
        #expect(counts["bayram"] == [2])
    }

    @Test func everyUnitStartsWithTekbirAndEndsWithSelam() {
        for guide in NamazGuide.all {
            for unit in guide.units {
                let steps = unit.steps
                #expect(steps.first?.pose == .tekbir)
                #expect(steps.suffix(2).map(\.pose) == [.selamSag, .selamSol])
                #expect(steps.filter { $0.title == "Rükû" }.count == unit.rekats)
                #expect(steps.filter { $0.pose == .secde }.count == unit.rekats * 2)
            }
        }
    }

    @Test func farzSkipsSureAfterSecondRekat() throws {
        let farz = try unit("ogle", "Farz")
        #expect(names(try standing(farz, rekat: 2)).contains(Recitation.zammiSure.name))
        #expect(!names(try standing(farz, rekat: 3)).contains(Recitation.zammiSure.name))
        #expect(names(try standing(farz, rekat: 3)).first == Recitation.besmele.name)
        let sunnet = try unit("ogle", "İlk sünnet")
        #expect(names(try standing(sunnet, rekat: 4)).contains(Recitation.zammiSure.name))
    }

    @Test func gayriMuekkedSunnahDiffersAtFirstSitting() throws {
        let ikindi = try unit("ikindi", "Sünnet")
        let ogle = try unit("ogle", "İlk sünnet")
        let sitting = { (unit: PrayerUnit) in unit.steps.first { $0.title == "İlk oturuş" }.map(self.names) ?? [] }
        #expect(sitting(ikindi) == ["Ettehiyyâtü", "Allâhümme Salli", "Allâhümme Bârik"])
        #expect(sitting(ogle) == ["Ettehiyyâtü"])
        #expect(names(try standing(ikindi, rekat: 3)).first == Recitation.subhaneke.name)
        #expect(names(try standing(ogle, rekat: 3)).first == Recitation.besmele.name)
    }

    @Test func vitirHasKunutInThirdRekatOnly() throws {
        let vitir = try unit("vitir", "Vacip")
        let kunut = vitir.steps.filter { $0.title == "Kunut duaları" }
        #expect(kunut.count == 1)
        #expect(kunut.first?.rekat == "3. rekat")
        let index = try #require(vitir.steps.firstIndex { $0.title == "Kunut tekbiri" })
        #expect(vitir.steps[index - 1].title == "Kıyam")
        #expect(vitir.steps[index + 2].title == "Rükû")
    }

    @Test func bayramHasSixZevaidTekbirs() throws {
        let bayram = try unit("bayram", "Vacip")
        let zevaid = bayram.steps.filter { $0.title.hasSuffix("zevaid tekbiri") }
        #expect(zevaid.count == 6)
        #expect(zevaid.prefix(3).allSatisfy { $0.rekat == "1. rekat" })
        // İkinci rekatta tekbirler kıraatten sonradır; son tekbirden sonra eller salıverilip rükûa varılır.
        let second = bayram.steps.filter { $0.rekat == "2. rekat" }
        #expect(second.first?.title == "Kıyam")
        #expect(second[6].title == "Eller salıverilir")
        #expect(second[7].title == "Rükû")
    }

    @Test func congregationDoesNotReciteBehindImam() throws {
        let cuma = try unit("cuma", "Farz")
        #expect(names(try standing(cuma, rekat: 1)) == [Recitation.subhaneke.name])
        #expect(names(try standing(cuma, rekat: 2)).isEmpty)
    }

    @Test func subhanekeOmitsCenazeOnlyPhrase() {
        #expect(!Recitation.subhaneke.okunus.contains("celle"))
    }

    @Test func abdestHasFourFarz() {
        #expect(AbdestStep.all.filter(\.isFarz).map(\.title) == ["Yüz", "Kollar", "Baş", "Ayaklar"])
    }
}
