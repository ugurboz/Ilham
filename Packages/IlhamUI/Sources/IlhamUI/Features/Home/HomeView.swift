import ContentKit
import PrayerTimesKit
import SwiftUI

/// "Bugün" sekmesi (ana ekran): hat, ilçe ve tarihler, sıradaki vakit, günün vakitleri, özel gün ve günün ayeti.
/// Sade tutulur; günün hadisi ve diğer içerik "İçerik" sekmesindedir.
struct HomeView: View {
    let model: AppModel
    @State private var isPickerPresented = false
    @State private var isHijriCalendarPresented = Self.opensHijriCalendar

    var body: some View {
        NavigationStack {
            ScrollView {
                // Dakikada bir yeniden çizim: vakit geçişi ve gün dönümü için yeterli; saniyeleri Text(timerInterval:) sayar.
                TimelineView(.everyMinute) { context in
                    VStack(spacing: 18) {
                        CalligraphyHeader()
                        header(now: context.date)
                        statusBanners
                        content(now: context.date)
                        LegalFooter()
                    }
                    .padding(.horizontal)
                    .padding(.bottom)
                }
            }
            .ilhamScreenBackground()
            .refreshable { await model.refresh() }
            #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
            #endif
            .sheet(isPresented: $isPickerPresented) {
                DistrictPickerView(model: model)
            }
            .sheet(isPresented: $isHijriCalendarPresented) {
                hijriCalendar
            }
        }
    }

    @ViewBuilder
    private var statusBanners: some View {
        if model.isDistrictUnpublished {
            StatusBanner(
                kind: .warning,
                title: "Bu ilçenin vakitleri güncellenemiyor",
                message: "Diyanet bu ilçe için artık vakit yayınlamıyor olabilir. Yakındaki bir ilçeyi seçin; "
                    + "kayıtlı vakitler bitene kadar gösterilmeye devam eder.",
                systemImage: "mappin.slash",
                action: ("İlçe seç", { isPickerPresented = true })
            )
        }
        if model.showsStorageWarning {
            StatusBanner(
                kind: .warning,
                title: "Bazı değişiklikler kaydedilemedi",
                message: "Telefonun depolama alanı dolmuş olabilir. Yer açtıktan sonra son işlemi tekrarlayın.",
                systemImage: "externaldrive.badge.exclamationmark",
                action: ("Tamam", { model.dismissStorageWarning() })
            )
        }
    }

