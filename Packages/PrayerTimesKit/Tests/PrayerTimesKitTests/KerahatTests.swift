import Foundation
@testable import PrayerTimesKit
import Testing

private let day = DayTimes(date: "2026-12-01", imsak: "06:20", gunes: "07:50", ogle: "12:55", ikindi: "15:20",
                           aksam: "17:40", yatsi: "19:05")
private let schedule = PrayerSchedule(timetable: DistrictTimetable(
    districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2, source: "test",
    generatedAt: Date(timeIntervalSince1970: 0), days: [day]))

private func at(_ time: String) -> Date {
    PrayerSchedule.makeDate(day: "2026-12-01", time: time, timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
}

@Test func threeWindowsFollowTheFatwa() {
    let windows = Kerahat.windows(on: day)
    #expect(windows.map(\.kind) == [.sunrise, .zenith, .sunset])
    #expect(windows[0].start == at("07:50") && windows[0].end == at("08:40")) // doğuştan 50 dk sonrasına
    #expect(windows[1].start == at("12:45") && windows[1].end == at("12:55")) // öğleye 10 dk kala
    #expect(windows[2].start == at("16:50") && windows[2].end == at("17:40")) // akşama 50 dk kala
}

@Test func currentWindowIsHalfOpen() {
    #expect(Kerahat.current(in: schedule, at: at("07:49")) == nil)
    #expect(Kerahat.current(in: schedule, at: at("07:50"))?.kind == .sunrise)
    #expect(Kerahat.current(in: schedule, at: at("08:39"))?.kind == .sunrise)
    #expect(Kerahat.current(in: schedule, at: at("08:40")) == nil)
    #expect(Kerahat.current(in: schedule, at: at("12:50"))?.kind == .zenith)
    #expect(Kerahat.current(in: schedule, at: at("12:55")) == nil) // öğle girdi
    #expect(Kerahat.current(in: schedule, at: at("17:00"))?.kind == .sunset)
    #expect(Kerahat.current(in: schedule, at: at("17:40")) == nil) // akşam girdi
}
