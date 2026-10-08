import PrayerTimesKit
import SwiftUI
import WidgetKit

/// Sıradaki vakit ve geri sayım. Veri App Group'taki önbellekten okunur; geri sayımı sistem çizer.
struct NextPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextPrayerWidget", provider: NextPrayerProvider()) { entry in
            NextPrayerWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("Sonraki Vakit")
        .description("Bir sonraki ezan vaktine kalan süre ve günün vakitleri.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

struct NextPrayerEntry: TimelineEntry {
    let snapshot: PrayerWidgetSnapshot
    var date: Date { snapshot.date }
}

struct NextPrayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextPrayerEntry {
        Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0]
    }

    func getSnapshot(in context: Context, completion: @escaping (NextPrayerEntry) -> Void) {
        completion(Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextPrayerEntry>) -> Void) {
        nonisolated(unsafe) let completion = completion
        Task {
            let repository = PrayerDataRepository()
            await repository.installSeedIfNeeded()
            // Uygulama uzun süre açılmasa da kill-switch ve yeni veri birkaç saat içinde widget'a ulaşsın.
            // Manifest küçüktür; tablo yalnızca veri değiştiyse iner.
            if Self.needsRefresh(repository: repository, now: .now) {
                _ = try? await repository.refresh()
            }
            let (entries, reloadAt) = Self.makeEntries(repository: repository, now: .now)
            completion(Timeline(entries: entries, policy: .after(reloadAt)))
        }
    }

    static func needsRefresh(repository: PrayerDataRepository, now: Date) -> Bool {
        guard case let .ready(_, _, daysLeft) = repository.displayState(at: now), daysLeft >= 3,
              let checkedAt = repository.manifestCheckedAt else { return true }
        return now.timeIntervalSince(checkedAt) > 3 * 60 * 60
    }

    static func makeEntries(repository: PrayerDataRepository, now: Date) -> (entries: [NextPrayerEntry], reloadAt: Date) {
        let result = WidgetTimelinePlanner.entries(for: repository.displayState(at: now), now: now)
        return (result.entries.map(NextPrayerEntry.init), result.reloadAt)
    }
}

// MARK: - Görünümler

struct NextPrayerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NextPrayerEntry

    var body: some View {
        switch entry.snapshot.status {
        case let .ready(current, next, today):
            switch family {
            case .accessoryInline:
                Text("\(next.prayer.displayName) \(Text(timerInterval: entry.date...next.date, countsDown: true))")
            case .accessoryCircular:
                CircularView(current: current, next: next, now: entry.date)
            case .accessoryRectangular:
                RectangularView(district: entry.snapshot.districtName, next: next, now: entry.date)
            case .systemMedium:
                MediumView(district: entry.snapshot.districtName, current: current, next: next, today: today, now: entry.date)
            default:
                SmallView(district: entry.snapshot.districtName, next: next, now: entry.date)
            }
        case let .maintenance(message):
            MessageView(symbol: "wrench.and.screwdriver", text: message ?? "Vakitler geçici olarak gösterilemiyor.")
        case .noData:
            MessageView(symbol: "icloud.slash", text: "Vakitleri güncellemek için İlham'ı açın.")
        }
    }
}

private struct SmallView: View {
    let district: String?
    let next: PrayerMoment
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(district ?? "İlham", systemImage: "location.fill")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(next.prayer.displayName)
                .font(.headline)
            Text(timerInterval: now...next.date, countsDown: true)
                .font(.system(.title, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            EzanCaption(moment: next)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct MediumView: View {
    let district: String?
    let current: PrayerMoment?
    let next: PrayerMoment
    let today: DayTimes?
    let now: Date

    var body: some View {
        HStack(spacing: 16) {
            SmallView(district: district, next: next, now: now)
            if let today {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Prayer.allCases, id: \.self) { prayer in
                        HStack {
                            Text(prayer.displayName)
                            Spacer()
                            Text(today.time(for: prayer)).monospacedDigit()
                        }
                        .font(.caption)
                        .fontWeight(prayer == current?.prayer ? .bold : .regular)
                        .foregroundStyle(prayer == current?.prayer ? Color.accentColor : .primary)
                    }
                }
                .frame(maxWidth: 140)
            }
        }
    }
}

private struct RectangularView: View {
    let district: String?
    let next: PrayerMoment
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(next.prayer.displayName)
                .font(.headline)
                .widgetAccentable()
            Text(timerInterval: now...next.date, countsDown: true)
                .monospacedDigit()
            EzanCaption(moment: next, district: district)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CircularView: View {
    let current: PrayerMoment?
    let next: PrayerMoment
    let now: Date

    var body: some View {
        let start = min(current?.date ?? now, now)
        ProgressView(timerInterval: start...next.date, countsDown: true) {
            Text(String(next.prayer.displayName.prefix(3)))
        } currentValueLabel: {
            Text(next.localTime).monospacedDigit()
        }
        .progressViewStyle(.circular)
        .widgetAccentable()
    }
}

/// Alt satır: "Öğle ezanı 12:58" — saat Diyanet tablosundaki yerel saattir.
struct EzanCaption: View {
    let moment: PrayerMoment
    var district: String?

    var body: some View {
        Text(district.map { "\(moment.ezanCaption) · \($0)" } ?? moment.ezanCaption)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

private struct MessageView: View {
    let symbol: String
    let text: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
            Text(text).font(.caption).multilineTextAlignment(.center)
        }
    }
}

private struct WidgetBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Color.accentColor.opacity(0.18), Color.accentColor.opacity(0.04)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
