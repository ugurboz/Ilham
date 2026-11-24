import CoreKit
import Foundation
@testable import PrayerTimesKit
import Testing

private func weekTimetable(days: Int) -> DistrictTimetable {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 5)) ?? .distantPast
    let rows = (0..<days).map { offset -> DayTimes in
        let date = calendar.date(byAdding: .day, value: offset, to: start) ?? start
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return DayTimes(date: day, imsak: "05:40", gunes: "07:03", ogle: "12:58", ikindi: "16:06", aksam: "18:42", yatsi: "20:00")
    }
    return DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL", countryId: 2,
                             source: "test", generatedAt: Date(timeIntervalSince1970: 0), days: rows)
}

private let start: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = PrayerSchedule.turkeyTimeZone
    return calendar.date(from: DateComponents(year: 2026, month: 10, day: 5, hour: 0)) ?? .distantPast
}()

@Test func fillsSystemLimitWithPrayersPlusReminder() throws {
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 30)), districtName: "İstanbul",
                                        preferences: .default, now: start)
    #expect(plan.count == 64) // 63 vakit (12,6 gün) + yenileme hatırlatması; eskiden 35 (7 gün)
    #expect(!plan.contains { $0.title == "Güneş" })
    #expect(Set(plan.map(\.identifier)).count == plan.count)
    let reminder = try #require(plan.last)
    #expect(reminder.identifier == NotificationPlanner.refreshReminderIdentifier)
    #expect(reminder.isTimeSensitive)
    let lastPrayer = try #require(plan.dropLast().last)
    #expect(lastPrayer.fireDate.timeIntervalSince(reminder.fireDate) == NotificationPlanner.refreshReminderLead)
}

@Test func coverageEndsOnPrayerNotOrphanReminder() {
    var preferences = NotificationPreferences.default
    preferences.remindsFriday = false // yalnızca vakit + ön hatırlatma çiftleri sayılsın
    for prayer in Prayer.allCases { preferences.update(prayer) { $0.reminderMinutes = 10 } }
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 30)), districtName: "İstanbul",
                                        preferences: preferences, now: start).dropLast()
    #expect(plan.last?.isTimeSensitive == true) // son giriş bir vakit, ondan önceki onun hatırlatması
    let prayers = plan.filter(\.isTimeSensitive)
    let reminders = plan.filter { !$0.isTimeSensitive }
    #expect(prayers.count == reminders.count) // her hatırlatmanın vakti de kuyrukta
}

@Test func secondaryNotificationsNeverPushPrayersOutBeyondTheirShare() {
    let schedule = PrayerSchedule(timetable: weekTimetable(days: 30))
    let extras = (0..<30).map { day in
        PlannedNotification(identifier: "ilham.hedef.\(day)", fireDate: start.addingTimeInterval(Double(day) * 86_400 + 21 * 3600),
                            title: "Hedef", body: "", sound: .silent)
    }
    let plan = NotificationPlanner.plan(schedule: schedule, districtName: "X", preferences: .default, now: start, extra: extras)
    #expect(plan.count == 64)
    let body = plan.dropLast()
    let lastPrayer = body.filter(\.isTimeSensitive).map(\.fireDate).max() ?? .distantPast
    #expect(body.allSatisfy { $0.fireDate <= lastPrayer }) // kapsam sonrası ikincil bildirim yok
}

@Test func respectsPreferencesAndPastMoments() {
    let now = start.addingTimeInterval(13 * 3600) // 13:00, öğle geçti
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 2)), districtName: "İstanbul",
                                        preferences: NotificationPreferences(enabledPrayers: [.aksam]), now: now)
    #expect(plan.map(\.title) == ["Akşam", "Akşam", "Vakit bildirimleri duraklayacak"])
}

@Test func emptyScheduleProducesNothing() {
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 1)), districtName: "X",
                                        preferences: .default, now: start.addingTimeInterval(3 * 86_400))
    #expect(plan.isEmpty)
}

