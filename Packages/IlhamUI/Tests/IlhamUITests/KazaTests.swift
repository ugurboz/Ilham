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
        #expect(result.fasts == 10 * 30)          // 3653 / 354,37 ≈ 10 Ramazan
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
        #expect(DailyGoalModel.key(for: KazaEstimator.pubertyDate(birth: birth)) == "2015-03-10")
        let male = KazaEstimator.pubertyRange(birth: birth, isFemale: false, now: at("2026-10-09"))
        let female = KazaEstimator.pubertyRange(birth: birth, isFemale: true, now: at("2026-10-09"))
        #expect(DailyGoalModel.key(for: male.lowerBound) == "2012-03-10")
        #expect(DailyGoalModel.key(for: female.lowerBound) == "2009-03-10")
        #expect(male.upperBound == KazaEstimator.pubertyDate(birth: birth))
        // Henüz 15 yaşını bitirmemiş biri için aralık bugünü geçmez.
        let young = KazaEstimator.pubertyRange(birth: at("2014-01-01"), isFemale: false, now: at("2026-10-09"))
        #expect(young.upperBound == at("2026-10-09"))
    }
}
