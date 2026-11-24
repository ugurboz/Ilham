import ContentKit
import CoreKit
import PrayerTimesKit
import SwiftUI
import WidgetKit

// MARK: - Günün Vakitleri

/// Bugünün altı vakti; sıradaki vakit vurgulu, üstte geri sayım. Timeline `NextPrayerProvider` ile ortaktır.
struct TodayTimesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayTimesWidget", provider: NextPrayerProvider()) { entry in
            TodayTimesWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
                .widgetURL(AppDestination.today.url)
        }
        .configurationDisplayName("Günün Vakitleri")
        .description("Bugünün bütün vakitleri; sıradaki vakit ve kalan süre.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct TodayTimesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NextPrayerEntry

    var body: some View {
        switch entry.snapshot.status {
        case let .ready(_, next, today?):
            switch family {
            case .accessoryRectangular:
                CompactTimesGrid(today: today, next: next)
            case .systemSmall:
                TimesList(today: today, next: next, rowFont: .caption, showsIcons: false)
            case .systemLarge:
                VStack(alignment: .leading, spacing: 12) {
                    PrayerHeader(district: entry.snapshot.districtName, next: next, now: entry.date, today: today, large: true)
                    TimesList(today: today, next: next, rowFont: .title3, showsIcons: true)
                }
            default:
                VStack(alignment: .leading, spacing: 10) {
                    PrayerHeader(district: entry.snapshot.districtName, next: next, now: entry.date, today: today, large: false)
                    TimesStrip(today: today, next: next)
                }
            }
        case .ready:
            MessageView(symbol: "icloud.slash", text: "Vakitleri güncellemek için İlham'ı açın.")
        case let .maintenance(message):
            MessageView(symbol: "wrench.and.screwdriver", text: message ?? "Vakitler geçici olarak gösterilemiyor.")
        case .noData:
            MessageView(symbol: "icloud.slash", text: "Vakitleri güncellemek için İlham'ı açın.")
        }
    }
}

/// Vakit adının yanındaki simge.
extension Prayer {
    var widgetSymbol: String {
        switch self {
        case .imsak: "moon.stars"
        case .gunes: "sunrise"
        case .ogle: "sun.max"
        case .ikindi: "sun.min"
        case .aksam: "sunset"
        case .yatsi: "moon"
        }
    }

    /// Kilit ekranındaki sıkışık liste için kısa ad.
    var shortName: String {
        switch self {
        case .imsak: "İms"
        case .gunes: "Gün"
        case .ogle: "Öğl"
        case .ikindi: "İkn"
        case .aksam: "Akş"
        case .yatsi: "Yat"
        }
    }
}

/// Sıradaki vakit bugün içindeyse vurgulanır (yatsıdan sonra sıradaki yarının imsakidir; o zaman vurgu yok).
private func isHighlighted(_ prayer: Prayer, next: PrayerMoment, today: DayTimes) -> Bool {
    next.prayer == prayer && today.time(for: prayer) == next.localTime
}

/// Üst satır: konum, sıradaki vakit ve geri sayım; büyük boyda tarih de.
private struct PrayerHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    let district: String?
    let next: PrayerMoment
    let now: Date
    let today: DayTimes
    let large: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Label(district ?? "İlham", systemImage: "location.fill")
                    .font(.caption2)
                    .foregroundStyle(WidgetPalette.secondary(colorScheme))
                    .lineLimit(1)
                if large, let hijri = today.hijriDate {
                    Text(hijri.formatted)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WidgetPalette.accent(colorScheme))
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(next.prayer.displayName) vaktine")
                    .font(.caption)
                    .foregroundStyle(WidgetPalette.secondary(colorScheme))
                Text(timerInterval: now...next.date, countsDown: true)
                    .font(.system(large ? .title : .title3, design: .serif, weight: .semibold))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))
                    .widgetAccentable()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Altı vakit alt alta.
private struct TimesList: View {
    @Environment(\.colorScheme) private var colorScheme
    let today: DayTimes
    let next: PrayerMoment
    let rowFont: Font
    let showsIcons: Bool

