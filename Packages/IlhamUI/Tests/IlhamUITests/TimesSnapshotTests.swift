import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

private func schedule() throws -> PrayerSchedule {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return PrayerSchedule(timetable: try decoder.decode(DistrictTimetable.self, from: timetable()))
}

/// 2099-10-07 İstanbul saatiyle verilen saat:dakika.
private func istanbul(_ hour: Int, _ minute: Int, day: Int = 7) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    return calendar.date(from: DateComponents(year: 2099, month: 10, day: day, hour: hour, minute: minute)) ?? .distantPast
}

@Test func highlightsCurrentPrayerOfToday() throws {
    let snapshot = TimesSnapshot(schedule: try schedule(), now: istanbul(13, 30))
    #expect(snapshot.rows.count == 6)
    #expect(snapshot.rows.filter(\.isCurrent).map(\.prayer) == [.ogle])
    #expect(snapshot.next?.prayer == .ikindi)
    #expect(snapshot.next.map(snapshot.timeText(for:)) == "16:09")
}

@Test func afterMidnightNothingIsHighlightedUntilImsak() throws {
    let snapshot = TimesSnapshot(schedule: try schedule(), now: istanbul(1, 0, day: 8))
    #expect(snapshot.today?.date == "2099-10-08")
    #expect(snapshot.rows.allSatisfy { !$0.isCurrent })
    #expect(snapshot.current?.prayer == .yatsi)
    #expect(snapshot.next?.prayer == .imsak)
}

@Test func afterYatsiNextIsTomorrowsImsak() throws {
    let snapshot = TimesSnapshot(schedule: try schedule(), now: istanbul(22, 0))
    #expect(snapshot.rows.last?.isCurrent == true)
    #expect(snapshot.next?.prayer == .imsak)
    #expect(snapshot.dateText(for: istanbul(22, 0)).contains("Ekim"))
}
