import Foundation
@testable import PrayerTimesKit
import Testing

private func table(days count: Int, startingAt start: (Int, Int, Int) = (2026, 12, 20), name: String = "İSTANBUL") -> DistrictTimetable {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    let first = calendar.date(from: DateComponents(year: start.0, month: start.1, day: start.2)) ?? .distantPast
    let days = (0..<count).map { offset -> DayTimes in
        let date = calendar.date(byAdding: .day, value: offset, to: first) ?? first
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return DayTimes(date: String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0),
                        imsak: "06:40", gunes: "08:10", ogle: "13:10", ikindi: "15:30", aksam: "17:40", yatsi: "19:05")
    }
    return DistrictTimetable(districtId: 9541, districtName: name, cityId: 539, cityName: "İSTANBUL", countryId: 2,
                             source: "test", generatedAt: Date(timeIntervalSince1970: 0), days: days)
}

private func at(_ day: String, _ time: String) -> Date {
    PrayerSchedule.makeDate(day: day, time: time, timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
}

private func ready(_ timetable: DistrictTimetable, now: Date) -> PrayerDisplayState {
    let schedule = PrayerSchedule(timetable: timetable)
    return .ready(timetable, schedule, daysLeft: schedule.remainingDays(after: now))
}

@Test func keepsYesterdayAndThirtyDaysAcrossYearEnd() throws {
    let source = table(days: 60) // 20 Ara 2026 → 17 Şub 2027
    let now = at("2026-12-28", "10:00")
    let payload = WatchPayload.make(from: ready(source, now: now), now: now)
    let days = try #require(payload.timetable?.days)
    #expect(days.first?.date == "2026-12-27")
    #expect(days.last?.date == "2027-01-27")
    #expect(days.count == 32)
}

@Test func shortTableIsSentWhole() throws {
    let source = table(days: 5)
    let now = at("2026-12-20", "03:00")
    let days = try #require(WatchPayload.make(from: ready(source, now: now), now: now).timetable?.days)
    #expect(days.count == 5) // dün yok, tablo bugünden başlıyor
}

@Test func roundTripRebuildsTheSameDisplayState() throws {
    let source = table(days: 40)
    let now = at("2026-12-25", "12:00")
    let payload = WatchPayload.make(from: ready(source, now: now), now: now)
    let decoded = try WatchPayload.decode(payload.encoded())
    #expect(decoded == payload)
    guard case let .ready(_, schedule, daysLeft) = decoded.displayState(at: now) else {
        Issue.record("hazır olmalı"); return
    }
    #expect(schedule.next(after: now)?.prayer == .ogle)
    #expect(daysLeft == 30)
}

@Test func maintenanceAndNoDataTravel() throws {
    let now = at("2026-12-25", "12:00")
    let maintenance = try WatchPayload.decode(WatchPayload.make(from: .maintenance(message: "Bakım"), now: now).encoded())
    guard case .maintenance("Bakım") = maintenance.displayState(at: now) else { Issue.record("bakım"); return }
    let empty = try WatchPayload.decode(WatchPayload.make(from: .noData, now: now).encoded())
    guard case .noData = empty.displayState(at: now) else { Issue.record("veri yok"); return }
}

@Test func expiredTableOnWatchBecomesNoData() {
    let source = table(days: 3)
    let now = at("2026-12-20", "12:00")
    let payload = WatchPayload.make(from: ready(source, now: now), now: now)
    guard case .noData = payload.displayState(at: at("2027-01-05", "12:00")) else { Issue.record("süre doldu"); return }
}

@Test func encodedStaysUnderContextLimitAndIsStable() throws {
    let longName = String(repeating: "Uzun İlçe Adı ", count: 400)
    let now = at("2026-12-25", "12:00")
    let payload = WatchPayload.make(from: ready(table(days: 60, name: longName), now: now), now: now)
    let data = try payload.encoded()
    #expect(data.count <= WatchPayload.maxEncodedBytes)
    #expect(try payload.encoded() == data) // sıralı anahtarlar: aynı içerik aynı bayt
}

@Test func sameContentIgnoresGenerationTime() {
    let source = table(days: 40)
    let now = at("2026-12-25", "12:00")
    let first = WatchPayload.make(from: ready(source, now: now), now: now)
    let later = WatchPayload.make(from: ready(source, now: now), now: now.addingTimeInterval(60))
    #expect(first.hasSameContent(as: later))
    #expect(first != later)
}

@Test func rejectsFutureSchema() throws {
    let data = Data(#"{"schemaVersion":2,"generatedAt":"2026-12-25T09:00:00Z","status":"noData"}"#.utf8)
    #expect(throws: WatchPayloadError.unsupportedSchema(2)) { try WatchPayload.decode(data) }
}
