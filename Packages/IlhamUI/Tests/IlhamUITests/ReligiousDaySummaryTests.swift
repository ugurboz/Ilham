import ContentKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

private func schedule(_ rows: [(String, String)]) -> PrayerSchedule {
    let days = rows.map {
        DayTimes(date: $0.0, imsak: "05:40", gunes: "07:03", ogle: "12:58", ikindi: "16:06", aksam: "18:42", yatsi: "20:00",
                 hijri: $0.1)
    }
    return PrayerSchedule(timetable: DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539,
                                                       cityName: "İSTANBUL", countryId: 2, source: "test",
                                                       generatedAt: Date(timeIntervalSince1970: 0), days: days))
}

private func noon(_ iso: String) -> Date {
    PrayerSchedule.makeDate(day: iso, time: "12:00", timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
}

@Test func summaryFindsTodayTomorrowAndUpcoming() {
    let rows = [("2027-03-04", "1448-09-25"), ("2027-03-05", "1448-09-26"), ("2027-03-06", "1448-09-27"),
                ("2027-03-07", "1448-09-28"), ("2027-03-08", "1448-09-29"), ("2027-03-09", "1448-10-01")]
    let onEve = ReligiousDaySummary(schedule: schedule(rows), now: noon("2027-03-04"))
    #expect(onEve.today.isEmpty)
    #expect(onEve.tomorrow == [.kadirGecesi])
    #expect(onEve.upcoming == ReligiousDayOccurrence(date: "2027-03-08", day: .ramazanBayramiArefe))

    let onDay = ReligiousDaySummary(schedule: schedule(rows), now: noon("2027-03-05"))
    #expect(onDay.today == [.kadirGecesi])
}

@Test func mappedReligiousContentExistsInBundledLibrary() throws {
    let items = try ContentLibrary.bundled().items
    for (day, id) in ReligiousDayContent.contentIDs {
        #expect(items.contains { $0.id == id }, "\(day): \(id) veri setinde yok")
    }
}

@Test func publishedListTakesPrecedenceOverTableCalculation() {
    let rows = [("2027-03-04", "1448-09-25"), ("2027-03-05", "1448-09-26"), ("2027-03-06", "1448-09-27")]
    // Veri hattı (ör. elle düzeltme sonrası) Kadir Gecesi'ni 6 Mart olarak yayınladıysa o geçerlidir.
    let published = [ReligiousDayOccurrence(date: "2027-03-06", day: .kadirGecesi)]
    let summary = ReligiousDaySummary(schedule: schedule(rows), now: noon("2027-03-05"), occurrences: published)
    #expect(summary.today.isEmpty)
    #expect(summary.tomorrow == [.kadirGecesi])
}
