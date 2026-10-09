import PrayerTimesKit
import SwiftUI

/// İçerik → Bugün sekmesinin üstündeki seri ve günlük hedef kartı.
struct DailyGoalCard: View {
    let goal: DailyGoalModel

    var body: some View {
        IlhamCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(IlhamColor.accent)
                        .accessibilityHidden(true)
                    Text(goal.streak > 0 ? "\(goal.streak) gündür devam ediyor" : "Bugün seriye başla")
                        .font(.system(.title3, design: .serif).weight(.semibold))
                }

                HStack {
                    ForEach(Array(goal.week.enumerated()), id: \.offset) { _, day in
                        WeekDayDot(date: day.date, isComplete: day.isComplete, isToday: day.isToday, isFuture: day.isFuture)
                            .frame(maxWidth: .infinity)
                    }
                }

                Divider()

                OverlineText("Bugünün hedefi · \(goal.today.items.count)/\(DailyGoalState.Item.allCases.count)")
                GoalRow(title: "Günün ayetini okudum", isDone: goal.isDone(.verse)) { goal.toggle(.verse) }
                GoalRow(title: "Günün hadisini okudum", isDone: goal.isDone(.hadith)) { goal.toggle(.hadith) }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Vakitler · \(goal.today.prayers.count)/5")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                    HStack(spacing: 6) {
                        ForEach(Prayer.allCases.filter { $0 != .gunes }, id: \.self) { prayer in
                            PrayerChip(prayer: prayer, isDone: goal.isDone(prayer)) { goal.toggle(prayer) }
                        }
                    }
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
        VStack(spacing: 6) {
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
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IlhamColor.onAccent)
                }
            }
            .frame(width: 30, height: 30)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide)))
        .accessibilityValue(isComplete ? "Tamamlandı" : (isToday ? "Bugün" : ""))
    }
}

private struct GoalRow: View {
    let title: String
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isDone ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isDone ? IlhamColor.accent : IlhamColor.secondaryText)
                    .contentTransition(.symbolEffect(.replace))
                Text(title)
                    .foregroundStyle(.primary)
                Spacer()
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isDone ? .isSelected : [])
        .sensoryFeedback(.success, trigger: isDone) { _, new in new }
    }
}

private struct PrayerChip: View {
    let prayer: Prayer
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(prayer.displayName)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 36)
                .foregroundStyle(isDone ? IlhamColor.onAccent : .primary)
                .background(isDone ? IlhamColor.accent : IlhamColor.surfaceHighlight,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(prayer.displayName) kılındı")
        .accessibilityAddTraits(isDone ? .isSelected : [])
    }
}
