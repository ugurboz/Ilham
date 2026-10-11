import ContentKit
import CoreKit
import PrayerTimesKit
import SwiftUI
import WidgetKit

/// Günün ayeti. Veri pakete gömülüdür; ağ gerekmez, gece yarısı değişir.
/// Uygulamadaki gösterim tercihi "Favorilerimden" ise favori ayetlerden seçer (favori ayet yoksa günün ayeti).
struct DailyContentWidget: Widget {
    /// Ayetin Arapçası Diyanet'in mushaf yazı tipiyle gösterilir (widget süreci kendi kaydını yapar).
    init() {
        QuranFont.registerIfNeeded()
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyContentWidget", provider: DailyContentProvider()) { entry in
            DailyContentWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("Günün Ayeti")
        .description("Her gün yeni bir ayet ve meali.")
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
    }
}

/// Günün hadisi: Günün Ayeti ile aynı seçim (gün başına sabit, "Favorilerimden" tercihine uyar), Arapça gösterilmez.
struct DailyHadithWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyHadithWidget", provider: DailyContentProvider(kind: .hadith)) { entry in
            DailyContentWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("Günün Hadisi")
        .description("Her gün Sahîh-i Buhârî'den bir hadis.")
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct DailyContentEntry: TimelineEntry {
    let date: Date
    let item: ContentItem?
    /// Alt satırdaki sıradaki ezan (vakit verisi yoksa ya da bakım modundaysa gösterilmez).
    var nextPrayer: PrayerMoment?
}

struct DailyContentProvider: TimelineProvider {
    private static let library = (try? ContentLibrary.bundled()) ?? ContentLibrary(version: 0, items: [])
    var kind: ContentKind = .verse

    private var items: [ContentItem] { Self.library.items(of: kind) }

    func placeholder(in context: Context) -> DailyContentEntry {
        DailyContentEntry(date: .now, item: items.first)
    }

    /// Uygulamanın App Group'a yazdığı tercih ve favoriler.
    static func displaySettings(
        store: AppGroupStore = AppGroupStore()
    ) -> (source: ContentDisplayPreference.Source, favoriteIDs: [String]) {
        let preference = store.load(ContentDisplayPreference.self, from: ContentDisplayPreference.fileName) ?? .default
        let favorites = store.load(FavoritesState.self, from: FavoritesState.fileName)?.ids ?? []
        return (preference.source, favorites)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyContentEntry) -> Void) {
        completion(Self.makeEntries(kind: kind, items: items, now: .now).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyContentEntry>) -> Void) {
        let (entries, reloadAt) = Self.makeEntries(kind: kind, items: items, now: .now)
        completion(Timeline(entries: entries, policy: .after(reloadAt)))
    }

    /// İçerik İstanbul gece yarısında, alttaki ezan satırı her vakit sınırında değişir.
    static func makeEntries(kind: ContentKind, items: [ContentItem], now: Date) -> (entries: [DailyContentEntry], reloadAt: Date) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PrayerSchedule.turkeyTimeZone
        let today = calendar.startOfDay(for: now)
        let midnights = (1...2).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }

        var schedule: PrayerSchedule?
        if case let .ready(_, ready, _) = PrayerDataRepository().displayState(at: now) { schedule = ready }
        let prayerBoundaries = schedule?.upcoming(after: now, limit: 10).map(\.date) ?? []
        let horizon = midnights.last ?? now.addingTimeInterval(86_400)
        let boundaries = [now] + Set(prayerBoundaries + midnights).filter { $0 > now && $0 <= horizon }.sorted()

        let settings = displaySettings()
        let entries = boundaries.map { date in
            let shown = DisplayedContentSelector.select(
                kind: kind, from: items, favoriteIDs: settings.favoriteIDs, source: settings.source, on: date
            )
            return DailyContentEntry(date: date, item: shown?.item, nextPrayer: schedule?.next(after: date))
        }
        return (entries, min(boundaries.last ?? horizon, now.addingTimeInterval(6 * 60 * 60)))
    }
}

struct DailyContentWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: DailyContentEntry

    var body: some View {
        if let item = entry.item {
            VStack(alignment: .leading, spacing: 6) {
                if family != .accessoryRectangular {
                    Label(item.kind == .verse ? "Günün Ayeti" : "Günün Hadisi",
                          systemImage: item.kind == .verse ? "book.closed" : "text.quote")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WidgetPalette.accent(colorScheme))
                }
                if family == .systemLarge, item.kind == .verse, let arabic = item.arabic {
                    Text(arabic)
                        .font(.custom(QuranFont.name, size: 20, relativeTo: .title3))
                        .foregroundStyle(WidgetPalette.arabic(colorScheme))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .rightToLeft)
                        .minimumScaleFactor(0.6)
                }
                Text(item.turkish)
                    .font(family == .accessoryRectangular ? .caption : .system(.callout, design: .serif))
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline) {
                    Text(item.reference)
                        .font(.caption2)
                        .foregroundStyle(WidgetPalette.secondary(colorScheme))
                    Spacer(minLength: 8)
                    if family != .accessoryRectangular, let next = entry.nextPrayer {
                        EzanCaption(moment: next, prominent: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            Text("İçerik yüklenemedi.").font(.caption)
        }
    }
}
