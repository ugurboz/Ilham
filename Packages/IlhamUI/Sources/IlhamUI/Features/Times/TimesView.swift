import PrayerTimesKit
import SwiftUI

/// Vakitler sekmesi.
struct TimesView: View {
    let model: AppModel
    @State private var isPickerPresented = false

    var body: some View {
        NavigationStack {
            ScrollView {
                // Dakikada bir yeniden çizim: vakit geçişi ve gün dönümü için yeterli; saniyeleri Text(timerInterval:) sayar.
                TimelineView(.everyMinute) { context in
                    VStack(spacing: 16) {
                        header(now: context.date)
                        banners
                        content(now: context.date)
                        LegalFooter()
                    }
                    .padding()
                }
            }
            .ilhamScreenBackground()
            .refreshable { await model.refresh() }
            .navigationTitle("Vakitler")
            .sheet(isPresented: $isPickerPresented) {
                DistrictPickerView(model: model)
            }
        }
    }

    private func header(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                isPickerPresented = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "location.fill")
                        .font(.subheadline)
                        .foregroundStyle(IlhamColor.accent)
                    Text(model.districtName)
                        .font(IlhamTypography.sectionTitle)
                        .foregroundStyle(.primary)
                    if let city = model.cityName {
                        Text(city).font(IlhamTypography.body).foregroundStyle(IlhamColor.secondaryText)
                    }
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IlhamColor.secondaryText)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("İlçe: \(model.districtName)")
            .accessibilityHint("İlçeyi değiştirmek için dokunun")

            Text(dateText(now: now))
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var banners: some View {
        if let message = model.refreshErrorMessage {
            StatusBanner(kind: .info, title: "Güncellenemedi", message: message)
        }
        if case let .ready(_, _, daysLeft) = model.displayState, model.isDataStale {
            StatusBanner(
                kind: .warning,
                title: "Vakit verisi azalıyor",
                message: daysLeft > 0
                    ? "Kayıtlı vakitler \(daysLeft) gün sonra bitiyor. Güncellemek için internete bağlanın."
                    : "Kayıtlı vakitler bugün bitiyor. Güncellemek için internete bağlanın."
            )
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        switch model.displayState {
        case let .ready(_, schedule, _):
            let snapshot = TimesSnapshot(schedule: schedule, now: now)
            let religious = ReligiousDaySummary(schedule: schedule, now: now, occurrences: model.religiousDays)
            if !religious.isEmpty {
                ReligiousDayCard(summary: religious, contentItems: model.contentItems)
            }
            if let next = snapshot.next {
                NextPrayerCard(
                    next: next,
                    timeText: snapshot.timeText(for: next),
                    current: snapshot.current?.prayer,
                    now: now
                )
                if !snapshot.rows.isEmpty {
                    PrayerTimesList(rows: snapshot.rows)
                }
            } else {
                noData
            }
        case let .maintenance(message):
            StatusBanner(
                kind: .danger,
                title: "Bakım çalışması",
                message: message ?? "Vakitler geçici olarak gösterilemiyor. Lütfen daha sonra tekrar deneyin."
            )
        case .noData:
            noData
        }
    }

    private var noData: some View {
        NoDataCard(isRefreshing: model.isRefreshing) {
            Task { await model.refresh(force: true) }
        }
    }

    private func dateText(now: Date) -> String {
        if case let .ready(_, schedule, _) = model.displayState {
            return TimesSnapshot(schedule: schedule, now: now).dateText(for: now)
        }
        return now.formatted(Date.FormatStyle(date: .complete, time: .omitted, locale: TimesSnapshot.locale))
    }
}

#Preview("Vakitler") {
    let model = PreviewSupport.makeModel()
    return TimesView(model: model)
        .task { await model.start() }
}
