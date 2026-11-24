import CoreKit
import PrayerTimesKit
import SwiftUI
import WidgetKit

/// Saat kadranı komplikasyonları: sıradaki vakit ve geri sayım. Veri, saat uygulamasının iPhone'dan aldığı ve
/// App Group'a yazdığı `WatchPayload`'dır; komplikasyon ağa çıkmaz ve kendini yeniletmez.
@main
struct IlhamWatchComplications: WidgetBundle {
    var body: some Widget {
        NextPrayerComplication()
    }
}

struct NextPrayerComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WatchNextPrayer", provider: ComplicationProvider()) { entry in
            ComplicationView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Sonraki Vakit")
        .description("Sıradaki ezan vakti ve kalan süre.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct ComplicationEntry: TimelineEntry {
    let snapshot: PrayerWidgetSnapshot
    var date: Date { snapshot.date }
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        Self.entries(now: .now).entries[0]
    }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(Self.entries(now: .now).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let (entries, reloadAt) = Self.entries(now: .now)
        completion(Timeline(entries: entries, policy: .after(reloadAt)))
    }

    /// En fazla 12 vakit sınırı (WidgetTimelinePlanner varsayılanı): saat bütçesi ve bellek için.
    static func entries(now: Date) -> (entries: [ComplicationEntry], reloadAt: Date) {
        let payload = AppGroupStore().load(WatchPayload.self, from: WatchPayload.fileName)
        let state = payload?.displayState(at: now) ?? .noData
        let result = WidgetTimelinePlanner.entries(for: state, now: now)
        return (result.entries.map(ComplicationEntry.init), result.reloadAt)
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        switch entry.snapshot.status {
        case let .ready(current, next, _):
            ready(current: current, next: next)
        case .maintenance:
            Image(systemName: "wrench.and.screwdriver").widgetAccentable()
        case .noData:
            Image(systemName: "iphone").widgetAccentable()
        }
    }

    @ViewBuilder
    private func ready(current: PrayerMoment?, next: PrayerMoment) -> some View {
        let now = entry.date
        switch family {
        case .accessoryInline:
            Text("\(next.prayer.displayName) \(Text(timerInterval: now...next.date, countsDown: true))")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text(next.prayer.displayName).font(.headline).widgetAccentable()
                Text(timerInterval: now...next.date, countsDown: true).monospacedDigit()
                Text("Ezan \(next.localTime)").font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryCorner:
            Text(next.localTime)
                .monospacedDigit()
                .widgetCurvesContent()
                .widgetLabel {
                    ProgressView(timerInterval: min(current?.date ?? now, now)...next.date, countsDown: true)
                        .tint(.accentColor)
                }
        default:
            ProgressView(timerInterval: min(current?.date ?? now, now)...next.date, countsDown: true) {
                Text(String(next.prayer.displayName.prefix(3)))
            } currentValueLabel: {
                Text(next.localTime).monospacedDigit()
            }
            .progressViewStyle(.circular)
            .widgetAccentable()
        }
    }
}
