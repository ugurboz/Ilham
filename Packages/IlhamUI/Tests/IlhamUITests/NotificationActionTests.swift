@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct NotificationActionTests {
    @Test func prayedActionMarksTheNotificationsDay() {
        let model = makeModel()
        model.handleNotificationAction(NotificationPlanner.prayedAction, prayer: "yatsi", day: "2026-10-05")
        model.handleNotificationAction(NotificationPlanner.prayedAction, prayer: "yatsi", day: "2026-10-05")
        #expect(model.dailyGoal.state.days["2026-10-05"]?.prayers == [.yatsi])
    }

    @Test func kazaActionDecrementsMatchingVakit() {
        let model = makeModel()
        model.kaza.setUp(perVakit: [.sabah: 3], fasts: 0)
        model.handleNotificationAction(NotificationPlanner.kazaAction, prayer: "imsak", day: nil)
        model.handleNotificationAction(NotificationPlanner.kazaAction, prayer: "gunes", day: nil)
        model.handleNotificationAction("com.apple.UNNotificationDefaultActionIdentifier", prayer: "imsak", day: nil)
        #expect(model.kaza.state.remaining[.sabah] == 2)
        #expect(model.kaza.todayCount(.sabah) == 1)
    }
}