    var body: some View {
        VStack(spacing: showsIcons ? 6 : 2) {
            ForEach(Prayer.allCases, id: \.self) { prayer in
                let highlighted = isHighlighted(prayer, next: next, today: today)
                HStack(spacing: 8) {
                    if showsIcons {
                        Image(systemName: prayer.widgetSymbol)
                            .frame(width: 26)
                            .foregroundStyle(highlighted ? WidgetPalette.accent(colorScheme) : WidgetPalette.secondary(colorScheme))
                    }
                    Text(prayer.displayName)
                    Spacer(minLength: 4)
                    Text(today.time(for: prayer)).monospacedDigit()
                }
                .font(rowFont)
                .fontWeight(highlighted ? .bold : .regular)
                .foregroundStyle(highlighted ? WidgetPalette.accent(colorScheme) : .primary)
                .padding(.horizontal, showsIcons ? 10 : 0)
                .padding(.vertical, showsIcons ? 6 : 0)
                .background {
                    if showsIcons && highlighted {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(WidgetPalette.accent(colorScheme).opacity(0.14))
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// Altı vakit yan yana kutucuklar (orta boy).
private struct TimesStrip: View {
    @Environment(\.colorScheme) private var colorScheme
    let today: DayTimes
    let next: PrayerMoment

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Prayer.allCases, id: \.self) { prayer in
                let highlighted = isHighlighted(prayer, next: next, today: today)
                VStack(spacing: 3) {
                    Image(systemName: prayer.widgetSymbol).font(.caption2)
                    Text(prayer.displayName)
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(today.time(for: prayer))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .foregroundStyle(highlighted ? WidgetPalette.onAccent(colorScheme) : .primary)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(highlighted ? WidgetPalette.accent(colorScheme) : WidgetPalette.tile(colorScheme))
                )
            }
        }
    }
}

/// Kilit ekranı: altı vakit iki satırda.
private struct CompactTimesGrid: View {
    let today: DayTimes
    let next: PrayerMoment

    var body: some View {
        let rows = [Array(Prayer.allCases.prefix(3)), Array(Prayer.allCases.suffix(3))]
        VStack(alignment: .leading, spacing: 2) {
            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: 6) {
                    ForEach(rows[index], id: \.self) { prayer in
                        Text("\(prayer.shortName) \(today.time(for: prayer))")
                            .fontWeight(isHighlighted(prayer, next: next, today: today) ? .bold : .regular)
                            .monospacedDigit()
                    }
                }
            }
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Ayet ve Vakit

/// Sıradaki vakit ve günün ayeti ya da hadisi bir arada.
struct VerseAndPrayerWidget: Widget {
    init() {
        QuranFont.registerIfNeeded()
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VerseAndPrayerWidget", provider: VerseAndPrayerProvider()) { entry in
            VerseAndPrayerWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
                .widgetURL(AppDestination.today.url)
        }
        .configurationDisplayName("Vakit ve Günün Ayeti")
        .description("Sıradaki vakit, kalan süre ve günün ayeti ya da hadisi bir arada.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct VerseAndPrayerEntry: TimelineEntry {
    let snapshot: PrayerWidgetSnapshot
    let verse: ContentItem?
    var date: Date { snapshot.date }
}

/// Vakit girişleri `NextPrayerProvider` ile aynıdır; her girişe o günün ayeti ya da hadisi eklenir
/// (`DailyContentProvider` ile aynı seçim).
struct VerseAndPrayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> VerseAndPrayerEntry {
        Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0]
    }

    func getSnapshot(in context: Context, completion: @escaping (VerseAndPrayerEntry) -> Void) {
        completion(Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseAndPrayerEntry>) -> Void) {
        let (entries, reloadAt) = Self.makeEntries(repository: PrayerDataRepository(), now: .now)
        completion(Timeline(entries: entries, policy: .after(reloadAt)))
    }

    static func makeEntries(repository: PrayerDataRepository, now: Date) -> (entries: [VerseAndPrayerEntry], reloadAt: Date) {
        let prayers = NextPrayerProvider.makeEntries(repository: repository, now: now)
        let settings = DailyContentProvider.displaySettings()
        let pinnedFeed = DailyContentProvider.pinnedFeed()
        let entries = prayers.entries.map { entry in
            VerseAndPrayerEntry(snapshot: entry.snapshot,
                                verse: pinnedFeed.active(on: .widget, at: entry.date)?.contentItem
                                    ?? DailyContentProvider.item(on: entry.date, settings: settings))
        }
        // Sabitlenmiş mesajın başlangıç/bitişinde de yeniden çizilsin.
        let nextPinnedChange = pinnedFeed.boundaries(on: .widget, after: now).first
        return (entries, min(prayers.reloadAt, nextPinnedChange ?? prayers.reloadAt))
    }
}

struct VerseAndPrayerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: VerseAndPrayerEntry

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 12 : 8) {
            if case let .ready(_, next, today?) = entry.snapshot.status {
                PrayerHeader(district: entry.snapshot.districtName, next: next, now: entry.date, today: today,
                             large: family == .systemLarge)
                if family == .systemLarge {
                    TimesStrip(today: today, next: next)
                }
            } else {
                Label("Vakitler için İlham'ı açın", systemImage: "icloud.slash")
                    .font(.caption)
                    .foregroundStyle(WidgetPalette.secondary(colorScheme))
            }
            Divider().overlay(WidgetPalette.accent(colorScheme).opacity(0.3))
            if let verse = entry.verse {
                if family == .systemLarge, verse.kind == .verse, let arabic = verse.arabic {
                    Text(arabic)
                        .font(.custom(QuranFont.name, size: 20, relativeTo: .title3))
                        .foregroundStyle(WidgetPalette.arabic(colorScheme))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .rightToLeft)
                        .minimumScaleFactor(0.6)
                }
                Text(verse.turkish)
                    .font(.system(family == .systemLarge ? .body : .footnote, design: .serif))
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                Text(verse.reference)
                    .font(.caption2)
                    .foregroundStyle(WidgetPalette.secondary(colorScheme))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Sonraki Vakit · Ramazan'da İftar

/// Ramazan'da sahur (imsak) ve iftara geri sayım, diğer aylarda sıradaki vakit. Ay, Diyanet tablosundaki hicri
/// tarihten okunur (`Ramadan.status`); widget Ramazan girince kendiliğinden iftar sayacına döner.
struct ImsakIftarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ImsakIftarWidget", provider: ImsakIftarProvider()) { entry in
            ImsakIftarWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
                .widgetURL(AppDestination.today.url)
        }
        .configurationDisplayName("Ramazan'da İftar")
        .description("Ramazan'da iftara ve sahura kalan süre; diğer aylarda sıradaki vakit.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryCircular])
    }
}

struct ImsakIftarEntry: TimelineEntry {
    enum Mode {
        case ramadan(Ramadan.Status)
        case prayer(next: PrayerMoment, start: Date?)
        case unavailable
    }

