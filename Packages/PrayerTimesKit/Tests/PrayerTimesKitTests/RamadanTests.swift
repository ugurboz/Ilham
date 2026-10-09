import Foundation
@testable import PrayerTimesKit
import Testing

/// Diyanet 2027 hicri takvimi; vakitler yer tutucu (imsak 05:00, akşam 18:00, Türkiye saati).
private func schedule(from start: String = "2027-01-01", through end: String = "2027-12-31") -> PrayerSchedule {
    let days = diyanetHijri2027.filter { $0.0 >= start && $0.0 <= end }.map {
        DayTimes(date: $0.0, imsak: "05:00", gunes: "06:30", ogle: "12:30", ikindi: "15:30", aksam: "18:00", yatsi: "19:30",
                 hijri: $0.1)
    }
    return PrayerSchedule(timetable: DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539,
                                                      cityName: "İSTANBUL", countryId: 2, source: "test",
                                                      generatedAt: Date(timeIntervalSince1970: 0), days: days))
}

private func at(_ day: String, _ time: String) throws -> Date {
    try #require(PrayerSchedule.makeDate(day: day, time: time, timeZone: PrayerSchedule.turkeyTimeZone))
}

@Test func noStatusOutsideRamadan() throws {
    #expect(Ramadan.status(in: schedule(), at: try at("2027-01-15", "12:00")) == nil)
    // Bayram günü (1 Şevval) oruç yok; arefe iftarından sonra sahur da yok.
    #expect(Ramadan.status(in: schedule(), at: try at("2027-03-09", "12:00")) == nil)
    #expect(Ramadan.status(in: schedule(), at: try at("2027-03-08", "20:00")) == nil)
}

@Test func firstSahurStartsOnTheEveOfRamadan() throws {
    // 1 Ramazan 1448 = 8 Şubat 2027; ilk sahur 7 Şubat akşamından sonra.
    let status = try #require(Ramadan.status(in: schedule(), at: try at("2027-02-07", "21:00")))
    #expect(status.phase == .sahur)
    #expect(status.fastDay == 1)
    #expect(status.date == "2027-02-08")
    #expect(status.target == (try at("2027-02-08", "05:00")))
    #expect(status.start == (try at("2027-02-07", "18:00")))
    #expect(Ramadan.status(in: schedule(), at: try at("2027-02-07", "17:00")) == nil)
}

@Test func fastingCountsDownToIftar() throws {
    let status = try #require(Ramadan.status(in: schedule(), at: try at("2027-02-20", "13:00")))
    #expect(status.phase == .fasting)
    #expect(status.fastDay == 13)
    #expect(status.target == (try at("2027-02-20", "18:00")))
    #expect(status.start == (try at("2027-02-20", "05:00")))
    #expect(status.iftarTime == "18:00")
}

@Test func afterMidnightBeforeImsakIsSahurOfSameDay() throws {
    let status = try #require(Ramadan.status(in: schedule(), at: try at("2027-02-20", "03:30")))
    #expect(status.phase == .sahur)
    #expect(status.fastDay == 13)
    #expect(status.target == (try at("2027-02-20", "05:00")))
}

@Test func imsakiyeCoversWholeMonthWhenDataAllows() throws {
    let days = schedule().days
    let list = Ramadan.imsakiye(in: days, from: "2027-01-10")
    #expect(list.first?.date == "2027-02-08")
    #expect(list.last?.date == "2027-03-08")
    #expect(list.count == 29)
    #expect(Ramadan.isComplete(list, in: days))
}

@Test func imsakiyeIsPartialWhenTableEndsMidMonth() throws {
    let days = schedule(through: "2027-02-20").days
    let list = Ramadan.imsakiye(in: days, from: "2027-01-25")
    #expect(list.count == 13)
    #expect(!Ramadan.isComplete(list, in: days))
}

@Test func imsakiyeSkipsRamadanThatAlreadyEnded() throws {
    let days = schedule(from: "2027-03-01", through: "2027-03-31").days
    #expect(Ramadan.imsakiye(in: days, from: "2027-03-15").isEmpty)
    #expect(Ramadan.imsakiye(in: days, from: "2027-03-05").count == 8)
}
