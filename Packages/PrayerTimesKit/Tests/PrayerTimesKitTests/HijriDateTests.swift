import Foundation
@testable import PrayerTimesKit
import Testing

@Test func hijriIsDecodedWhenPresentAndOptionalOtherwise() throws {
    let withHijri = #"{"date":"2026-10-09","utcOffsetMinutes":180,"imsak":"05:37","gunes":"07:02","ogle":"12:57","#
        + #""ikindi":"16:07","aksam":"18:41","yatsi":"20:00","hijri":"1448-04-28"}"#
    let day = try JSONDecoder().decode(DayTimes.self, from: Data(withHijri.utf8))
    #expect(day.hijriDate?.formatted == "28 Rebîülâhir 1448")

    let legacy = withHijri.replacingOccurrences(of: #","hijri":"1448-04-28""#, with: "")
    #expect(try JSONDecoder().decode(DayTimes.self, from: Data(legacy.utf8)).hijriDate == nil)
}

@Test func hijriRejectsInvalidValues() {
    #expect(HijriDate(iso: "1448-13-01") == nil)
    #expect(HijriDate(iso: "1448-09-31") == nil)
    #expect(HijriDate(iso: "bozuk") == nil)
    #expect(HijriDate(iso: "1448-09-01")?.monthName == "Ramazan")
}
