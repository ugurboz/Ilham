import Foundation
@testable import PrayerTimesKit
import Testing

/// 2026-11-16 (Pazartesi) … 2026-11-29; Cumalar 20 ve 27 Kasım.
private func schedule(days: Int = 14, utcOffsetMinutes: Int = 180) -> PrayerSchedule {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: 16)) ?? .distantPast
    let rows = (0..<days).map { offset -> DayTimes in
        let date = calendar.date(byAdding: .day, value: offset, to: start) ?? start
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return DayTimes(date: day, utcOffsetMinutes: utcOffsetMinutes, imsak: "06:20", gunes: "07:48", ogle: "12:58",
                        ikindi: "15:27", aksam: "17:47", yatsi: "19:10")
    }
    return PrayerSchedule(timetable: DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539,
                                                      cityName: "İSTANBUL", countryId: 2, source: "test",
                                                      generatedAt: Date(timeIntervalSince1970: 0), days: rows))
}

private func at(_ day: String, _ time: String) throws -> Date {
    try #require(PrayerSchedule.makeDate(day: day, time: time, timeZone: PrayerSchedule.turkeyTimeZone))
}

@Test func recognisesFridayFromTheDateString() throws {
    let days = schedule().days
    #expect(days.filter(Friday.isFriday).map(\.date) == ["2026-11-20", "2026-11-27"])
}

@Test func statusOnlyOnFriday() throws {
    #expect(Friday.status(in: schedule(), at: try at("2026-11-19", "23:59")) == nil)
    #expect(Friday.status(in: schedule(), at: try at("2026-11-21", "00:00")) == nil)
    let morning = try #require(Friday.status(in: schedule(), at: try at("2026-11-20", "00:00")))
    #expect(morning.date == "2026-11-20")
    #expect(morning.prayerTime == "12:58")
    #expect(morning.prayerDate == (try at("2026-11-20", "12:58")))
    #expect(Friday.status(in: schedule(), at: try at("2026-11-20", "23:59")) != nil)
}

@Test func prayerPassesAtNoon() throws {
    let status = try #require(Friday.status(in: schedule(), at: try at("2026-11-20", "09:00")))
    #expect(!status.hasPrayerStarted(at: try at("2026-11-20", "12:57")))
    #expect(status.hasPrayerStarted(at: try at("2026-11-20", "12:58")))
}

@Test func fridayFollowsTheDistrictsOwnCalendar() throws {
    // Almanya (UTC+1): Türkiye'de Cumartesi 01:30 iken ilçede hâlâ Cuma 23:30.
    let berlin = schedule(utcOffsetMinutes: 60)
    let lateFriday = try at("2026-11-21", "01:30")
    #expect(Friday.status(in: berlin, at: lateFriday)?.date == "2026-11-20")
}

@Test func remindsAnHourBeforeFridayNoon() throws {
    let reminders = NotificationPlanner.fridayReminders(schedule: schedule(), districtName: "İstanbul",
                                                        now: try at("2026-11-16", "00:00"),
                                                        until: try at("2026-11-30", "00:00"), sound: .zil)
    #expect(reminders.map(\.identifier) == ["ilham.cuma.2026-11-20", "ilham.cuma.2026-11-27"])
    let first = try #require(reminders.first)
    #expect(first.fireDate == (try at("2026-11-20", "11:58")))
    #expect(first.title == "Hayırlı Cumalar")
    #expect(first.body == "İstanbul için öğle vakti 12:58'de giriyor; Cuma namazına hazırlanabilirsiniz.")
    #expect(first.sound == .zil)
    #expect(!first.isTimeSensitive)
}

@Test func fridayRemindersRespectNowAndHorizon() throws {
    let afterFirst = NotificationPlanner.fridayReminders(schedule: schedule(), districtName: "İstanbul",
                                                         now: try at("2026-11-20", "11:58"),
                                                         until: try at("2026-11-27", "11:57"), sound: .zil)
    #expect(afterFirst.isEmpty)
}

@Test func planIncludesFridayReminderUnlessTurnedOff() throws {
    let now = try at("2026-11-16", "00:00")
    let on = NotificationPlanner.plan(schedule: schedule(), districtName: "İstanbul", preferences: .default, now: now)
    #expect(on.contains { $0.identifier == "ilham.cuma.2026-11-20" })
    var preferences = NotificationPreferences.default
    preferences.remindsFriday = false
    let off = NotificationPlanner.plan(schedule: schedule(), districtName: "İstanbul", preferences: preferences, now: now)
    #expect(!off.contains { $0.identifier.hasPrefix("ilham.cuma.") })
}

@Test func fridayPreferenceDefaultsOnForOlderFiles() throws {
    let legacy = #"{"settings":{},"includesContent":true}"#
    let decoded = try JSONDecoder().decode(NotificationPreferences.self, from: Data(legacy.utf8))
    #expect(decoded.remindsFriday)
}
