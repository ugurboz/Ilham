import PrayerTimesKit
import SwiftUI

/// Hicri takvim: miladi ay ızgarasında her günün Diyanet hicri tarihi ve dini günler. Yalnızca vakit tablosunun kapsadığı
/// aylar gösterilir; tablo dışındaki günlerin hicri tarihi tahmin edilmez (Diyanet ilanıyla ±1 gün fark olabilir).
struct HijriCalendarView: View {
    let months: [HijriCalendarMonth]
    let todayISO: String?
    @State private var index: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(months: [HijriCalendarMonth], todayISO: String?) {
        self.months = months
        self.todayISO = todayISO
        let current = todayISO.map { String($0.prefix(7)) }
        _index = State(initialValue: months.firstIndex { $0.id == current } ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if months.indices.contains(index) {
                    let month = months[index]
                    VStack(alignment: .leading, spacing: 16) {
                        header(month)
                        if dynamicTypeSize.isAccessibilitySize {
                            dayList(month)
                        } else {
                            grid(month)
                        }
                        specialDays(month)
                        Text("Hicri tarihler Diyanet İşleri Başkanlığı takviminden alınır; vakit tablosunun dışındaki "
                            + "günlerde gösterilmez.")
                            .font(IlhamTypography.caption)
                            .foregroundStyle(IlhamColor.secondaryText)
                    }
                    .padding()
                } else {
                    ContentUnavailableView("Takvim yok", systemImage: "calendar",
                                           description: Text("Vakitler yüklenince hicri takvim burada görünür."))
                        .padding(.top, 80)
                }
            }
            .ilhamScreenBackground()
            .navigationTitle("Hicri Takvim")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
    }

    private func header(_ month: HijriCalendarMonth) -> some View {
        HStack {
            pageButton(systemImage: "chevron.left", label: "Önceki ay", target: index - 1)
            Spacer()
            VStack(spacing: 2) {
                Text(month.title)
                    .font(IlhamTypography.sectionTitle)
                if let hijri = month.hijriTitle {
                    Text(hijri)
                        .font(IlhamTypography.caption.weight(.semibold))
                        .foregroundStyle(IlhamColor.accent)
                }
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            pageButton(systemImage: "chevron.right", label: "Sonraki ay", target: index + 1)
        }
    }

    private func pageButton(systemImage: String, label: String, target: Int) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { index = target }
        } label: {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .disabled(!months.indices.contains(target))
        .accessibilityLabel(label)
    }

    private static let weekdays = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]

    private func grid(_ month: HijriCalendarMonth) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Self.weekdays, id: \.self) { name in
                Text(name)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(IlhamColor.secondaryText)
                    .accessibilityHidden(true)
            }
            ForEach(0..<month.leadingBlanks, id: \.self) { _ in
                Color.clear.frame(height: 1).accessibilityHidden(true)
            }
            ForEach(month.days) { day in
                DayCell(day: day, isToday: day.date == todayISO)
            }
        }
    }

    private func dayList(_ month: HijriCalendarMonth) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(month.days.filter { $0.hijri != nil }) { day in
                VStack(alignment: .leading, spacing: 2) {
                    Text(ReligiousDayCard.dateText(day.date) ?? day.date)
                        .font(IlhamTypography.bodyEmphasis)
                    if let hijri = day.hijri {
                        Text(hijri.formatted)
                            .foregroundStyle(IlhamColor.accent)
                    }
                    ForEach(day.religiousDays, id: \.self) { Text($0.title).font(IlhamTypography.caption) }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private func specialDays(_ month: HijriCalendarMonth) -> some View {
        let special = month.days.filter { !$0.religiousDays.isEmpty }
        if !special.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Bu ayın özel günleri")
                    .font(IlhamTypography.cardTitle)
                ForEach(special) { day in
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: "moon.stars.fill")
                            .foregroundStyle(IlhamColor.accent)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(day.religiousDays.map(\.title).joined(separator: " · "))
                                .font(IlhamTypography.body)
                            Text(ReligiousDayCard.dateText(day.date) ?? day.date)
                                .font(IlhamTypography.caption)
                                .foregroundStyle(IlhamColor.secondaryText)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(IlhamColor.listRow, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

private struct DayCell: View {
    let day: HijriCalendarMonth.Day
    let isToday: Bool

    var body: some View {
        let isSpecial = !day.religiousDays.isEmpty
        VStack(spacing: 2) {
            Text("\(day.dayOfMonth)")
                .font(.callout.monospacedDigit().weight(isToday ? .bold : .regular))
            Text(day.hijri.map { "\($0.day)" } ?? " ")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(isSpecial ? IlhamColor.accent : IlhamColor.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .background {
            RoundedRectangle(cornerRadius: 10)
                .fill(isSpecial ? IlhamColor.accent.opacity(0.14) : IlhamColor.listRow)
        }
        .overlay {
            if isToday {
                RoundedRectangle(cornerRadius: 10).strokeBorder(IlhamColor.accent, lineWidth: 2)
            }
        }
        .opacity(day.hijri == nil ? 0.45 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [ReligiousDayCard.dateText(day.date) ?? day.date]
        if let hijri = day.hijri { parts.append(hijri.formatted) }
        parts += day.religiousDays.map(\.title)
        if isToday { parts.insert("Bugün", at: 0) }
        return parts.joined(separator: ", ")
    }
}
