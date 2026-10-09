import Foundation
@testable import PrayerTimesKit
import Testing

/// Diyanet sayfasından alınmış 2027 miladi/hicri eşleşmesi (vakitler yer tutucu).
private func diyanet2027() throws -> [DayTimes] {
    diyanetHijri2027.map {
        DayTimes(date: $0.0, imsak: "05:00", gunes: "06:30", ogle: "12:30", ikindi: "15:30", aksam: "18:00", yatsi: "19:30",
                 hijri: $0.1)
    }
}

private func dates(_ occurrences: [ReligiousDayOccurrence]) -> [ReligiousDay: String] {
    Dictionary(occurrences.map { ($0.day, $0.date) }, uniquingKeysWith: { first, _ in first })
}

/// Beklenen değerler Diyanet'in ilan ettiği 2027 takvimidir.
@Test func matchesDiyanet2027Calendar() throws {
    let found = dates(ReligiousCalendar.occurrences(in: try diyanet2027()))
    #expect(found[.beratKandili] == "2027-01-22")
    #expect(found[.ramazanBaslangici] == "2027-02-08")
    #expect(found[.kadirGecesi] == "2027-03-05")
    #expect(found[.ramazanBayramiArefe] == "2027-03-08")
    #expect(found[.ramazanBayrami1] == "2027-03-09")
    #expect(found[.ramazanBayrami3] == "2027-03-11")
    #expect(found[.kurbanBayramiArefe] == "2027-05-15")
    #expect(found[.kurbanBayrami1] == "2027-05-16")
    #expect(found[.kurbanBayrami4] == "2027-05-19")
}

@Test func regaibIsThursdayBeforeFirstFridayOfReceb() throws {
    let days = try diyanet2027()
    let regaib = try #require(ReligiousCalendar.occurrences(in: days).first { $0.day == .regaibKandili })
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
    let parts = regaib.date.split(separator: "-").compactMap { Int($0) }
    let date = try #require(calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])))
    #expect(calendar.component(.weekday, from: date) == 5) // perşembe
    let next = try #require(days.first { $0.date > regaib.date })
    #expect(next.hijriDate?.month == 7 && (next.hijriDate?.day ?? 99) <= 7)
}

@Test func daysWithoutHijriProduceNothing() {
    let day = DayTimes(date: "2027-03-09", imsak: "05:00", gunes: "06:30", ogle: "12:30", ikindi: "15:30", aksam: "18:00",
                       yatsi: "19:30")
    #expect(ReligiousCalendar.occurrences(in: [day]).isEmpty)
}
