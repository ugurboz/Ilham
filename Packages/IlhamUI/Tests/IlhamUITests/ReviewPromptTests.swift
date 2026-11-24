import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

struct ReviewPromptTests {
    private let now = Date(timeIntervalSince1970: 2_000_000_000)

    private func goal(activeDays: Int, today: Bool = true) -> DailyGoalState {
        var state = DailyGoalState()
        for index in 0..<activeDays {
            var day = DailyGoalState.Day()
            day.prayers = [.ogle]
            state.days[index == 0 && today ? "today" : "d\(index)"] = day
        }
        return state
    }

    private func ask(_ state: DailyGoalState, last: Date? = nil, lastVersion: String? = nil) -> Bool {
        ReviewPromptPolicy.shouldRequest(goal: state, todayKey: "today", lastRequestAt: last, lastRequestVersion: lastVersion,
                                         currentVersion: "1.1", now: now)
    }

    @Test func asksEngagedUserAfterMarkingToday() {
        #expect(ask(goal(activeDays: 5)))
    }

    @Test func neverAsksNewOrIdleUsers() {
        #expect(!ask(goal(activeDays: 4)))
        #expect(!ask(goal(activeDays: 8, today: false))) // bugün işaretlemedi: olumlu an değil
    }

    @Test func respectsVersionAndInterval() {
        let state = goal(activeDays: 10)
        #expect(!ask(state, lastVersion: "1.1"))
        #expect(!ask(state, last: now.addingTimeInterval(-30 * 86_400), lastVersion: "1.0"))
        #expect(ask(state, last: now.addingTimeInterval(-121 * 86_400), lastVersion: "1.0"))
    }

    @Test func recordPersists() throws {
        let defaults = try #require(UserDefaults(suiteName: "review-\(UUID().uuidString)"))
        let record = ReviewPromptRecord(defaults: defaults)
        #expect(record.lastRequestAt == nil)
        record.recordRequest(at: now, version: "1.1")
        #expect(record.lastRequestAt == now && record.lastRequestVersion == "1.1")
    }
}