    let date: Date
    let mode: Mode
}

struct ImsakIftarProvider: TimelineProvider {
    func placeholder(in context: Context) -> ImsakIftarEntry {
        Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0]
    }

    func getSnapshot(in context: Context, completion: @escaping (ImsakIftarEntry) -> Void) {
        completion(Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ImsakIftarEntry>) -> Void) {
        let (entries, reloadAt) = Self.makeEntries(repository: PrayerDataRepository(), now: .now)
        completion(Timeline(entries: entries, policy: .after(reloadAt)))
    }

    /// Her vakit sınırında yeni giriş: Ramazan'daysa sahur/iftar durumu, değilse sıradaki vakit.
    static func makeEntries(repository: PrayerDataRepository, now: Date) -> (entries: [ImsakIftarEntry], reloadAt: Date) {
        guard case let .ready(_, schedule, _) = repository.displayState(at: now) else {
            return ([ImsakIftarEntry(date: now, mode: .unavailable)], now.addingTimeInterval(60 * 60))
        }
        let boundaries = [now] + schedule.upcoming(after: now, limit: 12).map(\.date)
        let entries = boundaries.map { date -> ImsakIftarEntry in
            if let status = Ramadan.status(in: schedule, at: date) {
                return ImsakIftarEntry(date: date, mode: .ramadan(status))
            }
            guard let next = schedule.next(after: date) else { return ImsakIftarEntry(date: date, mode: .unavailable) }
            return ImsakIftarEntry(date: date, mode: .prayer(next: next, start: schedule.current(at: date)?.date))
        }
        let reloadAt = min(boundaries.last ?? now, now.addingTimeInterval(6 * 60 * 60))
        return (entries, reloadAt)
    }
}

