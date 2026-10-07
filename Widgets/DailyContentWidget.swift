import ContentKit
import SwiftUI
import WidgetKit

/// Günün ayeti. Veri pakete gömülüdür; ağ gerekmez, gece yarısı değişir.
struct DailyContentWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyContentWidget", provider: DailyContentProvider()) { entry in
            DailyContentWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(
                        colors: [Color.accentColor.opacity(0.14), Color.accentColor.opacity(0.03)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
        }
        .configurationDisplayName("Günün Ayeti")
        .description("Her gün yeni bir ayet ve meali.")
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct DailyContentEntry: TimelineEntry {
    let date: Date
    let item: ContentItem?
}

struct DailyContentProvider: TimelineProvider {
    private static let picker = DailyContentPicker()
    private static let items: [ContentItem] = (try? ContentLibrary.bundled().items) ?? []

    func placeholder(in context: Context) -> DailyContentEntry {
        DailyContentEntry(date: .now, item: Self.items.first)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyContentEntry) -> Void) {
        completion(entry(for: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyContentEntry>) -> Void) {
        // Bugün + önümüzdeki 2 gün; her biri İstanbul gece yarısında başlar (picker de bu saat dilimini kullanır).
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current
        let today = calendar.startOfDay(for: .now)
        let midnights = (1...2).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = [entry(for: .now)] + midnights.map(entry(for:))
        completion(Timeline(entries: entries, policy: .after(midnights.last ?? .now.addingTimeInterval(86_400))))
    }

    private func entry(for date: Date) -> DailyContentEntry {
        DailyContentEntry(date: date, item: Self.picker.pick(from: Self.items, on: date))
    }
}

struct DailyContentWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyContentEntry

    var body: some View {
        if let item = entry.item {
            VStack(alignment: .leading, spacing: 6) {
                if family != .accessoryRectangular {
                    Label("Günün Ayeti", systemImage: "book.closed")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                if family == .systemLarge, let arabic = item.arabic {
                    Text(arabic)
                        .font(.title3)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .rightToLeft)
                        .minimumScaleFactor(0.6)
                }
                Text(item.turkish)
                    .font(family == .accessoryRectangular ? .caption : .callout)
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                Text(item.reference)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            Text("İçerik yüklenemedi.").font(.caption)
        }
    }
}