@Test func addsReminderBeforePrayerAndRespectsSilentSound() {
    let now = start.addingTimeInterval(13 * 3600) // 13:00
    var preferences = NotificationPreferences(enabledPrayers: [.aksam])
    preferences.update(.aksam) {
        $0.reminderMinutes = 15
        $0.sound = .silent
    }
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 1)), districtName: "İstanbul",
                                        preferences: preferences, now: now)
    #expect(plan.map(\.title) == ["Akşam vaktine 15 dakika", "Akşam", "Vakit bildirimleri duraklayacak"])
    #expect(plan[0].body == "İstanbul için akşam vakti 18:42'de giriyor.")
    #expect(plan[1].fireDate.timeIntervalSince(plan[0].fireDate) == 15 * 60)
    #expect(plan[0].sound == .silent && plan[1].sound == .silent)
    #expect(plan[2].sound == .standard)
    #expect(!plan[0].isTimeSensitive && plan[1].isTimeSensitive) // yalnızca vakit bildirimi
}

@Test func soundFilesAndUnknownValues() throws {
    #expect(NotificationSound.standard.fileName == nil && NotificationSound.silent.fileName == nil)
    #expect(NotificationSound.zil.fileName == "ilham-zil.caf")
    #expect(NotificationSound.vibrate.fileName == "ilham-titresim.caf")
    let decoded = try JSONDecoder().decode([NotificationSound].self, from: Data(#"["damla","ezan-yeni"]"#.utf8))
    #expect(decoded == [.damla, .standard])
}

@Test func remindersNeverExceedSystemLimit() {
    var preferences = NotificationPreferences.default
    preferences.remindsFriday = false // yalnızca vakit + ön hatırlatma çiftleri sayılsın
    for prayer in Prayer.allCases { preferences.update(prayer) { $0.reminderMinutes = 10 } }
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 30)), districtName: "İstanbul",
                                        preferences: preferences, now: start)
    #expect(plan.count == 63) // 31 vakit+hatırlatma çifti + yenileme; yarım çift kurulmaz
    #expect(Set(plan.map(\.identifier)).count == plan.count)
    let ordered = plan.dropLast() // yenileme hatırlatması hep sonda ama son vakitten önce çalar
    #expect(zip(ordered, ordered.dropFirst()).allSatisfy { $0.fireDate <= $1.fireDate })
}

@Test func appendsSnippetOnlyWhenEnabledAndStable() {
    let schedule = PrayerSchedule(timetable: weekTimetable(days: 1))
    let snippets = ["“Bir.” (Buhârî, 1)", "“İki.” (Buhârî, 2)", "“Üç.” (Buhârî, 3)"]
    let first = NotificationPlanner.plan(schedule: schedule, districtName: "X", preferences: .default, now: start, snippets: snippets)
    let again = NotificationPlanner.plan(schedule: schedule, districtName: "X", preferences: .default,
                                         now: start.addingTimeInterval(60), snippets: snippets)
    #expect(first[0].body.hasPrefix("X için imsak vakti girdi.\n\n“"))
    #expect(first == again) // bildirim saatine göre seçilir; yeniden kurulumda değişmez
    let off = NotificationPreferences(enabledPrayers: NotificationPreferences.default.enabledPrayers, includesContent: false)
    let plain = NotificationPlanner.plan(schedule: schedule, districtName: "X", preferences: off, now: start, snippets: snippets)
    #expect(plain[0].body == "X için imsak vakti girdi.")
}

@Test func legacyPreferencesKeepEnabledPrayers() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let store = AppGroupStore(directory: directory)
    try store.save(LegacyNotificationPreferencesV1(enabledPrayers: [.gunes, .aksam]), to: NotificationPreferences.fileName)
    let loaded = NotificationPreferences.load(from: store)
    #expect(loaded.enabledPrayers == [.gunes, .aksam])
    #expect(loaded.setting(for: .aksam).reminderMinutes == nil)
    #expect(loaded.includesContent)
    // Eski dosya taşındı, "okunamadı" yedeği alınmadı.
    #expect(!FileManager.default.fileExists(atPath: store.unreadableBackupURL(for: NotificationPreferences.fileName).path))
}

