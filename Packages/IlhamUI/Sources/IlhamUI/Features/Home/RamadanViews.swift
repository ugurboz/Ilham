import PrayerTimesKit
import SwiftUI

/// Ramazan'da ana ekrandaki kart: orucun kaçıncı günü, iftara ya da sahura kalan süre, günün imsak ve iftar saati.
/// İlk sahurun gecesinden (1 Ramazan'dan önceki akşam) son iftara kadar görünür.
struct RamadanCard: View {
    let status: Ramadan.Status
    let imsakiye: [DayTimes]
    let isImsakiyeComplete: Bool
    let now: Date
    /// İftardan sonra (sıradaki sahur yarının orucu için) "bugünkü orucu tutamadım" seçeneği gösterilir.
    var todayISO: String?
    var kaza: KazaModel?
    var districtName = ""

    @ScaledMetric(relativeTo: .title) private var countdownSize: CGFloat = 34

    var body: some View {
        IlhamCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Label("Ramazan'ın \(status.fastDay). günü", systemImage: "moon.stars.fill")
                        .font(.system(.headline, design: .serif))
                        .foregroundStyle(IlhamColor.accent)
                    Spacer()
                    NavigationLink {
                        ImsakiyeView(days: imsakiye, isComplete: isImsakiyeComplete, todayISO: status.date,
                                     districtName: districtName)
                    } label: {
                        Text("İmsakiye")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(status.phase == .fasting ? "İftara kalan" : "Sahura (imsaka) kalan")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                    Text(timerInterval: min(now, status.target)...status.target, countsDown: true)
                        .font(IlhamTypography.hero(size: countdownSize))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityLabel(status.phase == .fasting ? "İftara kalan süre" : "Sahura kalan süre")
                        .accessibilityValue(Text(status.target, style: .relative))
                }

                if let progress {
                    ProgressView(value: progress)
                        .tint(IlhamColor.accent)
                        .accessibilityHidden(true)
                }

                AdaptiveChipStack(spacing: 8) {
                    TimeChip(title: "Sahur (imsak)", time: status.imsakTime, isActive: status.phase == .sahur)
                    TimeChip(title: "İftar (akşam)", time: status.iftarTime, isActive: status.phase == .fasting)
                }
                if let kaza, let todayISO, status.phase == .sahur, status.date > todayISO {
                    Divider()
                    if kaza.isTodayRamadanMissed {
                        HStack {
                            Label("Bugünkü oruç kazaya eklendi", systemImage: "checkmark.circle")
                                .font(IlhamTypography.caption)
                                .foregroundStyle(IlhamColor.secondaryText)
                            Spacer()
                            Button("Geri al") { kaza.undo() }
                                .font(IlhamTypography.caption.weight(.semibold))
                        }
                    } else {
                        Button {
                            kaza.missedRamadanFast()
                        } label: {
                            Label("Bugünkü orucu tutamadım (kazaya ekle)", systemImage: "plus.circle")
                                .font(IlhamTypography.caption.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                        }
                    }
                }
            }
        }
    }

    private var progress: Double? {
        guard let start = status.start, status.target > start else { return nil }
        return min(1, max(0, now.timeIntervalSince(start) / status.target.timeIntervalSince(start)))
    }
}

