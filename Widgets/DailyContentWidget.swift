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
                // Sabitlenmiş mesaj Bugün'deki kartta, günün ayeti/hadisi İçerik sekmesinde açılır.
                .widgetURL((entry.label != nil ? AppDestination.today : .content).url)
        }
        .configurationDisplayName("Günün Ayeti ve Hadisi")
        .description("Her gün bir ayet ya da hadis.")
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct DailyContentEntry: TimelineEntry {
    let date: Date
    let item: ContentItem?
    /// Panelden sabitlenmiş mesaj gösteriliyorsa onun etiketi ("Günün Mesajı" ya da başlık).
    var label: String?
    /// Alt satırdaki sıradaki ezan (vakit verisi yoksa ya da bakım modundaysa gösterilmez).
    var nextPrayer: PrayerMoment?
}

struct DailyContentProvider: TimelineProvider {
    private static let library = (try? ContentLibrary.bundled()) ?? ContentLibrary(version: 0, items: [])

    func placeholder(in context: Context) -> DailyContentEntry {
        DailyContentEntry(date: .now, item: Self.library.items(of: .verse).first)
    }

    /// O gün gösterilecek tür: ilçenin gününe göre bir gün ayet, bir gün hadis.
    static func kind(on date: Date, dayCalendar: DayCalendar) -> ContentKind {
        let day = dayCalendar.calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return day.isMultiple(of: 2) ? .verse : .hadith
    }

    /// Günün ayeti ya da hadisi (tercih "Favorilerimden" ise favorilerden). Uygulamadaki seçimle aynı takvim kullanılır.
    static func item(on date: Date, settings: (source: ContentDisplayPreference.Source, favoriteIDs: [String]),
                     dayCalendar: DayCalendar) -> ContentItem? {
        let kind = kind(on: date, dayCalendar: dayCalendar)
        return DisplayedContentSelector.select(
            kind: kind, from: library.items(of: kind), favoriteIDs: settings.favoriteIDs, source: settings.source, on: date,
            picker: DailyContentPicker(timeZone: dayCalendar.timeZone)
        )?.item
    }

    /// Seçili ilçenin takvimi (uygulamadaki `AppModel.dayCalendar` ile aynı kural); tablo yoksa Türkiye.
    static func dayCalendar(state: PrayerDisplayState, now: Date) -> DayCalendar {
        guard case let .ready(_, schedule, _) = state else { return .turkey }
        return schedule.dayCalendar(at: now)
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

    /// İçerik ilçenin gece yarısında, alttaki ezan satırı her vakit sınırında değişir.
    static func makeEntries(now: Date) -> (entries: [DailyContentEntry], reloadAt: Date) {
        let state = PrayerDataRepository().displayState(at: now)
        let dayCalendar = dayCalendar(state: state, now: now)
        let calendar = dayCalendar.calendar
        let today = calendar.startOfDay(for: now)
        let midnights = (1...2).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }

        var schedule: PrayerSchedule?
        if case let .ready(_, ready, _) = state { schedule = ready }
        let prayerBoundaries = schedule?.upcoming(after: now, limit: 10).map(\.date) ?? []
        let horizon = midnights.last ?? now.addingTimeInterval(86_400)
        let boundaries = [now] + Set(prayerBoundaries + midnights).filter { $0 > now && $0 <= horizon }.sorted()

        // Sabitlenmiş mesaj başladığı/bittiği anda ağa çıkmadan değişsin.
        let pinnedFeed = pinnedFeed()
        let pinnedBoundaries = pinnedFeed.boundaries(on: .widget, after: now).filter { $0 <= horizon }
        let allBoundaries = [now] + Set(boundaries.dropFirst() + pinnedBoundaries).sorted()

        let settings = displaySettings()
        let entries = allBoundaries.map { date in
            let pinned = pinnedFeed.active(on: .widget, at: date)
            return DailyContentEntry(date: date, item: pinned?.contentItem ?? item(on: date, settings: settings, dayCalendar: dayCalendar),
                                     label: pinned?.label, nextPrayer: schedule?.next(after: date))
        }
        return (entries, min(allBoundaries.last ?? horizon, now.addingTimeInterval(6 * 60 * 60)))
    }

    /// Uygulamanın App Group'a yazdığı sabitlenmiş mesajlar (widget ağa çıkmaz).
    static func pinnedFeed(store: AppGroupStore = AppGroupStore()) -> PinnedFeed {
        store.load(PinnedFeedCache.self, from: PinnedFeedCache.fileName)?.feed ?? .empty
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
                    Label(entry.label ?? (item.kind == .verse ? "Günün Ayeti" : "Günün Hadisi"),
                          systemImage: entry.label != nil ? "pin.fill" : (item.kind == .verse ? "book.closed" : "text.quote"))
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
