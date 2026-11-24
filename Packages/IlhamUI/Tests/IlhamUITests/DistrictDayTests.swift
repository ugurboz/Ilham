import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

/// Yurt dışındaki ilçe (Berlin, yaz saati UTC+2): gün, ilçenin gece yarısında döner.
@MainActor
struct DistrictDayTests {
    private let berlin = DayCalendar(timeZone: TimeZone(secondsFromGMT: 2 * 3600) ?? .gmt)

    private func turkey(_ day: String, _ time: String) -> Date {
        PrayerSchedule.makeDate(day: day, time: time, timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
    }

    @Test func lateYatsiIsMarkedOnTheDistrictsDay() {
        let store = makeStore()
        let now = turkey("2026-07-11", "00:30") // Berlin 10 Temmuz 23:30
        let goal = DailyGoalModel(store: store, now: { now })
        goal.dayCalendar = { [berlin] in berlin }
        goal.toggle(.yatsi)
        #expect(goal.state.days["2026-07-10"]?.prayers == [.yatsi])
        #expect(goal.state.days["2026-07-11"] == nil)
        #expect(goal.isDone(.yatsi))
    }

    @Test func streakWalksBackInDistrictDays() {
        var state = DailyGoalState()
        for key in ["2026-07-09", "2026-07-10"] { state.days[key] = .init(items: Set(DailyGoalState.Item.allCases)) }
        let now = turkey("2026-07-11", "00:30")
        #expect(DailyGoalModel.streak(in: state, endingAt: now, dayCalendar: berlin) == 2)
        // Türkiye takvimiyle 11 Temmuz'dayız; dün (10) tamam, seri yine 2 ama bugün sayılmaz.
        #expect(DailyGoalModel.streak(in: state, endingAt: now, dayCalendar: .turkey) == 2)
    }

    @Test func eveningReminderIsAtNineInTheDistrict() {
        let now = turkey("2026-07-10", "12:00")
        let reminders = AppModel.dailyGoalReminders(now: now, todayComplete: false, dayCalendar: berlin)
        #expect(reminders.first?.fireDate == turkey("2026-07-10", "22:00")) // Berlin 21:00
        #expect(reminders.first?.identifier == "ilham.hedef.2026-07-10")
    }
}