@Test func religiousDayNotificationAtTenWithSnippet() throws {
    // 2027-03-04 26 Ramazan'dan bir gün önce; 2027-03-05 Kadir Gecesi (26 Ramazan).
    let rows = [("2027-03-04", "1448-09-25"), ("2027-03-05", "1448-09-26"), ("2027-03-06", "1448-09-27")]
    let days = rows.map {
        DayTimes(date: $0.0, imsak: "05:40", gunes: "07:03", ogle: "12:58", ikindi: "16:06", aksam: "18:42", yatsi: "20:00",
                 hijri: $0.1)
    }
    let timetable = DistrictTimetable(districtId: 9541, districtName: "İSTANBUL", cityId: 539, cityName: "İSTANBUL",
                                      countryId: 2, source: "test", generatedAt: Date(timeIntervalSince1970: 0), days: days)
    let now = try #require(PrayerSchedule.makeDate(day: "2027-03-04", time: "00:00", timeZone: PrayerSchedule.turkeyTimeZone))
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: timetable), districtName: "İstanbul",
                                        preferences: .default, now: now, religiousSnippets: [.kadirGecesi: "“Metin.” (Buhârî, 1901)"])
    let kadir = try #require(plan.first { $0.title == "Kadir Gecesi" })
    #expect(kadir.fireDate == PrayerSchedule.makeDate(day: "2027-03-05", time: "10:00", timeZone: PrayerSchedule.turkeyTimeZone))
    #expect(kadir.body == "Bu gece Kadir Gecesi. Hayırlı geceler.\n\n“Metin.” (Buhârî, 1901)")

    var off = NotificationPreferences.default
    off.notifiesReligiousDays = false
    let quiet = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: timetable), districtName: "İstanbul",
                                         preferences: off, now: now)
    #expect(!quiet.contains { $0.title == "Kadir Gecesi" })
}

@Test func prayerNotificationsCarryActionsAndDay() {
    var preferences = NotificationPreferences(enabledPrayers: [.yatsi, .gunes])
    preferences.update(.yatsi) { $0.reminderMinutes = 10 }
    let plain = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 1)), districtName: "İstanbul",
                                         preferences: preferences, now: start)
    let yatsi = plain.first { $0.title == "Yatsı" }
    #expect(yatsi?.categoryIdentifier == NotificationPlanner.prayerCategory)
    #expect(yatsi?.userInfo == ["prayer": "yatsi", "day": "2026-10-05"])
    #expect(plain.first { $0.title == "Güneş" }?.categoryIdentifier == nil)
    #expect(plain.first { $0.title.hasPrefix("Yatsı vaktine") }?.categoryIdentifier == nil)

    let withKaza = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 1)), districtName: "İstanbul",
                                            preferences: preferences, now: start, offersKazaAction: true)
    #expect(withKaza.first { $0.title == "Yatsı" }?.categoryIdentifier == NotificationPlanner.prayerWithKazaCategory)
}

@Test func ezanIsDefaultAndRemindersUseShortChime() {
    #expect(NotificationPreferences.default.setting(for: .ogle).sound == .ezan)
    #expect(NotificationPreferences(settings: [:]).setting(for: .aksam).sound == .ezan) // kaydı olmayan vakit
    #expect(NotificationSound.ezan.fileName == "ilham-ezan.caf")
    var preferences = NotificationPreferences(enabledPrayers: [.aksam], sound: .ezan)
    preferences.update(.aksam) { $0.reminderMinutes = 10 }
    let plan = NotificationPlanner.plan(schedule: PrayerSchedule(timetable: weekTimetable(days: 1)), districtName: "İstanbul",
                                        preferences: preferences, now: start)
    #expect(plan.first { $0.title == "Akşam" }?.sound == .ezan)
    #expect(plan.first { $0.title.hasPrefix("Akşam vaktine") }?.sound == .zil)
}

@Test func savedStandardSoundIsKept() throws {
    let saved = NotificationPreferences(enabledPrayers: [.ogle], sound: .standard)
    let data = try JSONEncoder().encode(saved)
    let decoded = try JSONDecoder().decode(NotificationPreferences.self, from: data)
    #expect(decoded.setting(for: .ogle).sound == .standard) // mevcut kullanıcının seçimi değişmez
}
