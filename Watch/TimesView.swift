import PrayerTimesKit
import SwiftUI

/// Sıradaki vakit ve geri sayım, günün vakitleri. Geri sayımı sistem çizer; görünüm yalnızca vakit sınırlarında
/// yeniden hesaplanır (zamanlayıcı yok).
struct TimesView: View {
    let model: WatchModel

    var body: some View {
        TimelineView(.explicit(boundaries)) { context in
            content(now: context.date)
        }
    }

    /// Önümüzdeki vakit sınırları (yeniden çizim anları).
    private var boundaries: [Date] {
        let now = Date.now
        guard case let .ready(_, schedule, _) = model.displayState(at: now) else { return [now] }
        return [now] + schedule.upcoming(after: now, limit: 12).map(\.date)
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        switch model.displayState(at: now) {
        case let .ready(timetable, schedule, _):
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(DistrictCatalog.District.titleCased(
                        timetable.districtName, turkish: timetable.countryId == DistrictCatalog.District.turkeyCountryId))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let next = schedule.next(after: now) {
                        Text("\(next.prayer.displayName) vaktine")
                            .font(.headline)
                            .foregroundStyle(WatchPalette.gold)
                        Text(timerInterval: now...next.date, countsDown: true)
                            .font(.system(.title, design: .rounded, weight: .semibold))
                            .monospacedDigit()
                        Text("Ezan \(next.localTime)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Divider()
                    if let today = schedule.dayTimes(at: now) {
                        let current = schedule.current(at: now)?.prayer
                        ForEach(Prayer.allCases, id: \.self) { prayer in
                            HStack {
                                Text(prayer.displayName)
                                Spacer()
                                Text(today.time(for: prayer)).monospacedDigit()
                            }
                            .font(.body.weight(prayer == current ? .bold : .regular))
                            .foregroundStyle(prayer == current ? WatchPalette.gold : .primary)
                            .accessibilityElement(children: .combine)
                            .accessibilityValue(prayer == current ? "Şu anki vakit" : "")
                        }
                    }
                    if let age = model.staleness(at: now) {
                        Text("iPhone'dan \(Int(age / 86_400)) gün önce güncellendi")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }
            }
            .navigationTitle("Vakitler")
        case let .maintenance(message):
            Message(symbol: "wrench.and.screwdriver", text: message ?? "Vakitler geçici olarak gösterilemiyor.")
        case .noData:
            Message(symbol: "iphone", text: "Vakitler için iPhone'da İlham'ı açın.")
        }
    }
}

private struct Message: View {
    let symbol: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.title2).foregroundStyle(WatchPalette.gold)
            Text(text).font(.footnote).multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }
}
