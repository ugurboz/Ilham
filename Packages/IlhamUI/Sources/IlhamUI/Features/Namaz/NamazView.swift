import PrayerTimesKit
import SwiftUI

/// "Namaz" sekmesi: bugünün namazları, kaza takibi, namaz öğren ve araçlar (tesbihat, zikirmatik, kıble).
struct NamazView: View {
    enum Tool: String, Hashable {
        case kaza, ogren, tesbihat, zikirmatik, kible, esma
    }

    let model: AppModel
    @State private var path = Self.initialPath

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    TimelineView(.everyMinute) { context in
                        TodayPrayersCard(goal: model.dailyGoal, day: todayTimes(at: context.date))
                    }
                    NavigationLink(value: Tool.kaza) {
                        KazaSummaryCard(kaza: model.kaza)
                    }
                    .buttonStyle(.plain)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        NavigationLink(value: Tool.tesbihat) {
                            ToolTile(title: "Tesbihat", subtitle: "Namaz sonrası 33'ler", systemImage: "circle.grid.cross")
                        }
                        NavigationLink(value: Tool.zikirmatik) {
                            ToolTile(title: "Zikirmatik", subtitle: "Hedefli sayaç", systemImage: "circle.dotted")
                        }
                        NavigationLink(value: Tool.kible) {
                            ToolTile(title: "Kıble", subtitle: "Pusula", systemImage: "location.north.circle")
                        }
                        NavigationLink(value: Tool.ogren) {
                            ToolTile(title: "Namaz öğren", subtitle: "Abdest, adım adım namaz", systemImage: "figure.stand")
                        }
                        NavigationLink(value: Tool.esma) {
                            ToolTile(title: "Esmâ-i Hüsnâ", subtitle: "Allah'ın 99 ismi", systemImage: "sparkles")
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding()
            }
            .ilhamScreenBackground()
            .navigationTitle("Namaz")
            .navigationDestination(for: Tool.self) { tool in
                switch tool {
                case .kaza: KazaView(model: model.kaza)
                case .ogren: NamazOgrenView()
                case .tesbihat: TesbihatView().keepsScreenAwake()
                case .zikirmatik: ZikirmatikView(model: model.zikirmatik).keepsScreenAwake()
                case .kible: QiblaView()
                case .esma: EsmaulHusnaView()
                }
            }
        }
    }

    /// Ekran görüntüsü/test için: `-IlhamNamazTool kible` başlatma argümanı (yalnızca DEBUG).
    static var initialPath: [Tool] {
        #if DEBUG
        if let raw = UserDefaults.standard.string(forKey: "IlhamNamazTool"), let tool = Tool(rawValue: raw) { return [tool] }
        #endif
        return []
    }

    private func todayTimes(at date: Date) -> DayTimes? {
        if case let .ready(_, schedule, _) = model.displayState {
            return schedule.dayTimes(at: date)
        }
        return nil
    }
}

/// Bugün kılınan farz namazları işaretleme kartı (seri kartındaki işaretlerle aynı kayıt).
private struct TodayPrayersCard: View {
    let goal: DailyGoalModel
    let day: DayTimes?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let prayers = Prayer.allCases.filter { $0 != .gunes }

    var body: some View {
        IlhamCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Bugünün namazları")
                        .font(.system(.headline, design: .serif))
                    Spacer()
                    Text("\(goal.today.prayers.count)/5")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(IlhamColor.accent)
                }
                AdaptiveChipStack {
                    ForEach(Self.prayers, id: \.self) { prayer in
                        if dynamicTypeSize.isAccessibilitySize {
                            // Büyük yazıda tek satır: "✓ Öğle ……… 12:58"
                            PrayerChip(prayer: prayer, isDone: goal.isDone(prayer), time: day?.time(for: prayer)) {
                                goal.toggle(prayer)
                            }
                        } else {
                            VStack(spacing: 4) {
                                PrayerChip(prayer: prayer, isDone: goal.isDone(prayer)) { goal.toggle(prayer) }
                                if let time = day?.time(for: prayer) {
                                    Text(time)
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(IlhamColor.secondaryText)
                                }
                            }
                        }
                    }
                }
                Text("Kıldığınız vakte dokunun. Bu kayıt yalnızca sizin içindir.")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
            }
        }
    }
}

private struct KazaSummaryCard: View {
    let kaza: KazaModel

    var body: some View {
        IlhamCard(padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Kaza namazları")
                        .font(.system(.headline, design: .serif))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IlhamColor.secondaryText)
                }
                if kaza.state.isSetUp {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(kaza.totalRemaining.formatted(.number.locale(Locale(identifier: "tr_TR"))))
                            .font(IlhamTypography.hero(size: 30))
                            .foregroundStyle(.primary)
                        Text("vakit kaldı")
                            .font(.subheadline)
                            .foregroundStyle(IlhamColor.secondaryText)
                    }
                    Text("Bugün \(kaza.todayTotal) kaza kıldınız")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(kaza.todayTotal > 0 ? IlhamColor.accent : IlhamColor.secondaryText)
                } else {
                    Text("Kılamadığınız namaz ve oruçları hesaplayın, kıldıkça düşün.")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
            }
        }
    }
}

private struct ToolTile: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        IlhamCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(IlhamColor.accent)
                    .frame(height: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
        }
    }
}

#Preview("Namaz") {
    NamazView(model: PreviewSupport.makeModel())
}
