import CoreKit
import OSLog
import PrayerTimesKit
import SwiftUI
import WidgetKit

/// Sıradaki vakit ve geri sayım. Veri App Group'taki önbellekten okunur; geri sayımı sistem çizer.
struct NextPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextPrayerWidget", provider: NextPrayerProvider()) { entry in
            NextPrayerWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
                .widgetURL(AppDestination.today.url)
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

private struct CompletionBox<Value>: @unchecked Sendable {
    let call: (Value) -> Void
}

struct NextPrayerProvider: TimelineProvider {
    private static let logger = Logger(subsystem: "com.ugurboz.ilhamapp.widgets", category: "NextPrayer")

    func placeholder(in context: Context) -> NextPrayerEntry {
        Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0]
    }

    func getSnapshot(in context: Context, completion: @escaping (NextPrayerEntry) -> Void) {
        completion(Self.makeEntries(repository: PrayerDataRepository(), now: .now).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextPrayerEntry>) -> Void) {
        // WidgetKit tamamlama bloğu Sendable değil; her çağrıda bir kez çağrıldığı için kutuya alınır
        // (eski derleyiciler `nonisolated(unsafe)` yakalamayı `sending` kapanışa geçirmeyi kabul etmiyor).
        let box = CompletionBox(call: completion)
        Task {
            // Widget kendi zaman çizelgesini yeniletmez: dönen çizelge zaten yeni veriyi taşır, yeniden yükleme
            // istemek getTimeline → refresh → yeniden yükleme döngüsü kurar.
            let repository = PrayerDataRepository(onDataChanged: {})
            await repository.installSeedIfNeeded()
            // Uygulama uzun süre açılmasa da kill-switch ve yeni veri birkaç saat içinde widget'a ulaşsın.
            // Manifest küçüktür; tablo yalnızca veri değiştiyse iner.
            let now = Date.now
            if WidgetRefreshPolicy.needsRefresh(
                state: repository.displayState(at: now), manifestCheckedAt: repository.manifestCheckedAt, now: now
            ) {
                do {
                    _ = try await repository.refresh()
                } catch {
                    // Çevrimdışı ya da sunucu hatası: önbellekteki veriyle çizilir, bir sonraki yeniden yüklemede denenir.
                    Self.logger.notice("Widget yenilemesi başarısız: \(String(describing: error), privacy: .public)")
                }
            }
            let (entries, reloadAt) = Self.makeEntries(repository: repository, now: .now)
            box.call(Timeline(entries: entries, policy: .after(reloadAt)))
        }
    }

    static func makeEntries(repository: PrayerDataRepository, now: Date) -> (entries: [NextPrayerEntry], reloadAt: Date) {
        let result = WidgetTimelinePlanner.entries(
            for: repository.displayState(at: now), now: now, maintenanceUntil: repository.cachedManifest?.killSwitch.until
        )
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
    @Environment(\.colorScheme) private var colorScheme
    let district: String?
    let next: PrayerMoment
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(district ?? "İlham", systemImage: "location.fill")
                .font(.caption2)
                .foregroundStyle(WidgetPalette.secondary(colorScheme))
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(next.prayer.displayName)
                .font(.headline)
                .foregroundStyle(WidgetPalette.accent(colorScheme))
            Text(timerInterval: now...next.date, countsDown: true)
                .font(.system(.title, design: .serif, weight: .semibold))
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
    @Environment(\.colorScheme) private var colorScheme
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
                    if let hijri = today.hijriDate {
                        Text(hijri.formatted)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WidgetPalette.accent(colorScheme))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.bottom, 2)
                    }
                    ForEach(Prayer.allCases, id: \.self) { prayer in
                        HStack {
                            Text(prayer.displayName)
                            Spacer()
                            Text(today.time(for: prayer)).monospacedDigit()
                        }
                        .font(.caption)
                        .fontWeight(prayer == current?.prayer ? .bold : .regular)
                        .foregroundStyle(prayer == current?.prayer ? WidgetPalette.accent(colorScheme) : .primary)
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
/// `prominent`: vaktin asıl bilgi olmadığı widget'larda (Günün Ayeti) gözden kaçmasın diye vurgu renginde, kalın.
struct EzanCaption: View {
    @Environment(\.colorScheme) private var colorScheme
    let moment: PrayerMoment
    var district: String?
    var prominent = false

    var body: some View {
        let text = Text(district.map { "\(moment.ezanCaption) · \($0)" } ?? moment.ezanCaption)
            .monospacedDigit()
        Group {
            if prominent {
                Label { text } icon: { Image(systemName: "bell.fill").imageScale(.small) }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetPalette.accent(colorScheme))
                    .widgetAccentable()
            } else {
                text
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}

struct MessageView: View {
    let symbol: String
    let text: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
            Text(text).font(.caption).multilineTextAlignment(.center)
        }
    }
}

/// Widget renkleri: uygulamanın paleti. Açıkta krem zemin ve deniz yeşili; koyuda uygulamada seçilen palet
/// (Lacivert / Antrasit, App Group'taki `ilham.darkPalette`) ve altın vurgu.
enum WidgetPalette {
    static let gold = rgb(BrandPalette.gold)
    static let green = rgb(BrandPalette.green)
    static let nearWhite = rgb(BrandPalette.ivory)

    static var isCharcoal: Bool {
        UserDefaults(suiteName: AppGroup.identifier)?.string(forKey: BrandPalette.darkPaletteDefaultsKey) == "charcoal"
    }

    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? gold : green
    }

    static func secondary(_ scheme: ColorScheme) -> Color {
        guard scheme == .dark else { return .secondary }
        return isCharcoal ? rgb(BrandPalette.charcoalSecondaryText) : rgb(BrandPalette.navySecondaryText)
    }

    /// Vurgu dolgulu kutucuğun üstündeki yazı (koyuda altın üstünde koyu zemin rengi).
    static func onAccent(_ scheme: ColorScheme) -> Color {
        guard scheme == .dark else { return .white }
        return isCharcoal ? rgb(BrandPalette.charcoal) : rgb(BrandPalette.navy)
    }

    /// Vurgusuz kutucuk zemini.
    static func tile(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05)
    }

    static func arabic(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? nearWhite : .primary
    }

    static func background(_ scheme: ColorScheme) -> [Color] {
        guard scheme == .dark else { return [rgb(BrandPalette.cream), rgb(BrandPalette.creamBottom)] }
        return isCharcoal
            ? [rgb(BrandPalette.charcoal), rgb(BrandPalette.charcoalTop)]
            : [rgb(BrandPalette.navy), rgb(BrandPalette.navyTop)]
    }

    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Widget zemini: uygulamanın ekran zemini ve köşede hafif vurgu parıltısı (koyuda altın, açıkta yeşil).
struct WidgetBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LinearGradient(colors: WidgetPalette.background(colorScheme), startPoint: .top, endPoint: .bottom)
            RadialGradient(
                colors: [WidgetPalette.accent(colorScheme).opacity(colorScheme == .dark ? 0.14 : 0.10), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 220
            )
        }
    }
}
