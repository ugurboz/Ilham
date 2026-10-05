import SwiftUI
import WidgetKit

/// Geçici yer tutucu widget. Faz 2'de App Group'taki vakit tablosunu okuyan gerçek sürümle değiştirilecek.
struct NextPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextPrayerWidget", provider: NextPrayerProvider()) { entry in
            NextPrayerWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Sonraki Vakit")
        .description("Bir sonraki ezan vaktine kalan süre.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline])
    }
}

struct NextPrayerEntry: TimelineEntry {
    let date: Date
}

struct NextPrayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextPrayerEntry {
        NextPrayerEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextPrayerEntry) -> Void) {
        completion(NextPrayerEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextPrayerEntry>) -> Void) {
        completion(Timeline(entries: [NextPrayerEntry(date: .now)], policy: .never))
    }
}

struct NextPrayerWidgetView: View {
    let entry: NextPrayerEntry

    var body: some View {
        Text("İlham")
            .font(.headline)
    }
}
