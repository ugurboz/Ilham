import Foundation
@testable import PrayerTimesKit
import Testing

private let now = Date(timeIntervalSince1970: 2_000_000_000)

private func readyState(daysLeft: Int) throws -> PrayerDisplayState {
    let timetable = DistrictTimetable(
        districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2, source: "test",
        generatedAt: now, days: []
    )
    return .ready(timetable, PrayerSchedule(timetable: timetable), daysLeft: daysLeft)
}

@Test func neverCheckedAlwaysRefreshes() throws {
    #expect(WidgetRefreshPolicy.needsRefresh(state: try readyState(daysLeft: 20), manifestCheckedAt: nil, now: now))
    #expect(WidgetRefreshPolicy.needsRefresh(state: .noData, manifestCheckedAt: nil, now: now))
}

@Test func healthyDataChecksEveryThreeHours() throws {
    let state = try readyState(daysLeft: 20)
    #expect(!WidgetRefreshPolicy.needsRefresh(state: state, manifestCheckedAt: now.addingTimeInterval(-2 * 3600), now: now))
    #expect(WidgetRefreshPolicy.needsRefresh(state: state, manifestCheckedAt: now.addingTimeInterval(-4 * 3600), now: now))
}

@Test func maintenanceWithFreshCheckDoesNotRefresh() {
    // Eski kural bakım modunda her zaman true dönüyordu: yenileme fırtınasının yarısı.
    let state = PrayerDisplayState.maintenance(message: "Bakımdayız")
    #expect(!WidgetRefreshPolicy.needsRefresh(state: state, manifestCheckedAt: now.addingTimeInterval(-60), now: now))
    #expect(WidgetRefreshPolicy.needsRefresh(state: state, manifestCheckedAt: now.addingTimeInterval(-4 * 3600), now: now))
}

@Test func lowOrNoDataRetriesEveryThirtyMinutes() throws {
    for state in [try readyState(daysLeft: 1), PrayerDisplayState.noData] {
        #expect(!WidgetRefreshPolicy.needsRefresh(state: state, manifestCheckedAt: now.addingTimeInterval(-10 * 60), now: now))
        #expect(WidgetRefreshPolicy.needsRefresh(state: state, manifestCheckedAt: now.addingTimeInterval(-31 * 60), now: now))
    }
}

@Test func checkTimeInTheFutureRefreshes() throws {
    #expect(WidgetRefreshPolicy.needsRefresh(
        state: try readyState(daysLeft: 20), manifestCheckedAt: now.addingTimeInterval(3600), now: now
    ))
}
