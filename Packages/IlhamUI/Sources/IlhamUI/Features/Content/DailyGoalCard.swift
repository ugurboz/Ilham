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
                        WeekDayDot(date: day.date, timeZone: goal.timeZone, isComplete: day.isComplete, isToday: day.isToday,
                                   isFuture: day.isFuture)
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
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(showsPrayers ? "Açık" : "Kapalı")

                if showsPrayers {
                    AdaptiveChipStack {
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
    let timeZone: TimeZone
    let isComplete: Bool
    let isToday: Bool
    let isFuture: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(date.formatted(Date.FormatStyle(locale: TimesSnapshot.locale, timeZone: timeZone)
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
    /// Büyük yazıda satırın sağında gösterilen vakit (yalnızca erişilebilirlik boyutlarında).
    var time: String?
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(prayer: Prayer, isDone: Bool, time: String? = nil, action: @escaping () -> Void) {
        self.prayer = prayer
        self.isDone = isDone
        self.time = time
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    HStack(spacing: 10) {
                        Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                            .accessibilityHidden(true)
                        Text(Self.title(for: prayer))
                        Spacer(minLength: 8)
                        if let time { Text(time).monospacedDigit().fixedSize() }
                    }
                    .font(.body.weight(.semibold))
                    .accessibilityRowText()
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 44)
                } else {
                    // Kılındı durumu yalnızca renkle değil işaretle de anlaşılsın (renk ayırt etmeyen kullanıcı).
                    HStack(spacing: 3) {
                        if isDone {
                            Image(systemName: "checkmark").font(.caption2.weight(.bold)).accessibilityHidden(true)
                        }
                        Text(Self.title(for: prayer))
                    }
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .foregroundStyle(isDone ? IlhamColor.onAccent : .primary)
            .background(isDone ? IlhamColor.accent : IlhamColor.surfaceHighlight,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                if !isDone {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(IlhamColor.accent.opacity(0.35), lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Self.title(for: prayer)) namazı")
        .accessibilityValue(isDone ? "kılındı" : "kılınmadı")
        .accessibilityHint(isDone ? "Kaydı kaldırmak için dokunun" : "Kıldım olarak işaretlemek için dokunun")
        .accessibilityAddTraits(isDone ? .isSelected : [])
    }
}
