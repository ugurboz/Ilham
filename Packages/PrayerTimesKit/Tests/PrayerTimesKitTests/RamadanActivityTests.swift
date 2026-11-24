import Foundation
@testable import PrayerTimesKit
import Testing

private func ramadanSchedule() -> PrayerSchedule {
    let rows = [("2027-02-08", "1448-09-01"), ("2027-02-09", "1448-09-02"), ("2027-02-10", "1448-09-03")]
    let days = rows.map {
        DayTimes(date: $0.0, imsak: "06:10", gunes: "07:35", ogle: "13:20", ikindi: "16:10", aksam: "18:30", yatsi: "19:50",
                 hijri: $0.1)
    }
    return PrayerSchedule(timetable: DistrictTimetable(
        districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2, source: "test",
        generatedAt: Date(timeIntervalSince1970: 0), days: days
    ))
}

private func at(_ day: String, _ time: String) -> Date {
    PrayerSchedule.makeDate(day: day, time: time, timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
}

@Test func iftarCountdownStartsSixHoursBefore() throws {
    let schedule = ramadanSchedule()
    #expect(RamadanActivityPlanner.content(schedule: schedule, now: at("2027-02-09", "12:00")) == nil) // 6,5 sa kala
    let content = try #require(RamadanActivityPlanner.content(schedule: schedule, now: at("2027-02-09", "13:00")))
    #expect(content.phase == .iftar)
    #expect(content.fastDay == 2)
    #expect(content.target == at("2027-02-09", "18:30"))
    #expect(content.targetTime == "18:30")
    #expect(RamadanActivityPlanner.staleDate(for: content) == at("2027-02-09", "18:50"))
}

@Test func sahurCountdownAfterMidnightTargetsNextImsak() throws {
    let schedule = ramadanSchedule()
    #expect(RamadanActivityPlanner.content(schedule: schedule, now: at("2027-02-09", "20:00")) == nil) // 10 sa kala
    let content = try #require(RamadanActivityPlanner.content(schedule: schedule, now: at("2027-02-10", "01:00")))
    #expect(content.phase == .sahur)
    #expect(content.fastDay == 3)
    #expect(content.target == at("2027-02-10", "06:10"))
}

@Test func noCountdownOutsideRamadan() {
    let days = [DayTimes(date: "2027-04-01", imsak: "05:10", gunes: "06:35", ogle: "13:20", ikindi: "16:50", aksam: "19:40",
                         yatsi: "21:00", hijri: "1448-10-24")]
    let schedule = PrayerSchedule(timetable: DistrictTimetable(
        districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2, source: "test",
        generatedAt: Date(timeIntervalSince1970: 0), days: days
    ))
    #expect(RamadanActivityPlanner.content(schedule: schedule, now: at("2027-04-01", "15:00")) == nil)
}