    private func header(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                isPickerPresented = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "location.fill")
                        .font(.subheadline)
                        .foregroundStyle(IlhamColor.accent)
                    Text(model.districtName)
                        .font(.system(.title, design: .serif).weight(.semibold))
                        .foregroundStyle(.primary)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IlhamColor.secondaryText)
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("İlçe: \(model.districtName)")
            .accessibilityHint("İlçeyi değiştirmek için dokunun")

            let dates = dateTexts(now: now)
            Text(dates.gregorian)
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
            if let hijri = dates.hijri {
                Button {
                    isHijriCalendarPresented = true
                } label: {
                    HStack(spacing: 4) {
                        Text(hijri)
                        Image(systemName: "calendar")
                            .font(.caption2)
                    }
                    .font(IlhamTypography.caption.weight(.semibold))
                    .foregroundStyle(IlhamColor.accent)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hicri tarih: \(hijri)")
                .accessibilityHint("Hicri takvimi açar")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        switch model.displayState {
        case let .ready(_, schedule, _):
            let snapshot = TimesSnapshot(schedule: schedule, now: now)
            if let days = model.dataExpiryWarningDays {
                StatusBanner(
                    kind: .warning,
                    title: days <= 0 ? "Vakitler bugün bitiyor" : "Vakitler \(days) gün sonra bitiyor",
                    message: "İnternete bağlanınca kendiliğinden güncellenir.",
                    systemImage: "clock.badge.exclamationmark",
                    action: ("Şimdi yenile", { Task { _ = await model.refresh(force: true) } })
                )
            }
            if let next = snapshot.next {
                HeroPrayerCard(
                    next: next,
                    current: snapshot.current,
                    currentStart: schedule.currentStart(at: now)?.date,
                    timeText: snapshot.timeText(for: next),
                    currentTimeText: snapshot.current.map(snapshot.timeText(for:)),
                    now: now
                )
                if !snapshot.rows.isEmpty {
                    PrayerStrip(rows: snapshot.rows, next: snapshot.nextToday)
                }
                if let kerahat = Kerahat.current(in: schedule, at: now) {
                    KerahatNotice(window: kerahat, timeZone: schedule.dayTimes(at: now)?.timeZone ?? .current)
                }
            } else {
                noData
            }
            ramadan(schedule: schedule, now: now)
            specialDays(schedule: schedule, now: now)
        case let .maintenance(message):
            StatusBanner(
                kind: .danger,
                title: "Bakım çalışması",
                message: message ?? "Vakitler geçici olarak gösterilemiyor. Lütfen daha sonra tekrar deneyin."
            )
        case .noData:
            noData
        }
        if let pinned = model.visiblePinnedMessage(at: now) {
            PinnedMessageCard(message: pinned) { model.hidePinnedForToday(pinned) }
        }
        if let verse = model.dailySelection(on: now).verse {
            ContentCard(
                item: verse,
                isFavorite: model.favorites.isFavorite(verse.id),
                onToggleFavorite: { model.favorites.toggle(verse.id) },
                collections: model.collections,
                readMark: model.dailyGoal.readMark(for: .verse)
            )
        }
    }

    /// Dini gün (kandil, bayram) kartı ve Cuma günü "Hayırlı Cumalar" kartı.
    @ViewBuilder
    private func specialDays(schedule: PrayerSchedule, now: Date) -> some View {
        let religious = ReligiousDaySummary(schedule: schedule, now: now, occurrences: model.religiousDays)
        if !religious.isEmpty {
            ReligiousDayCard(summary: religious, contentItems: model.contentItems)
        }
        if let friday = Friday.status(in: schedule, at: now) {
            FridayCard(status: friday, now: now, item: FridayContent.item(in: model.contentItems))
        }
    }

    /// Ramazan'da sahur/iftar kartı; Ramazan tabloda görünmeye başlayınca imsakiye satırı.
    @ViewBuilder
    private func ramadan(schedule: PrayerSchedule, now: Date) -> some View {
        let todayISO = schedule.dayTimes(at: now)?.date
        let imsakiye = Ramadan.imsakiye(in: schedule.days, from: todayISO)
        let isComplete = Ramadan.isComplete(imsakiye, in: schedule.days)
        if let status = Ramadan.status(in: schedule, at: now) {
            RamadanCard(status: status, imsakiye: imsakiye, isImsakiyeComplete: isComplete, now: now,
                        todayISO: todayISO, kaza: model.kaza, districtName: model.districtName)
        } else if !imsakiye.isEmpty {
            UpcomingRamadanRow(imsakiye: imsakiye, isImsakiyeComplete: isComplete, todayISO: todayISO,
                               districtName: model.districtName)
        }
    }

    /// Ekran görüntüsü/test için: `-IlhamHijriCalendar 1` başlatma argümanı (yalnızca DEBUG).
    private static var opensHijriCalendar: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "IlhamHijriCalendar")
        #else
        return false
        #endif
    }

    @ViewBuilder
    private var hijriCalendar: some View {
        if case let .ready(_, schedule, _) = model.displayState {
            HijriCalendarView(months: HijriCalendar.months(in: schedule.days, occurrences: model.religiousDays),
                              todayISO: schedule.dayTimes(at: model.now())?.date)
        } else {
            HijriCalendarView(months: [], todayISO: nil)
        }
    }

    private var noData: some View {
        NoDataCard(isRefreshing: model.isRefreshing) {
            Task { await model.refresh(force: true) }
        }
    }

    private func dateTexts(now: Date) -> (gregorian: String, hijri: String?) {
        if case let .ready(_, schedule, _) = model.displayState {
            let snapshot = TimesSnapshot(schedule: schedule, now: now)
            return (snapshot.gregorianDateText(for: now), snapshot.today?.hijriDate?.formatted)
        }
        return (now.formatted(Date.FormatStyle(date: .complete, time: .omitted, locale: TimesSnapshot.locale)), nil)
    }
}

#Preview("Bugün") {
    let model = PreviewSupport.makeModel()
    return HomeView(model: model)
        .task { await model.start() }
}

/// Kerâhet vaktindeyken sakin bir not: hangi vakit, ne zaman biter (yaklaşık), hüküm ve kaynak.
private struct KerahatNotice: View {
    let window: Kerahat.Window
    let timeZone: TimeZone

    private var endText: String {
        window.end.formatted(Date.FormatStyle(locale: TimesSnapshot.locale, timeZone: timeZone).hour().minute())
    }

    var body: some View {
        StatusBanner(
            kind: .info,
            title: "Kerâhet vakti · \(window.kind.title.lowercased(with: TimesSnapshot.locale)) (bitiş yaklaşık \(endText))",
            message: "\(window.kind.note) Kaynak: Din İşleri Yüksek Kurulu.",
            systemImage: "sun.horizon"
        )
    }
}
