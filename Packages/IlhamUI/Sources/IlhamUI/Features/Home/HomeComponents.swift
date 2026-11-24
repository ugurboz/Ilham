import CoreKit
import PrayerTimesKit
import SwiftUI

/// Ana ekranın üstündeki hat: Kaf 50:1, Aref Ruqaa ile altın (açıkta bronz) geçişle.
/// Süs amaçlıdır; ekran okuyucudan gizlenir.
struct CalligraphyHeader: View {
    static let text = "قٓ ۚ وَٱلْقُرْءَانِ ٱلْمَجِيدِ"

    var body: some View {
        Text(Self.text)
            .font(IlhamTypography.calligraphy(size: 46))
            .foregroundStyle(
                LinearGradient(colors: [IlhamColor.calligraphyTop, IlhamColor.calligraphyBottom],
                               startPoint: .top, endPoint: .bottom)
            )
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .environment(\.layoutDirection, .rightToLeft)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .accessibilityHidden(true)
    }
}

/// Sıradaki vakit: canlı geri sayım, vakit saati, önceki vakitten bu yana ilerleme; arka planda girih motifi.
/// Saniyelik güncellemeyi `Text(timerInterval:)` sistemin kendisi yapar (görünüm yeniden çizilmez, pil dostu).
struct HeroPrayerCard: View {
    let next: PrayerMoment
    let current: PrayerMoment?
    /// İçinde bulunulan vaktin başlangıcı; tabloda yoksa tahmin (bkz. `PrayerSchedule.currentStart`).
    let currentStart: Date?
    let timeText: String
    let currentTimeText: String?
    let now: Date

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 58

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(next.prayer.displayName) vaktine kalan".uppercased(with: Locale(identifier: "tr_TR")))
                    .font(IlhamTypography.overline)
                    .tracking(1.2)
                Spacer()
                Text(timeText)
                    .font(IlhamTypography.prayerTime)
            }
            .opacity(0.85)

            Text(timerInterval: min(now, next.date)...next.date, countsDown: true)
                .font(IlhamTypography.hero(size: heroSize))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel("\(next.prayer.displayName) vaktine kalan süre")
                .accessibilityValue(Text(next.date, style: .relative))

            if let progress {
                ProgressView(value: progress)
                    .progressViewStyle(HeroProgressStyle())
                    .accessibilityHidden(true)
            }

            if let current, let currentTimeText {
                let name = current.prayer.displayName.lowercased(with: Locale(identifier: "tr_TR"))
                Text("Şu an \(name) vakti · \(TurkishSuffix.attach(.ablative, to: currentTimeText)) beri")
                    .font(IlhamTypography.caption)
                    .opacity(0.85)
            } else if currentStart != nil, next.prayer == .imsak {
                // Dünün yatsısı tabloda yok; başlangıç tahmin olduğundan saat yazılmaz.
                Text("Şu an yatsı vakti")
                    .font(IlhamTypography.caption)
                    .opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                LinearGradient(colors: [IlhamColor.heroGradientStart, IlhamColor.heroGradientEnd],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                GirihPattern()
                    .stroke(IlhamColor.heroMotif, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .accessibilityElement(children: .contain)
    }

    /// Önceki vakitten sıradakine geçen sürenin oranı; başlangıç bilinmiyorsa gösterilmez.
    private var progress: Double? {
        guard let start = currentStart ?? current?.date, next.date > start else { return nil }
        return min(1, max(0, now.timeIntervalSince(start) / next.date.timeIntervalSince(start)))
    }
}

private struct HeroProgressStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(IlhamColor.heroTrack)
                Capsule().fill(IlhamColor.heroProgress)
                    .frame(width: proxy.size.width * (configuration.fractionCompleted ?? 0))
            }
        }
        .frame(height: 6)
    }
}

/// Kendi geometrik motifimiz: 56 pt'lik karolarda iç içe iki kare (8 köşeli yıldız), merkezde daire ve
/// karoları birleştiren kısa çizgiler.
struct GirihPattern: Shape {
    var tile: CGFloat = 56

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let half = tile / 2
        let side = tile / 2
        var y: CGFloat = 0
        while y < rect.height {
            var x: CGFloat = 0
            while x < rect.width {
                let center = CGPoint(x: x + half, y: y + half)
                let square = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
                path.addRect(square)
                path.addPath(Path(square), transform: CGAffineTransform(translationX: center.x, y: center.y)
                    .rotated(by: .pi / 4)
                    .translatedBy(x: -center.x, y: -center.y))
                path.addEllipse(in: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
                for (from, to) in [((x, center.y), (x + 8, center.y)), ((x + tile - 8, center.y), (x + tile, center.y)),
                                   ((center.x, y), (center.x, y + 8)), ((center.x, y + tile - 8), (center.x, y + tile))] {
                    path.move(to: CGPoint(x: from.0, y: from.1))
                    path.addLine(to: CGPoint(x: to.0, y: to.1))
                }
                x += tile
            }
            y += tile
        }
        return path
    }
}

/// Günün altı vakti tek satırda: geçmiş soluk, içinde bulunulan çerçeveli, sıradaki dolu vurgu.
struct PrayerStrip: View {
    let rows: [TimesSnapshot.Row]
    let next: Prayer?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        AdaptiveChipStack {
            ForEach(rows) { row in
                let isNext = row.prayer == next
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        HStack {
                            Text(row.prayer.displayName).font(.body.weight(.semibold))
                            Spacer(minLength: 8)
                            Text(row.time).font(.body.weight(.semibold).monospacedDigit()).fixedSize()
                        }
                        .accessibilityRowText()
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 44)
                    } else {
                        VStack(spacing: 4) {
                            Text(row.prayer.displayName)
                                .font(.caption2.weight(.semibold))
                            Text(row.time)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 52)
                    }
                }
                .foregroundStyle(isNext ? IlhamColor.onAccent : (isPast(row) ? IlhamColor.secondaryText : .primary))
                .background(isNext ? IlhamColor.accent : IlhamColor.surface,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    if row.isCurrent {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(IlhamColor.accent, lineWidth: 1.5)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(row.isCurrent ? "Şu anki vakit" : (isNext ? "Sıradaki vakit" : ""))
            }
        }
    }

    /// Sıradaki vakitten önce gelen ve içinde bulunulmayan vakitler geçmiştir.
    private func isPast(_ row: TimesSnapshot.Row) -> Bool {
        guard !row.isCurrent else { return false }
        guard let next, let nextIndex = rows.firstIndex(where: { $0.prayer == next }),
              let index = rows.firstIndex(where: { $0.prayer == row.prayer }) else {
            return next == nil // yatsıdan sonra bugünün hepsi geçmiştir
        }
        return index < nextIndex
    }
}
