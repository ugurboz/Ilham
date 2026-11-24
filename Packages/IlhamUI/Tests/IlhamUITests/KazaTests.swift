import CoreKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct KazaTests {
    private func at(_ day: String) -> Date {
        PrayerSchedule.makeDate(day: day, time: "12:00", timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
    }

    private func makeModel(now: Date) -> KazaModel {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("KazaTests-\(UUID().uuidString)")
        return KazaModel(store: AppGroupStore(directory: directory), now: { now })
    }

    @Test func estimateCountsDaysAndRamadans() {
        let result = KazaEstimator.estimate(.init(puberty: at("2016-01-01"), start: at("2026-01-01"), isFemale: false,
                                                  periodDaysPerMonth: 6, includesVitir: true))
        #expect(result.perVakit == 3653)          // 10 yıl, 3 artık gün
        // 1437–1446 arası 10 Ramazan; her biri 29 ya da 30 gün.
        let ramadans = KazaEstimator.ramadans(after: at("2016-01-01"), until: at("2026-01-01"))
        #expect(ramadans.map(\.hijriYear) == Array(1437...1446))
        #expect(result.fasts == ramadans.reduce(0) { $0 + $1.days })
        #expect((290...300).contains(result.fasts))
    }

    @Test func periodDaysReducePrayersButNotFasts() {
        let male = KazaEstimator.estimate(.init(puberty: at("2016-01-01"), start: at("2026-01-01"), isFemale: false,
                                                periodDaysPerMonth: 6, includesVitir: true))
        let female = KazaEstimator.estimate(.init(puberty: at("2016-01-01"), start: at("2026-01-01"), isFemale: true,
                                                  periodDaysPerMonth: 6, includesVitir: true))
        #expect(female.perVakit < male.perVakit)
        #expect(male.perVakit - female.perVakit == 720) // ≈ 120 ay × 6 gün
        #expect(female.fasts == male.fasts)
    }

    @Test func daysToFinishUsesLargestRemaining() {
        #expect(KazaEstimator.daysToFinish(remaining: [.sabah: 100, .ogle: 40], perDay: 1) == 100)
        #expect(KazaEstimator.daysToFinish(remaining: [.sabah: 100, .ogle: 40], perDay: 3) == 34)
        #expect(KazaEstimator.daysToFinish(remaining: [:], perDay: 2) == 0)
    }

    @Test func prayingDecrementsAndCountsToday() {
        let model = makeModel(now: at("2026-10-09"))
        model.setUp(perVakit: [.sabah: 10, .vitir: 5], fasts: 3)
        model.pray(.sabah)
        model.pray(.sabah)
        model.pray(.vitir)
        #expect(model.state.remaining[.sabah] == 8)
        #expect(model.todayCount(.sabah) == 2)
        #expect(model.todayTotal == 3)
        model.undo()
        #expect(model.state.remaining[.vitir] == 5)
        #expect(model.todayTotal == 2)
        model.fasted()
        #expect(model.state.remainingFasts == 2)
    }

    @Test func missedRamadanFastAddsOncePerDay() {
        let model = makeModel(now: at("2027-02-20"))
        model.setUp(perVakit: [:], fasts: 0)
        model.missedRamadanFast()
        model.missedRamadanFast()
        #expect(model.state.remainingFasts == 1)
        #expect(model.isTodayRamadanMissed)
        model.undo()
        #expect(model.state.remainingFasts == 0)
        #expect(!model.isTodayRamadanMissed)
    }

    @Test func cannotGoBelowZero() {
        let model = makeModel(now: at("2026-10-09"))
        model.setUp(perVakit: [.ogle: 1], fasts: 0)
        model.pray(.ogle)
        model.pray(.ogle)
        model.fasted()
        #expect(model.state.remaining[.ogle] == 0)
        #expect(model.state.remainingFasts == 0)
    }

    @Test func pubertyDefaultsToFifteenWithinDiyanetRange() {
        let birth = at("2000-03-10")
        #expect(DayCalendar.turkey.key(for: KazaEstimator.pubertyDate(birth: birth)) == "2015-03-10")
        let male = KazaEstimator.pubertyRange(birth: birth, isFemale: false, now: at("2026-10-09"))
        let female = KazaEstimator.pubertyRange(birth: birth, isFemale: true, now: at("2026-10-09"))
        #expect(DayCalendar.turkey.key(for: male.lowerBound) == "2012-03-10")
        #expect(DayCalendar.turkey.key(for: female.lowerBound) == "2009-03-10")
        #expect(male.upperBound == KazaEstimator.pubertyDate(birth: birth))
        // Henüz 15 yaşını bitirmemiş biri için aralık bugünü geçmez.
        let young = KazaEstimator.pubertyRange(birth: at("2014-01-01"), isFemale: false, now: at("2026-10-09"))
        #expect(young.upperBound == at("2026-10-09"))
    }

    @Test func listsCompletedRamadansAfterPuberty() {
        // 1440 Ramazanı: 6 Mayıs – 4 Haziran 2019; 1448 Ramazanı (Şubat 2027) henüz gelmedi.
        let years = KazaEstimator.ramadans(after: at("2019-01-01"), until: at("2026-10-09")).map(\.hijriYear)
        #expect(years == Array(1440...1447))
        #expect(KazaEstimator.ramadans(after: at("2019-05-20"), until: at("2026-10-09")).first?.hijriYear == 1441)
        #expect(KazaEstimator.ramadans(after: at("2026-10-09"), until: at("2026-10-09")).isEmpty)
    }

    @Test func fastsStopAtTheDayPrayingStarted() {
        // Namaza Ramazan'dan önce başlayan, o Ramazan'ın orucunu borçlanmaz.
        let result = KazaEstimator.estimate(.init(puberty: at("2024-01-01"), start: at("2025-01-01"), isFemale: false,
                                                  periodDaysPerMonth: 0, includesVitir: true))
        #expect((29...30).contains(result.fasts)) // yalnızca 1445 (Mart 2024)
    }

    @Test func resetClearsEverything() {
        let model = makeModel(now: at("2026-10-09"))
        var notified = 0
        model.onSetUp = { notified += 1 }
        model.setUp(perVakit: [.sabah: 10], fasts: 3)
        model.pray(.sabah)
        model.reset()
        #expect(model.state == KazaState())
        #expect(!model.state.isSetUp && model.totalRemaining == 0)
        #expect(notified == 2)
        // Diskten yeniden okununca da sıfırdır.
        let day = at("2026-10-09")
        let reloaded = KazaModel(store: model.storeForTests, now: { day })
        #expect(!reloaded.state.isSetUp)
    }

    @Test func setupInputAndCompletedCountsAreKept() {
        let model = makeModel(now: at("2026-10-09"))
        let input = KazaState.SetupInput(birth: at("2000-01-01"), customPuberty: nil, start: at("2026-01-01"),
                                         isFemale: false, periodDaysPerMonth: 6, includesVitir: false)
        model.setUp(perVakit: [.sabah: 10, .ogle: 0], fasts: 2, input: input)
        #expect(model.state.setupInput == input)
        #expect(model.state.remaining[.ogle] == 0) // sıfır girilen vakit de saklanır
        model.pray(.sabah)
        model.pray(.sabah)
        model.fasted()
        model.undo()
        #expect(model.state.completed[.sabah] == 2)
        #expect(model.state.completedFasts == 0)
        // Düzenleyip yalnızca sayıları kaydetmek kurulum bilgilerini silmez.
        model.setUp(perVakit: [.sabah: 5], fasts: 1)
        #expect(model.state.setupInput == input && model.state.completed[.sabah] == 2)
    }

    @Test func perYearFastsAreSavedAndOldFilesStillLoad() throws {
        let model = makeModel(now: at("2026-10-09"))
        model.setUp(perVakit: [:], fasts: 12, missedFastsByYear: [1445: 7, 1446: 5, 1447: 0])
        #expect(model.state.missedFastsByYear == [1445: 7, 1446: 5])
        // Yeni alan eklenmeden önce kaydedilmiş dosya.
        let legacy = #"{"isSetUp":true,"remaining":["sabah",3],"remainingFasts":4,"prayedByDay":{},"fastedByDay":{},"missedRamadanDays":[],"perVakitPerDay":2}"#
        let state = try JSONDecoder().decode(KazaState.self, from: Data(legacy.utf8))
        #expect(state.remaining[.sabah] == 3 && state.perVakitPerDay == 2 && state.missedFastsByYear.isEmpty)
    }

    @Test func fastHistoryIsNotPrunedByPrayerDays() {
        let store = AppGroupStore(directory: FileManager.default.temporaryDirectory
            .appendingPathComponent("KazaTests-\(UUID().uuidString)"))
        let early = KazaModel(store: store, now: { [date = at("2026-09-01")] in date })
        early.setUp(perVakit: [.sabah: 10], fasts: 10)
        early.fasted()
        // Bir ay sonra yalnızca bir namaz kılındı: 1 Eylül'ün oruç kaydı (60 günden yeni) silinmemeli.
        let later = KazaModel(store: store, now: { [date = at("2026-10-01")] in date })
        later.pray(.sabah)
        #expect(later.state.fastedByDay["2026-09-01"] == 1)
        // 60 günden eski kayıtlar budanır.
        let much = KazaModel(store: store, now: { [date = at("2026-12-15")] in date })
        much.pray(.sabah)
        #expect(much.state.fastedByDay["2026-09-01"] == nil)
        #expect(much.state.prayedByDay["2026-10-01"] == nil)
        #expect(much.state.prayedByDay["2026-12-15"] != nil)
    }
}
