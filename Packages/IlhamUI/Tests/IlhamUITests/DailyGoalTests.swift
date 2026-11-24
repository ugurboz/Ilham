import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct DailyGoalTests {
    private func at(_ day: String, _ time: String = "12:00") -> Date {
        PrayerSchedule.makeDate(day: day, time: time, timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
    }

    private func completeDay(_ state: inout DailyGoalState, _ key: String) {
        state.days[key] = .init(items: Set(DailyGoalState.Item.allCases))
    }

    @Test func streakCountsConsecutiveCompleteDays() {
        var state = DailyGoalState()
        completeDay(&state, "2026-10-06")
        completeDay(&state, "2026-10-07")
        completeDay(&state, "2026-10-08")
        // Bugün henüz tamamlanmadı: seri dünden sayılır, bozulmaz.
        #expect(DailyGoalModel.streak(in: state, endingAt: at("2026-10-09")) == 3)
        completeDay(&state, "2026-10-09")
        #expect(DailyGoalModel.streak(in: state, endingAt: at("2026-10-09")) == 4)
        // Bir gün atlanınca seri sıfırlanır.
        #expect(DailyGoalModel.streak(in: state, endingAt: at("2026-10-11")) == 0)
    }

    @Test func halfDoneDayDoesNotCount() {
        var state = DailyGoalState()
        state.days["2026-10-08"] = .init(items: [.verse])
        #expect(DailyGoalModel.streak(in: state, endingAt: at("2026-10-08")) == 0)
    }

    @Test func togglesArePersisted() {
        let store = makeStore()
        let now = at("2026-10-09")
        let goal = DailyGoalModel(store: store, now: { now })
        goal.toggle(.verse)
        goal.toggle(.ikindi)
        let reloaded = DailyGoalModel(store: store, now: { now })
        #expect(reloaded.isDone(.verse) && !reloaded.isDone(.hadith))
        #expect(reloaded.isDone(.ikindi))
    }

    @Test func eveningReminderSkipsTodayWhenComplete() {
        let now = at("2026-10-09", "14:00")
        let open = AppModel.dailyGoalReminders(now: now, todayComplete: false)
        #expect(open.first?.fireDate == at("2026-10-09", "21:00"))
        #expect(open.count == 3)
        let done = AppModel.dailyGoalReminders(now: now, todayComplete: true)
        #expect(done.first?.fireDate == at("2026-10-10", "21:00"))
        #expect(!done.contains { $0.sound != .silent })
    }

    @Test func completingGoalRemovesTodaysReminderFromQueue() async {
        let notifications = FakeNotifications()
        let model = makeModel(notifications: notifications)
        await model.start()
        let reminderID = "ilham.hedef.\(DayCalendar.turkey.key(for: futureNow))"
        let before = await notifications.lastPlan ?? []
        let hadReminder = before.contains { $0.identifier == reminderID }
        model.dailyGoal.toggle(.verse)
        model.dailyGoal.toggle(.hadith)
        await model.rescheduleNotifications()
        let after = await notifications.lastPlan ?? []
        #expect(!after.contains { $0.identifier == reminderID })
        #expect(hadReminder || after.isEmpty == false)
    }
}
