import Foundation
@testable import PrayerTimesKit
import Testing

/// 3 gün, 2026-07-10…12; yatsı 23:30 (ilçe saati).
private func schedule(utcOffsetMinutes: Int) -> PrayerSchedule {
    let rows = ["2026-07-10", "2026-07-11", "2026-07-12"].map {
        DayTimes(date: $0, utcOffsetMinutes: utcOffsetMinutes, imsak: "03:10", gunes: "05:05", ogle: "13:25",
                 ikindi: "17:40", aksam: "21:35", yatsi: "23:30")
    }
    return PrayerSchedule(timetable: DistrictTimetable(districtId: 1, districtName: "BERLIN", cityId: 1, cityName: "BERLIN",
                                                      countryId: 13, source: "test", generatedAt: Date(timeIntervalSince1970: 0),
                                                      days: rows))
}

private func turkey(_ day: String, _ time: String) throws -> Date {
    try #require(PrayerSchedule.makeDate(day: day, time: time, timeZone: PrayerSchedule.turkeyTimeZone))
}

@Test func turkishKeysAreUnchanged() throws {
    let date = try turkey("2026-07-10", "23:59")
    #expect(DayCalendar.turkey.key(for: date) == "2026-07-10")
    #expect(schedule(utcOffsetMinutes: 180).dayCalendar(at: date).key(for: date) == "2026-07-10")
}

@Test func berlinDayEndsAtBerlinMidnight() throws {
    let berlin = schedule(utcOffsetMinutes: 120) // CEST
    let late = try turkey("2026-07-11", "00:30") // Berlin 10 Temmuz 23:30
    let calendar = berlin.dayCalendar(at: late)
    #expect(calendar.timeZone.secondsFromGMT() == 7200)
    #expect(calendar.key(for: late) == "2026-07-10")
}

@Test func outsideTheTableUsesTheNearestRow() throws {
    let berlin = schedule(utcOffsetMinutes: 120)
    #expect(berlin.dayCalendar(at: try turkey("2026-01-01", "12:00")).timeZone.secondsFromGMT() == 7200)
    #expect(berlin.dayCalendar(at: try turkey("2027-01-01", "12:00")).timeZone.secondsFromGMT() == 7200)
}

@Test func prayedButtonMarksTheTableDayNotTheTurkishDay() throws {
    let berlin = schedule(utcOffsetMinutes: 120)
    let plan = NotificationPlanner.plan(schedule: berlin, districtName: "Berlin", preferences: .default,
                                        now: try turkey("2026-07-10", "00:00"))
    let yatsi = try #require(plan.first { $0.title == "Yatsı" })
    #expect(DayCalendar.turkey.key(for: yatsi.fireDate) == "2026-07-11") // Türkiye'de ertesi gün 00:30
    #expect(yatsi.userInfo[NotificationPlanner.dayInfoKey] == "2026-07-10")
}

@Test func momentsCarryTheirTableDay() {
    let moments = schedule(utcOffsetMinutes: 120).moments
    #expect(moments.filter { $0.day == "2026-07-10" }.count == Prayer.allCases.count)
}

@Test func isoKeyPadsMonthAndDayWithZeroes() {
    #expect(DayCalendar.isoKey(year: 2027, month: 2, day: 8) == "2027-02-08")
}
