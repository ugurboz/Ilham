import CoreKit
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

@Test func addsReminderBeforePrayerAndRespectsSilentSound() {
    let now = start.addingTimeInterval(13 * 3600) // 13:00
    var preferences = NotificationPreferences(enabledPrayers: [.aksam])
    preferences.update(.aksam) {
        $0.reminderMinutes = 15
        $0.sound = .silent
    }
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 1)), districtName: "İstanbul",
                                        preferences: preferences, now: now)
    #expect(plan.map(\.title) == ["Akşam vaktine 15 dakika", "Akşam", "Vakit bildirimleri duraklayacak"])
    #expect(plan[0].body == "İstanbul için akşam vakti 18:42'de giriyor.")
    #expect(plan[1].fireDate.timeIntervalSince(plan[0].fireDate) == 15 * 60)
    #expect(plan[0].isSilent && plan[1].isSilent)
    #expect(!plan[2].isSilent)
}

@Test func remindersNeverExceedSystemLimit() {
    var preferences = NotificationPreferences.default
    for prayer in Prayer.allCases { preferences.update(prayer) { $0.reminderMinutes = 10 } }
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 30)), districtName: "İstanbul",
                                        preferences: preferences, now: start)
    #expect(plan.count == 64)
    #expect(Set(plan.map(\.identifier)).count == plan.count)
    #expect(zip(plan, plan.dropFirst()).allSatisfy { $0.fireDate <= $1.fireDate })
}

@Test func appendsSnippetOnlyWhenEnabledAndStable() {
    let schedule = PrayerSchedule(timetable: weekTimetable(days: 1))
    let snippets = ["“Bir.” (Buhârî, 1)", "“İki.” (Buhârî, 2)", "“Üç.” (Buhârî, 3)"]
    let first = NotificationPlanner.plan(schedule: schedule, districtName: "X", preferences: .default, now: start, snippets: snippets)
    let again = NotificationPlanner.plan(schedule: schedule, districtName: "X", preferences: .default,
                                         now: start.addingTimeInterval(60), snippets: snippets)
    #expect(first[0].body.hasPrefix("X için imsak vakti girdi.\n\n“"))
    #expect(first == again) // bildirim saatine göre seçilir; yeniden kurulumda değişmez
    let off = NotificationPreferences(enabledPrayers: NotificationPreferences.default.enabledPrayers, includesContent: false)
    let plain = NotificationPlanner.plan(schedule: schedule, districtName: "X", preferences: off, now: start, snippets: snippets)
    #expect(plain[0].body == "X için imsak vakti girdi.")
}

@Test func legacyPreferencesKeepEnabledPrayers() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let store = AppGroupStore(directory: directory)
    try store.save(LegacyNotificationPreferencesV1(enabledPrayers: [.gunes, .aksam]), to: NotificationPreferences.fileName)
    let loaded = NotificationPreferences.load(from: store)
    #expect(loaded.enabledPrayers == [.gunes, .aksam])
    #expect(loaded.setting(for: .aksam).reminderMinutes == nil)
    #expect(loaded.includesContent)
}
