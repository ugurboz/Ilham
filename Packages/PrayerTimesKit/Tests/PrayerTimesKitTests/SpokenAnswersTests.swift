import Foundation
@testable import PrayerTimesKit
import Testing

private func state(hijri: String? = nil) -> PrayerDisplayState {
    let days = ["2027-02-09", "2027-02-10"].map {
        DayTimes(date: $0, imsak: "06:10", gunes: "07:35", ogle: "13:20", ikindi: "16:10", aksam: "18:30", yatsi: "19:50",
                 hijri: hijri)
    }
    let timetable = DistrictTimetable(districtId: 9551, districtName: "KADIKÖY", cityId: 539, cityName: "İSTANBUL",
                                      countryId: 2, source: "test", generatedAt: Date(timeIntervalSince1970: 0), days: days)
    let schedule = PrayerSchedule(timetable: timetable)
    return .ready(timetable, schedule, daysLeft: 2)
}

private func at(_ time: String) -> Date {
    PrayerSchedule.makeDate(day: "2027-02-09", time: time, timeZone: PrayerSchedule.turkeyTimeZone) ?? .distantPast
}

@Test func nextPrayerSentence() {
    #expect(SpokenAnswers.nextPrayer(state(), now: at("12:00"))
            == "Kadıköy için Öğle ezanı 13:20'de, 1 saat 20 dakika sonra.")
    #expect(SpokenAnswers.nextPrayer(state(), now: at("18:00")) == "Kadıköy için Akşam ezanı 18:30'da, 30 dakika sonra.")
    #expect(SpokenAnswers.nextPrayer(state(), now: at("07:00")).hasPrefix("Kadıköy için Güneş doğuşu 07:35'te"))
}

@Test func iftarSentenceInRamadan() {
    let ramadan = state(hijri: "1448-09-02")
    #expect(SpokenAnswers.iftar(ramadan, now: at("16:00")) == "İftar 18:30'da, 2 saat 30 dakika sonra. Ramazan'ın 2. günü.")
    #expect(SpokenAnswers.iftar(ramadan, now: at("04:10")) == "Sahur imsakla, 06:10'da bitiyor; 2 saat var.")
}

@Test func iftarOutsideRamadanFallsBackToNextPrayer() {
    #expect(SpokenAnswers.iftar(state(), now: at("12:00")).hasPrefix("Şu an Ramazan değil. Kadıköy için Öğle"))
}

@Test func unavailableStates() {
    #expect(SpokenAnswers.nextPrayer(.maintenance(message: nil), now: at("12:00")) == "Vakitler şu an gösterilemiyor.")
    #expect(SpokenAnswers.nextPrayer(.noData, now: at("12:00")).contains("İlham'ı internete bağlıyken açın"))
}

@Test func durations() {
    #expect(SpokenAnswers.duration(from: at("12:00"), to: at("12:00").addingTimeInterval(30)) == "1 dakikadan az")
    #expect(SpokenAnswers.duration(from: at("12:00"), to: at("14:00")) == "2 saat")
}
