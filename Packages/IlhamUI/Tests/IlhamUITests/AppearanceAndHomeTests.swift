import CoreKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct AppearanceAndHomeTests {
    @Test func oldAppearanceFileDefaultsToNavy() throws {
        let data = Data(#"{"schemaVersion":1,"savedAt":"2026-10-07T00:00:00Z","value":{"theme":"dark"}}"#.utf8)
        let store = makeStore()
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        try data.write(to: store.url(for: AppearanceState.fileName))
        let model = makeModel(store: store)
        #expect(model.theme == .dark)
        #expect(model.darkPalette == .navy)
    }

    @Test func darkPaletteIsPersisted() {
        let store = makeStore()
        let model = makeModel(store: store)
        model.setDarkPalette(.charcoal)
        #expect(DarkPalette.current == .charcoal)
        #expect(makeModel(store: store).darkPalette == .charcoal)
        model.setDarkPalette(.navy) // paylaşılan tercih testten sonra varsayılana dönsün
    }

    @Test func nextTodayIsNilAfterYatsi() throws {
        let days = ["2026-10-09", "2026-10-10"].map {
            DayTimes(date: $0, imsak: "05:37", gunes: "07:02", ogle: "12:57", ikindi: "16:07", aksam: "18:41", yatsi: "20:00")
        }
        let schedule = PrayerSchedule(timetable: DistrictTimetable(
            districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2, source: "test",
            generatedAt: Date(timeIntervalSince1970: 0), days: days))
        let afternoon = try #require(PrayerSchedule.makeDate(day: "2026-10-09", time: "14:44", timeZone: PrayerSchedule.turkeyTimeZone))
        let night = try #require(PrayerSchedule.makeDate(day: "2026-10-09", time: "22:00", timeZone: PrayerSchedule.turkeyTimeZone))
        #expect(TimesSnapshot(schedule: schedule, now: afternoon).nextToday == .ikindi)
        #expect(TimesSnapshot(schedule: schedule, now: night).nextToday == nil)
    }
}
