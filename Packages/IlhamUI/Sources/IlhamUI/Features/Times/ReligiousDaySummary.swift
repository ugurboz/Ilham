import ContentKit
import Foundation
import PrayerTimesKit
import SwiftUI

/// Vakitler ekranındaki "özel gün" kartının saf hesabı: bugün, yarın ve sıradaki dini gün.
struct ReligiousDaySummary: Equatable {
    let today: [ReligiousDay]
    let tomorrow: [ReligiousDay]
    /// Bugün ve yarından sonraki ilk dini gün ve tarihi ("yyyy-MM-dd").
    let upcoming: ReligiousDayOccurrence?

    /// - Parameter occurrences: veri hattının yayınladığı liste; yoksa vakit tablosundaki hicri tarihten hesaplanır.
    init(schedule: PrayerSchedule, now: Date, occurrences published: [ReligiousDayOccurrence]? = nil) {
        let occurrences = published ?? ReligiousCalendar.occurrences(in: schedule.days)
        let todayISO = schedule.dayTimes(at: now)?.date
        let tomorrowISO = todayISO.flatMap { iso in schedule.days.first { $0.date > iso }?.date }
        today = occurrences.filter { $0.date == todayISO }.map(\.day)
        tomorrow = occurrences.filter { $0.date == tomorrowISO }.map(\.day)
        upcoming = occurrences.first { occurrence in
            guard let cutoff = tomorrowISO ?? todayISO else { return true }
            return occurrence.date > cutoff
        }
    }

    var isEmpty: Bool { today.isEmpty && tomorrow.isEmpty && upcoming == nil }
}

/// Dini güne özel içerik. Yalnızca konusu doğrudan o günle ilgili, veri setinde bulunan kayıtlar eşlenir.
enum ReligiousDayContent {
    static let contentIDs: [ReligiousDay: String] = [
        .ramazanBaslangici: "h-bukhari-1899", // Ramazan girince cennet kapıları açılır
        .kadirGecesi: "h-bukhari-1901",       // Kadir Gecesi'ni ihya eden
    ]

    static func item(for day: ReligiousDay, in items: [ContentItem]) -> ContentItem? {
        contentIDs[day].flatMap { id in items.first { $0.id == id } }
    }

    /// Bildirim metni için: "metin" (kaynak).
    static func snippets(from items: [ContentItem]) -> [ReligiousDay: String] {
        var result: [ReligiousDay: String] = [:]
        for day in contentIDs.keys {
            if let item = item(for: day, in: items) {
                result[day] = "\u{201C}\(item.turkish)\u{201D} (\(item.reference))"
            }
        }
        return result
    }
}

/// Bugün/yarın dini gün varsa vurgulu kart, yoksa sıradaki dini günü gösteren sade satır.
struct ReligiousDayCard: View {
    let summary: ReligiousDaySummary
    let contentItems: [ContentItem]

    var body: some View {
        if let headline {
            VStack(alignment: .leading, spacing: 8) {
                Label(headline, systemImage: "moon.stars.fill")
                    .font(IlhamTypography.sectionTitle)
                    .foregroundStyle(IlhamColor.accent)
                if let item = featured {
                    Text("\u{201C}\(item.turkish)\u{201D}")
                        .font(IlhamTypography.body)
                    Text(item.reference)
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
                if let upcomingText {
                    Text(upcomingText)
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(IlhamColor.listRow, in: RoundedRectangle(cornerRadius: 16))
            .accessibilityElement(children: .combine)
        } else if let upcomingText {
            Label(upcomingText, systemImage: "calendar")
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var headline: String? {
        if let night = summary.today.first(where: \.isNight) { return "Bu gece \(night.title)" }
        if !summary.today.isEmpty { return "Bugün " + summary.today.map(\.title).joined(separator: " · ") }
        if !summary.tomorrow.isEmpty {
            let night = summary.tomorrow.first(where: \.isNight)
            return night.map { "Yarın akşam \($0.title)" } ?? "Yarın " + summary.tomorrow.map(\.title).joined(separator: " · ")
        }
        return nil
    }

    private var featured: ContentItem? {
        (summary.today + summary.tomorrow).lazy.compactMap { ReligiousDayContent.item(for: $0, in: contentItems) }.first
    }

    private var upcomingText: String? {
        guard let upcoming = summary.upcoming, let text = Self.dateText(upcoming.date) else { return nil }
        return "Sıradaki: \(upcoming.day.title) · \(text)"
    }

    /// "yyyy-MM-dd" -> "10 Aralık Perşembe"
    static func dateText(_ iso: String) -> String? {
        guard let date = PrayerSchedule.makeDate(day: iso, time: "12:00", timeZone: PrayerSchedule.turkeyTimeZone) else { return nil }
        var style = Date.FormatStyle(locale: TimesSnapshot.locale, timeZone: PrayerSchedule.turkeyTimeZone)
            .day().month(.wide).weekday(.wide)
        style.calendar = Calendar(identifier: .gregorian)
        return date.formatted(style)
    }
}
