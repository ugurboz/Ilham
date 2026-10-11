import ContentKit
import CoreKit
import PrayerTimesKit
import SwiftUI
import WidgetKit

/// Günün ayeti ya da hadisi: günler arasında ayet ve hadis dönüşümlü gelir. Veri pakete gömülüdür; ağ gerekmez,
/// gece yarısı değişir. Uygulamadaki gösterim tercihi "Favorilerimden" ise favorilerden seçer (yoksa günün içeriği).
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
        .configurationDisplayName("Günün Ayeti ve Hadisi")
        .description("Her gün bir ayet ya da hadis.")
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

    func placeholder(in context: Context) -> DailyContentEntry {
        DailyContentEntry(date: .now, item: Self.library.items(of: .verse).first)
    }

    /// O gün gösterilecek tür: Türkiye gününe göre bir gün ayet, bir gün hadis.
    static func kind(on date: Date) -> ContentKind {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PrayerSchedule.turkeyTimeZone
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return day.isMultiple(of: 2) ? .verse : .hadith
    }

    /// Günün ayeti ya da hadisi (tercih "Favorilerimden" ise favorilerden).
    static func item(on date: Date, settings: (source: ContentDisplayPreference.Source, favoriteIDs: [String])) -> ContentItem? {
        let kind = kind(on: date)
        return DisplayedContentSelector.select(
            kind: kind, from: library.items(of: kind), favoriteIDs: settings.favoriteIDs, source: settings.source, on: date
        )?.item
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
        completion(Self.makeEntries(now: .now).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyContentEntry>) -> Void) {
        let (entries, reloadAt) = Self.makeEntries(now: .now)
        completion(Timeline(entries: entries, policy: .after(reloadAt)))
    }

    /// İçerik İstanbul gece yarısında, alttaki ezan satırı her vakit sınırında değişir.
    static func makeEntries(now: Date) -> (entries: [DailyContentEntry], reloadAt: Date) {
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
            DailyContentEntry(date: date, item: item(on: date, settings: settings), nextPrayer: schedule?.next(after: date))
        }
        return (entries, min(boundaries.last ?? horizon, now.addingTimeInterval(6 * 60 * 60)))
    }
}

struct DailyContentWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: DailyContentEntry

    /// Büyük boyda metin büyür ki kart boş kalmasın; sığmazsa `minimumScaleFactor` küçültür.
    static func bodyFont(for family: WidgetFamily) -> Font {
        switch family {
        case .accessoryRectangular: .caption
        case .systemLarge: .system(.title3, design: .serif)
        default: .system(.callout, design: .serif)
        }
    }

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
                        .font(.custom(QuranFont.name, size: 26, relativeTo: .title2))
                        .foregroundStyle(WidgetPalette.arabic(colorScheme))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .rightToLeft)
                        .minimumScaleFactor(0.6)
                }
                Text(item.turkish)
                    .font(Self.bodyFont(for: family))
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
