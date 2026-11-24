@testable import CoreKit
import Testing

@Test(arguments: [
    ("19:11", "19:11'den"), ("12:30", "12:30'dan"), ("13:10", "13:10'dan"), ("17:53", "17:53'ten"),
    ("05:40", "05:40'tan"), ("06:06", "06:06'dan"), ("20:09", "20:09'dan"), ("12:58", "12:58'den"),
    ("19:00", "19:00'dan"), ("12:00", "12:00'den"), ("00:00", "00:00'dan"), ("16:04", "16:04'ten"),
    ("18:45", "18:45'ten"), ("07:03", "07:03'ten"), ("13:20", "13:20'den"), ("13:50", "13:50'den"),
])
func ablativeAfterTimes(value: String, expected: String) {
    #expect(TurkishSuffix.attach(.ablative, to: value) == expected)
}

@Test(arguments: [
    ("Mart 2033", "Mart 2033'te"), ("Mart 2030", "Mart 2030'da"), ("Ocak 2027", "Ocak 2027'de"),
    ("Mayıs 2034", "Mayıs 2034'te"), ("Mayıs 2036", "Mayıs 2036'da"), ("Eylül 2029", "Eylül 2029'da"),
    ("Şubat 2040", "Şubat 2040'ta"), ("Nisan 2100", "Nisan 2100'de"), ("Nisan 2000", "Nisan 2000'de"),
    ("18:42", "18:42'de"), ("05:35", "05:35'te"),
])
func locativeAfterDatesAndTimes(value: String, expected: String) {
    #expect(TurkishSuffix.attach(.locative, to: value) == expected)
}

@Test func wordsFollowVowelHarmonyAndHardening() {
    #expect(TurkishSuffix.attach(.locative, to: "İstanbul") == "İstanbul'da")
    #expect(TurkishSuffix.attach(.ablative, to: "Kadıköy") == "Kadıköy'den")
    #expect(TurkishSuffix.attach(.locative, to: "Sinop") == "Sinop'ta")
}
