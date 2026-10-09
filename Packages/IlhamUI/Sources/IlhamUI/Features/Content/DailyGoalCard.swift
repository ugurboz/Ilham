import ContentKit
import PrayerTimesKit
import SwiftUI

/// İçerik → Bugün sekmesinin üstündeki seri ve günlük hedef özeti. Kısa tutulur ki günün ayeti ve hadisi ilk
/// ekranda görünsün: okuma işaretleri içerik kartlarının "Okudum" düğmesinde, vakitler açılır bölümde.
struct DailyGoalCard: View {
    let goal: DailyGoalModel
    @State private var showsPrayers = false

    private var itemCount: Int { goal.today.items.count }
    private var totalItems: Int { DailyGoalState.Item.allCases.count }

    var body: some View {
        IlhamCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(goal.streak > 0 ? IlhamColor.accent : IlhamColor.secondaryText)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.streak > 0 ? "\(goal.streak) gündür devam ediyor" : "Bugün seriye başla")
                            .font(.system(.headline, design: .serif))
                        if !goal.today.isComplete {
                            Text("Günün ayetini ve hadisini okuyunca \(goal.streak > 0 ? "seri sürer" : "seri başlar").")
                                .font(IlhamTypography.caption)
                                .foregroundStyle(IlhamColor.secondaryText)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("\(itemCount)/\(totalItems)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .foregroundStyle(goal.today.isComplete ? IlhamColor.onAccent : .primary)
                        .background(goal.today.isComplete ? IlhamColor.accent : IlhamColor.surfaceHighlight, in: Capsule())
                        .accessibilityLabel("Bugünün hedefi \(itemCount) / \(totalItems)")
                }

                HStack {
                    ForEach(Array(goal.week.enumerated()), id: \.offset) { _, day in
                        WeekDayDot(date: day.date, isComplete: day.isComplete, isToday: day.isToday, isFuture: day.isFuture)
                            .frame(maxWidth: .infinity)
                    }
                }

                Button {
                    withAnimation(.snappy) { showsPrayers.toggle() }
                } label: {
                    HStack {
                        Text("Vakitler · \(goal.today.prayers.count)/5")
                            .font(IlhamTypography.caption)
                            .foregroundStyle(IlhamColor.secondaryText)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IlhamColor.secondaryText)
                            .rotationEffect(.degrees(showsPrayers ? 180 : 0))
                    }
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(showsPrayers ? "Açık" : "Kapalı")

                if showsPrayers {
                    HStack(spacing: 6) {
                        ForEach(Prayer.allCases.filter { $0 != .gunes }, id: \.self) { prayer in
                            PrayerChip(prayer: prayer, isDone: goal.isDone(prayer)) { goal.toggle(prayer) }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

private struct WeekDayDot: View {
    let date: Date
    let isComplete: Bool
    let isToday: Bool
    let isFuture: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(date.formatted(Date.FormatStyle(locale: TimesSnapshot.locale, timeZone: PrayerSchedule.turkeyTimeZone)
                .weekday(.abbreviated)))
                .font(.caption2)
                .foregroundStyle(IlhamColor.secondaryText)
            ZStack {
                Circle()
                    .fill(isComplete ? IlhamColor.accent : Color.clear)
                Circle()
                    .strokeBorder(isToday ? IlhamColor.accent : IlhamColor.secondaryText.opacity(isFuture ? 0.25 : 0.45),
                                  lineWidth: 1.5)
                if isComplete {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(IlhamColor.onAccent)
                }
            }
            .frame(width: 24, height: 24)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide)))
        .accessibilityValue(isComplete ? "Tamamlandı" : (isToday ? "Bugün" : ""))
    }
}

/// İçerik kartındaki "Okudum" düğmesi; günlük hedefi işaretler.
struct ReadMarkButton: View {
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(isDone ? "Okundu" : "Okudum", systemImage: isDone ? "checkmark.circle.fill" : "circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isDone ? IlhamColor.accent : IlhamColor.secondaryText)
                .contentTransition(.symbolEffect(.replace))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Okudum")
        .accessibilityAddTraits(isDone ? .isSelected : [])
        .sensoryFeedback(.success, trigger: isDone) { _, new in new }
    }
}

extension DailyGoalModel {
    /// Günün kartı bu içerikse "Okudum" düğmesi için durum ve işlem.
    func readMark(for kind: ContentKind) -> ContentCard.ReadMark {
        let item: DailyGoalState.Item = kind == .verse ? .verse : .hadith
        return .init(isDone: isDone(item)) { [self] in toggle(item) }
    }
}

struct PrayerChip: View {
    /// Kılınan namazın adı: imsak vaktinde kılınan namaz "Sabah"tır.
    static func title(for prayer: Prayer) -> String { prayer == .imsak ? "Sabah" : prayer.displayName }

    let prayer: Prayer
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(Self.title(for: prayer))
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 36)
                .foregroundStyle(isDone ? IlhamColor.onAccent : .primary)
                .background(isDone ? IlhamColor.accent : IlhamColor.surfaceHighlight,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Self.title(for: prayer)) namazı kılındı")
        .accessibilityAddTraits(isDone ? .isSelected : [])
    }
}
