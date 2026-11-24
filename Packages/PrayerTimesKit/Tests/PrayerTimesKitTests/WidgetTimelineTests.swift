import Foundation
@testable import PrayerTimesKit
import Testing

private let table = DistrictTimetable(
    districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2,
    source: "test", generatedAt: Date(timeIntervalSince1970: 0),
    days: [
        DayTimes(date: "2026-10-05", imsak: "05:40", gunes: "07:03", ogle: "12:58", ikindi: "16:06", aksam: "18:42", yatsi: "20:00"),
        DayTimes(date: "2026-10-06", imsak: "05:41", gunes: "07:04", ogle: "12:58", ikindi: "16:05", aksam: "18:40", yatsi: "19:58")
    ]
)

private func istanbul(_ hour: Int, _ minute: Int, day: Int = 5) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    return calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute)) ?? .distantPast
}

@Test func entriesStartNowAndChangeAtEachPrayer() {
    let schedule = PrayerSchedule(timetable: table)
    let (entries, reloadAt) = WidgetTimelinePlanner.entries(for: .ready(table, schedule, daysLeft: 1), now: istanbul(13, 0), horizon: 3)
    #expect(entries.map(\.date) == [istanbul(13, 0), istanbul(16, 6), istanbul(18, 42), istanbul(20, 0)])
    // gece yarısı ufkun dışında (ufuk 20:00'de bitiyor)
    guard case let .ready(current, next, today) = entries[0].status else { Issue.record("hazır olmalı"); return }
    #expect(current?.prayer == .ogle)
    #expect(next.prayer == .ikindi)
    #expect(today?.date == "2026-10-05")
    #expect(entries[0].districtName == "İstanbul")
    #expect(reloadAt == istanbul(19, 0)) // 6 saat sınırı
}

@Test func lastEntryWithoutNextBecomesNoData() {
    let schedule = PrayerSchedule(timetable: table)
    let (entries, _) = WidgetTimelinePlanner.entries(for: .ready(table, schedule, daysLeft: 0), now: istanbul(19, 0, day: 6), horizon: 5)
    #expect(entries.last?.status == .noData)
}

@Test func maintenanceProducesSingleEntry() {
    let (entries, _) = WidgetTimelinePlanner.entries(for: .maintenance(message: "Bakım"), now: istanbul(9, 0))
    #expect(entries.count == 1 && entries[0].status == .maintenance(message: "Bakım"))
}

@Test func midnightEntrySwitchesTodaysRow() {
    let schedule = PrayerSchedule(timetable: table)
    let (entries, _) = WidgetTimelinePlanner.entries(for: .ready(table, schedule, daysLeft: 1), now: istanbul(21, 0), horizon: 2)
    #expect(entries.map(\.date) == [istanbul(21, 0), istanbul(0, 0, day: 6), istanbul(5, 41, day: 6), istanbul(7, 4, day: 6)])
    guard case let .ready(current, next, today) = entries[1].status else { Issue.record("hazır olmalı"); return }
    #expect(today?.date == "2026-10-06")
    #expect(current?.prayer == .yatsi)
    #expect(next.prayer == .imsak)
}

@Test func timedMaintenanceReloadsWhenItEnds() {
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    let soon = now.addingTimeInterval(20 * 60)
    let result = WidgetTimelinePlanner.entries(for: .maintenance(message: nil), now: now, maintenanceUntil: soon)
    #expect(result.reloadAt == soon)
    let far = WidgetTimelinePlanner.entries(for: .maintenance(message: nil), now: now, maintenanceUntil: now.addingTimeInterval(86_400))
    #expect(far.reloadAt == now.addingTimeInterval(3600))
}
