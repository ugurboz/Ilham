import Foundation
@testable import PrayerTimesKit
import Testing

private func weekTimetable(days: Int) -> DistrictTimetable {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 5)) ?? .distantPast
    let rows = (0..<days).map { offset -> DayTimes in
        let date = calendar.date(byAdding: .day, value: offset, to: start) ?? start
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return DayTimes(date: day, imsak: "05:40", gunes: "07:03", ogle: "12:58", ikindi: "16:06", aksam: "18:42", yatsi: "20:00")
    }
    return DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2,
                             source: "test", generatedAt: Date(timeIntervalSince1970: 0), days: rows)
}

private let start: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    return calendar.date(from: DateComponents(year: 2026, month: 10, day: 5, hour: 0)) ?? .distantPast
}()

@Test func plansThirtyFivePrayersPlusReminder() {
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 30)), districtName: "İstanbul",
                                        preferences: .default, now: start)
    #expect(plan.count == 36)
    #expect(plan.count <= 64)
    #expect(!plan.contains { $0.title == "Güneş" })
    #expect(plan.last?.identifier == NotificationPlanner.refreshReminderIdentifier)
    #expect(Set(plan.map(\.identifier)).count == plan.count)
}

@Test func respectsPreferencesAndPastMoments() {
    let now = start.addingTimeInterval(13 * 3600) // 13:00, öğle geçti
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 2)), districtName: "İstanbul",
                                        preferences: NotificationPreferences(enabledPrayers: [.aksam]), now: now)
    #expect(plan.map(\.title) == ["Akşam", "Akşam", "Vakit bildirimleri duraklayacak"])
}

@Test func emptyScheduleProducesNothing() {
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 1)), districtName: "X",
                                        preferences: .default, now: start.addingTimeInterval(3 * 86_400))
    #expect(plan.isEmpty)
}
