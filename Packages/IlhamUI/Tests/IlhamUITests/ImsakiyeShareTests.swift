import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct ImsakiyeShareTests {
    /// 8 Şubat 2027'den başlayan 30 günlük Ramazan.
    private static let days: [DayTimes] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PrayerSchedule.turkeyTimeZone
        let start = calendar.date(from: DateComponents(year: 2027, month: 2, day: 8)) ?? .distantPast
        return (0..<30).map { offset in
            let date = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            return DayTimes(date: String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0),
                            imsak: "06:10", gunes: "07:35", ogle: "13:20", ikindi: "16:10", aksam: "18:30", yatsi: "19:50",
                            hijri: String(format: "1448-09-%02d", offset + 1))
        }
    }()

    @Test func rendersFullMonthAsPNG() throws {
        let data = try #require(ImsakiyeShareCardView.pngData(districtName: "Kadıköy", days: Self.days))
        #expect(data.starts(with: [0x89, 0x50, 0x4E, 0x47])) // PNG imzası
        if let path = ProcessInfo.processInfo.environment["ILHAM_IMSAKIYE_PREVIEW"] {
            try data.write(to: URL(fileURLWithPath: path)) // görsel kontrol için isteğe bağlı çıktı
        }
    }
}
