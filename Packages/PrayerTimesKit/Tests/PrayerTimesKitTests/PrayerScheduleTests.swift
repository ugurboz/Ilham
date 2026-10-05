import Foundation
import Testing
@testable import PrayerTimesKit

private let sample = DistrictTimetable(
    districtId: 9541,
    districtName: "İstanbul",
    cityName: "İstanbul",
    source: "test",
    generatedAt: Date(timeIntervalSince1970: 0),
    days: [
        DayTimes(date: "2026-10-05", imsak: "05:40", gunes: "07:03", ogle: "12:58", ikindi: "16:06", aksam: "18:42", yatsi: "20:00"),
        DayTimes(date: "2026-10-06", imsak: "05:41", gunes: "07:04", ogle: "12:58", ikindi: "16:05", aksam: "18:40", yatsi: "19:58")
    ]
)

private func istanbul(_ string: String) -> Date {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = PrayerSchedule.turkeyTimeZone
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.date(from: string) ?? .distantPast
}

@Test func buildsAllMomentsInOrder() {
    let schedule = PrayerSchedule(timetable: sample)
    #expect(schedule.moments.count == 12)
    #expect(schedule.moments.first?.prayer == .imsak)
    #expect(schedule.moments.last?.prayer == .yatsi)
}

@Test func nextAndCurrentAtNoon() {
    let schedule = PrayerSchedule(timetable: sample)
    let now = istanbul("2026-10-05 13:30")
    #expect(schedule.current(at: now)?.prayer == .ogle)
    #expect(schedule.next(after: now)?.prayer == .ikindi)
    #expect(schedule.next(after: now)?.date == istanbul("2026-10-05 16:06"))
}

@Test func nextAfterYatsiIsTomorrowImsak() {
    let schedule = PrayerSchedule(timetable: sample)
    let next = schedule.next(after: istanbul("2026-10-05 22:00"))
    #expect(next?.prayer == .imsak)
    #expect(next?.date == istanbul("2026-10-06 05:41"))
}

@Test func exactMomentCountsAsCurrent() {
    let schedule = PrayerSchedule(timetable: sample)
    let now = istanbul("2026-10-05 18:42")
    #expect(schedule.current(at: now)?.prayer == .aksam)
    #expect(schedule.next(after: now)?.prayer == .yatsi)
}

@Test func upcomingRespectsLimit() {
    let schedule = PrayerSchedule(timetable: sample)
    #expect(schedule.upcoming(after: istanbul("2026-10-05 00:00"), limit: 5).count == 5)
}

@Test func invalidTimeIsSkipped() {
    #expect(PrayerSchedule.makeDate(day: "2026-10-05", time: "25:00", calendar: .current) == nil)
}
