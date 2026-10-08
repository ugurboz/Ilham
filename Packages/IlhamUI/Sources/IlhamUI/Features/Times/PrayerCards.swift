import PrayerTimesKit
import SwiftUI

/// Sonraki vakit ve canlı geri sayım. Saniyelik güncellemeyi `Text(timerInterval:)` sistemin kendisi yapar
/// (görünüm yeniden çizilmez, pil dostu).
struct NextPrayerCard: View {
    let next: PrayerMoment
    let timeText: String
    let current: Prayer?
    let now: Date

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 56

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Sonraki vakit")
                    .font(IlhamTypography.overline)
                    .textCase(.uppercase)
                    .opacity(0.85)
                Spacer()
                if let current {
                    Text("Şu an \(current.displayName)")
                        .font(IlhamTypography.caption)
                        .opacity(0.85)
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Label(next.prayer.displayName, systemImage: next.prayer.symbolName)
                    .font(IlhamTypography.sectionTitle)
                Spacer()
                Text(timeText)
                    .font(IlhamTypography.prayerTime)
            }

            Text(timerInterval: min(now, next.date)...next.date, countsDown: true)
                .font(IlhamTypography.hero(size: heroSize))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel("\(next.prayer.displayName) vaktine kalan süre")
                .accessibilityValue(Text(next.date, style: .relative))
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [IlhamColor.heroGradientStart, IlhamColor.heroGradientEnd],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .accessibilityElement(children: .contain)
    }
}

/// Bugünün altı vakti; içinde bulunulan vakit vurgulanır.
struct PrayerTimesList: View {
    let rows: [TimesSnapshot.Row]

    var body: some View {
        IlhamCard(padding: 8) {
            VStack(spacing: 2) {
                ForEach(rows) { row in
                    PrayerRow(row: row)
                }
            }
        }
    }
}

private struct PrayerRow: View {
    let row: TimesSnapshot.Row

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: row.prayer.symbolName)
                .frame(width: 28)
                .foregroundStyle(row.isCurrent ? IlhamColor.accent : IlhamColor.secondaryText)
                .accessibilityHidden(true)
            Text(row.prayer.displayName)
                .font(row.isCurrent ? IlhamTypography.bodyEmphasis : IlhamTypography.body)
            Spacer()
            Text(row.time)
                .font(IlhamTypography.prayerTime)
                .foregroundStyle(row.isCurrent ? IlhamColor.accent : .primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            row.isCurrent ? IlhamColor.surfaceHighlight : Color.clear,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityValue(row.isCurrent ? "Şu anki vakit" : "")
        .accessibilityAddTraits(row.isCurrent ? .isSelected : [])
    }
}

/// Hiç vakit verisi yokken gösterilen kart.
struct NoDataCard: View {
    let isRefreshing: Bool
    let retry: () -> Void

    var body: some View {
        IlhamCard(padding: 24) {
            VStack(spacing: 12) {
                Image(systemName: "icloud.slash")
                    .font(.largeTitle)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .accessibilityHidden(true)
                Text("Vakit verisi yok, internete bağlanın")
                    .font(IlhamTypography.cardTitle)
                    .multilineTextAlignment(.center)
                Text("Seçili ilçenin vakitleri bağlantı kurulunca indirilecek.")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .multilineTextAlignment(.center)
                Button(action: retry) {
                    if isRefreshing {
                        ProgressView()
                    } else {
                        Text("Tekrar dene")
                    }
                }
                .buttonStyle(IlhamProminentButtonStyle())
                .disabled(isRefreshing)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