struct ImsakIftarWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: ImsakIftarEntry

    var body: some View {
        switch entry.mode {
        case let .ramadan(status):
            ramadan(status)
        case let .prayer(next, start):
            prayer(next, start: start)
        case .unavailable:
            MessageView(symbol: "icloud.slash", text: "Vakitleri güncellemek için İlham'ı açın.")
        }
    }

    @ViewBuilder
    private func ramadan(_ status: Ramadan.Status) -> some View {
        let fasting = status.phase == .fasting
        switch family {
        case .accessoryCircular:
            ProgressView(timerInterval: (status.start ?? entry.date)...status.target, countsDown: true) {
                Text(fasting ? "İft" : "Sah")
            } currentValueLabel: {
                Text(fasting ? status.iftarTime : status.imsakTime).monospacedDigit()
            }
            .progressViewStyle(.circular)
            .widgetAccentable()
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text(fasting ? "İftara kalan" : "Sahura kalan").font(.headline).widgetAccentable()
                Text(timerInterval: entry.date...status.target, countsDown: true).monospacedDigit()
                Text("Sahur \(status.imsakTime) · İftar \(status.iftarTime)").font(.caption2).monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text("Ramazan \(status.fastDay). gün")
                    .font(.caption2)
                    .foregroundStyle(WidgetPalette.secondary(colorScheme))
                Text(fasting ? "İftara kalan" : "Sahura kalan")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetPalette.accent(colorScheme))
                Text(timerInterval: entry.date...status.target, countsDown: true)
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Spacer(minLength: 0)
                timeRow("Sahur", status.imsakTime, symbol: "moon.stars", active: !fasting)
                timeRow("İftar", status.iftarTime, symbol: "sunset", active: fasting)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func prayer(_ next: PrayerMoment, start: Date?) -> some View {
        switch family {
        case .accessoryCircular:
            ProgressView(timerInterval: min(start ?? entry.date, entry.date)...next.date, countsDown: true) {
                Text(String(next.prayer.displayName.prefix(3)))
            } currentValueLabel: {
                Text(next.localTime).monospacedDigit()
            }
            .progressViewStyle(.circular)
            .widgetAccentable()
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text(next.prayer.displayName).font(.headline).widgetAccentable()
                Text(timerInterval: entry.date...next.date, countsDown: true).monospacedDigit()
                EzanCaption(moment: next)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text("\(next.prayer.displayName) vaktine")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetPalette.accent(colorScheme))
                Text(timerInterval: entry.date...next.date, countsDown: true)
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Spacer(minLength: 0)
                EzanCaption(moment: next, prominent: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func timeRow(_ title: String, _ time: String, symbol: String, active: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).frame(width: 18)
            Text(title)
            Spacer(minLength: 4)
            Text(time).monospacedDigit()
        }
        .font(.subheadline)
        .fontWeight(active ? .bold : .regular)
        .foregroundStyle(active ? WidgetPalette.accent(colorScheme) : .primary)
    }
}

// MARK: - Ramazan geri sayımı (Live Activity)

/// Kilit ekranı ve Dynamic Island: sahura (imsak) ya da iftara kalan süre. Durumu uygulama başlatır/günceller
/// (`RamadanLiveActivity`); geri sayımı sistem çizer.
struct RamadanLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RamadanActivityAttributes.self) { context in
            RamadanLockScreenView(state: context.state, districtName: context.attributes.districtName,
                                  isStale: context.isStale)
                .activityBackgroundTint(WidgetPalette.rgb(0x0E1A2B))
                .activitySystemActionForegroundColor(WidgetPalette.gold)
                .widgetURL(AppDestination.today.url)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(state.shortTitle, systemImage: state.phase == .sahur ? "moon.stars.fill" : "sunset.fill")
                        .font(.headline)
                        .foregroundStyle(WidgetPalette.gold)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RamadanTimer(state: state, isStale: context.isStale)
                        .font(.title2.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(context.attributes.districtName) · \(state.shortTitle.lowercased(with: Locale(identifier: "tr_TR"))) \(state.targetTime) · Ramazan'ın \(state.fastDay). günü")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            } compactLeading: {
                Image(systemName: state.phase == .sahur ? "moon.stars.fill" : "sunset.fill")
                    .foregroundStyle(WidgetPalette.gold)
            } compactTrailing: {
                RamadanTimer(state: state, isStale: context.isStale)
                    .frame(maxWidth: 64)
            } minimal: {
                Image(systemName: state.phase == .sahur ? "moon.stars.fill" : "sunset.fill")
                    .foregroundStyle(WidgetPalette.gold)
            }
            .keylineTint(WidgetPalette.gold)
            .widgetURL(AppDestination.today.url)
        }
    }
}

private struct RamadanTimer: View {
    let state: RamadanActivityContent
    let isStale: Bool

    var body: some View {
        if isStale || state.target <= .now {
            Text(state.targetTime).monospacedDigit()
        } else {
            Text(timerInterval: Date.now...state.target, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct RamadanLockScreenView: View {
    let state: RamadanActivityContent
    let districtName: String
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Label(isStale ? state.finishedText : state.title,
                          systemImage: state.phase == .sahur ? "moon.stars.fill" : "sunset.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WidgetPalette.gold)
                    Text("\(districtName) · Ramazan'ın \(state.fastDay). günü")
                        .font(.caption)
                        .foregroundStyle(WidgetPalette.nearWhite.opacity(0.75))
                }
                Spacer(minLength: 8)
                RamadanTimer(state: state, isStale: isStale)
                    .font(.system(.title, design: .serif, weight: .semibold))
                    .foregroundStyle(WidgetPalette.nearWhite)
            }
            if let start = state.start, start < state.target, !isStale {
                ProgressView(timerInterval: start...state.target, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(WidgetPalette.gold)
            }
            Text("\(state.shortTitle) \(state.targetTime) · Diyanet takvimi")
                .font(.caption2)
                .foregroundStyle(WidgetPalette.nearWhite.opacity(0.6))
        }
        .padding(16)
        .accessibilityElement(children: .combine)
    }
}
