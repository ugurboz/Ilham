import Foundation
@testable import PrayerTimesKit
import Testing

private let sample = DistrictTimetable(
    districtId: 9541,
    districtName: "İstanbul",
    cityId: 539,
    cityName: "İstanbul",
    countryId: 2,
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
    #expect(PrayerSchedule.makeDate(day: "2026-10-05", time: "25:00", timeZone: .current) == nil)
}

@Test func usesEachDaysOwnUtcOffset() {
    // Berlin, yaz saatinden çıkış: 25 Ekim +120, 26 Ekim +60. Cihazın saat diliminden bağımsız olmalı.
    let berlin = DistrictTimetable(
        districtId: 11002, districtName: "BERLIN", cityId: 852, cityName: "BERLIN", countryId: 13,
        source: "test", generatedAt: Date(timeIntervalSince1970: 0),
        days: [
            DayTimes(date: "2026-10-25", utcOffsetMinutes: 120, imsak: "05:40", gunes: "07:30", ogle: "12:50",
                     ikindi: "15:30", aksam: "18:00", yatsi: "19:40"),
            DayTimes(date: "2026-10-26", utcOffsetMinutes: 60, imsak: "04:42", gunes: "06:32", ogle: "11:50",
                     ikindi: "14:29", aksam: "16:58", yatsi: "18:38")
        ]
    )
    let schedule = PrayerSchedule(timetable: berlin)
    let utc = schedule.moments.filter { $0.prayer == .imsak }.map { Int($0.date.timeIntervalSince1970) % 86_400 / 60 }
    #expect(utc == [3 * 60 + 40, 3 * 60 + 42]) // 05:40 CEST = 03:40Z, 04:42 CET = 03:42Z
}

@Test func yatsiAfterMidnightBelongsToNextDay() {
    let north = DistrictTimetable(
        districtId: 1, districtName: "X", cityId: 1, cityName: "X", countryId: 1, source: "test",
        generatedAt: Date(timeIntervalSince1970: 0),
        days: [DayTimes(date: "2026-06-20", utcOffsetMinutes: 120, imsak: "02:10", gunes: "04:00", ogle: "13:20",
                        ikindi: "17:50", aksam: "22:45", yatsi: "00:35")]
    )
    let schedule = PrayerSchedule(timetable: north)
    #expect(schedule.moments.last?.prayer == .yatsi)
    let aksam = schedule.moments.first { $0.prayer == .aksam }?.date ?? .distantFuture
    let yatsi = schedule.moments.first { $0.prayer == .yatsi }?.date ?? .distantPast
    #expect(yatsi.timeIntervalSince(aksam) == 110 * 60)
}

@Test func todaysRowFollowsDistrictCalendar() {
    let schedule = PrayerSchedule(timetable: sample)
    #expect(schedule.dayTimes(at: istanbul("2026-10-06 00:30"))?.date == "2026-10-06")
    #expect(schedule.dayTimes(at: istanbul("2026-10-05 23:59"))?.date == "2026-10-05")
}

@Test func ezanCaptionUsesDistrictLocalTime() {
    let schedule = PrayerSchedule(timetable: sample)
    let captions = schedule.moments.prefix(6).map(\.ezanCaption)
    #expect(captions == ["İmsak 05:40", "Güneş doğuşu 07:03", "Öğle ezanı 12:58", "İkindi ezanı 16:06",
                         "Akşam ezanı 18:42", "Yatsı ezanı 20:00"])
}

@Test func currentStartIsEstimatedBeforeImsakWhenYesterdayIsMissing() throws {
    let day = DayTimes(date: "2026-10-09", imsak: "05:37", gunes: "07:02", ogle: "12:57", ikindi: "16:07", aksam: "18:41", yatsi: "20:00")
    let schedule = PrayerSchedule(timetable: DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539,
        cityName: "İSTANBUL", countryId: 2, source: "test", generatedAt: Date(timeIntervalSince1970: 0), days: [day]))
    let night = try #require(PrayerSchedule.makeDate(day: "2026-10-09", time: "02:44", timeZone: PrayerSchedule.turkeyTimeZone))
    let start = try #require(schedule.currentStart(at: night))
    #expect(start.isEstimated)
    #expect(start.date == PrayerSchedule.makeDate(day: "2026-10-08", time: "20:00", timeZone: PrayerSchedule.turkeyTimeZone))
    let noon = try #require(PrayerSchedule.makeDate(day: "2026-10-09", time: "13:00", timeZone: PrayerSchedule.turkeyTimeZone))
    #expect(schedule.currentStart(at: noon)?.isEstimated == false)
}

@Test func downloadedTableKeepsYesterdayFromCache() {
    func table(_ dates: [String]) -> DistrictTimetable {
        DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2,
                          source: "test", generatedAt: Date(timeIntervalSince1970: 0), days: dates.map {
            DayTimes(date: $0, imsak: "05:37", gunes: "07:02", ogle: "12:57", ikindi: "16:07", aksam: "18:41", yatsi: "20:00")
        })
    }
    let merged = PrayerDataRepository.keepingYesterday(table(["2026-10-09", "2026-10-10"]),
                                                       from: table(["2026-10-07", "2026-10-08", "2026-10-09"]))
    #expect(merged.days.map(\.date) == ["2026-10-08", "2026-10-09", "2026-10-10"])
    let noCache = PrayerDataRepository.keepingYesterday(table(["2026-10-09"]), from: nil)
    #expect(noCache.days.map(\.date) == ["2026-10-09"])
}
