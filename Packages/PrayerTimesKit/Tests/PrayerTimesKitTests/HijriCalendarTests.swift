import Foundation
@testable import PrayerTimesKit
import Testing

/// Diyanet 2027 hicri takvimi (Ocak–Mart); vakitler yer tutucu.
private func schedule(from start: String = "2027-01-10", through end: String = "2027-03-20") -> PrayerSchedule {
    let days = diyanetHijri2027.filter { $0.0 >= start && $0.0 <= end }.map {
        DayTimes(date: $0.0, imsak: "05:00", gunes: "06:30", ogle: "12:30", ikindi: "15:30", aksam: "18:00", yatsi: "19:30",
                 hijri: $0.1)
    }
    return PrayerSchedule(timetable: DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539,
                                                      cityName: "İSTANBUL", countryId: 2, source: "test",
                                                      generatedAt: Date(timeIntervalSince1970: 0), days: days))
}

@Test func monthsCoverTheTableOnly() {
    let months = HijriCalendar.months(in: schedule().days)
    #expect(months.map(\.id) == ["2027-01", "2027-02", "2027-03"])
    #expect(HijriCalendar.months(in: []).isEmpty)
}

@Test func gridStartsOnMondayAndHasEveryGregorianDay() throws {
    let february = try #require(HijriCalendar.months(in: schedule().days).first { $0.id == "2027-02" })
    #expect(february.days.count == 28)
    #expect(february.leadingBlanks == 0) // 1 Şubat 2027 Pazartesi
    let january = try #require(HijriCalendar.months(in: schedule().days).first { $0.id == "2027-01" })
    #expect(january.leadingBlanks == 4) // 1 Ocak 2027 Cuma
    #expect(january.days.count == 31)
    #expect(january.days[0].hijri == nil) // tablo 10 Ocak'ta başlıyor
    #expect(january.days[9].hijri != nil)
}

@Test func ramadanStartIsMarkedWithDiyanetsDate() throws {
    let february = try #require(HijriCalendar.months(in: schedule().days).first { $0.id == "2027-02" })
    let first = try #require(february.days.first { $0.date == "2027-02-08" })
    #expect(first.hijri?.month == 9 && first.hijri?.day == 1)
    #expect(first.religiousDays.contains(.ramazanBaslangici))
    #expect(february.hijriTitle == "Şâban – Ramazan 1448")
}

@Test func publishedReligiousDaysWin() throws {
    let published = [ReligiousDayOccurrence(date: "2027-02-09", day: .ramazanBaslangici)]
    let february = try #require(HijriCalendar.months(in: schedule().days, occurrences: published).first { $0.id == "2027-02" })
    #expect(february.days.first { $0.date == "2027-02-09" }?.religiousDays == [.ramazanBaslangici])
    #expect(february.days.first { $0.date == "2027-02-08" }?.religiousDays.isEmpty == true)
}

@Test func monthTitleIsTurkish() throws {
    let march = try #require(HijriCalendar.months(in: schedule().days).first { $0.id == "2027-03" })
    #expect(march.title == "Mart 2027")
}