private struct TimeChip: View {
    let title: String
    let time: String
    let isActive: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack {
                    Text(title).font(.body.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(time).font(.title3.weight(.semibold).monospacedDigit()).fixedSize()
                }
                .accessibilityRowText()
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 52)
            } else {
                VStack(spacing: 2) {
                    Text(title)
                        .font(.caption2.weight(.semibold))
                    Text(time)
                        .font(.title3.weight(.semibold).monospacedDigit())
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 52)
            }
        }
        .foregroundStyle(isActive ? IlhamColor.onAccent : .primary)
        .background(isActive ? IlhamColor.accent : IlhamColor.surfaceHighlight,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Ramazan yaklaşırken (tabloda Ramazan günleri varken) ana ekranda tek satır: imsakiyeye geçiş.
struct UpcomingRamadanRow: View {
    let imsakiye: [DayTimes]
    let isImsakiyeComplete: Bool
    let todayISO: String?
    var districtName = ""

    var body: some View {
        NavigationLink {
            ImsakiyeView(days: imsakiye, isComplete: isImsakiyeComplete, todayISO: todayISO, districtName: districtName)
        } label: {
            HStack {
                Label(title, systemImage: "moon.stars")
                    .font(IlhamTypography.caption.weight(.semibold))
                Spacer()
                Text("İmsakiye")
                    .font(IlhamTypography.caption)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(IlhamColor.accent)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var title: String {
        guard let first = imsakiye.first, let todayISO, let days = Self.daysBetween(todayISO, first.date), days > 0 else {
            return "Ramazan imsakiyesi"
        }
        return days == 1 ? "Ramazan yarın başlıyor" : "Ramazan'a \(days) gün"
    }

    static func daysBetween(_ from: String, _ to: String) -> Int? {
        let tz = TimeZone(secondsFromGMT: 0) ?? .current
        guard let start = PrayerSchedule.makeDate(day: from, time: "00:00", timeZone: tz),
              let end = PrayerSchedule.makeDate(day: to, time: "00:00", timeZone: tz) else { return nil }
        return Int((end.timeIntervalSince(start) / 86_400).rounded())
    }
}

/// Ramazan imsakiyesi: gün gün sahur (imsak) ve iftar (akşam) saatleri.
struct ImsakiyeView: View {
    let days: [DayTimes]
    let isComplete: Bool
    let todayISO: String?
    var districtName = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var timeColumn: CGFloat = 64

    var body: some View {
        List {
            if !isComplete {
                Section {
                    Label("Diyanet'in vakit tablosu geldikçe imsakiye tamamlanır.", systemImage: "info.circle")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
                .listRowBackground(IlhamColor.listRow)
            }
            Section {
                ForEach(days, id: \.date) { day in
                    ImsakiyeRow(day: day, isToday: day.date == todayISO)
                }
            } header: {
                if !dynamicTypeSize.isAccessibilitySize { // büyük yazıda satırlar kendi etiketini taşır
                    HStack {
                        Text("Gün")
                        Spacer()
                        Text("Sahur").frame(width: timeColumn, alignment: .trailing)
                        Text("İftar").frame(width: timeColumn, alignment: .trailing)
                    }
                }
            }
            .listRowBackground(IlhamColor.listRow)
        }
        .scrollContentBackground(.hidden)
        .ilhamScreenBackground()
        .navigationTitle("İmsakiye")
        .toolbar {
            if !days.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    // Görsel yalnızca paylaş menüsü açılınca çizilir.
                    ShareLink(
                        item: ImsakiyeShareImage(districtName: districtName, days: days),
                        message: Text(AppLinks.withShareFooter("\(districtName) Ramazan imsakiyesi (Diyanet takvimi)")),
                        preview: SharePreview("\(districtName) imsakiyesi", image: Image(systemName: "moon.stars"))
                    ) {
                        Label("Paylaş", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
    }
}

private struct ImsakiyeRow: View {
    let day: DayTimes
    let isToday: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Saat sütunu yazı boyutuyla büyür (sabit 64 pt büyük yazıda "05…" yapıyordu).
    @ScaledMetric(relativeTo: .body) private var timeColumn: CGFloat = 64

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    dayLabel
                    Text("Sahur \(day.imsak) · İftar \(day.aksam)")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack {
                    dayLabel
                    Spacer()
                    Text(day.imsak).frame(width: timeColumn, alignment: .trailing)
                    Text(day.aksam).frame(width: timeColumn, alignment: .trailing)
                }
            }
        }
        .font(.body.monospacedDigit().weight(isToday ? .bold : .regular))
        .foregroundStyle(isToday ? IlhamColor.accent : .primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ramazan'ın \(day.hijriDate?.day ?? 0). günü, \(Self.dateText(day))")
        .accessibilityValue("Sahur \(day.imsak), iftar \(day.aksam)\(isToday ? ", bugün" : "")")
    }

    private var dayLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(day.hijriDate?.day ?? 0). gün")
                .font(.body.weight(isToday ? .bold : .regular))
            Text(Self.dateText(day))
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
        }
    }

    static func dateText(_ day: DayTimes) -> String {
        guard let date = PrayerSchedule.makeDate(day: day.date, time: "12:00", timeZone: day.timeZone) else { return day.date }
        return date.formatted(Date.FormatStyle(locale: TimesSnapshot.locale, timeZone: day.timeZone)
            .day().month(.wide).weekday(.abbreviated))
    }
}
