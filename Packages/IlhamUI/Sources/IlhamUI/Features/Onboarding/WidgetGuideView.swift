import PrayerTimesKit
import SwiftUI

/// Ana ekrana widget ekleme rehberi: canlı önizleme + adımlar. iOS widget'ı uygulama içinden eklemeye izin vermediği için
/// kullanıcıya yol gösterilir. Hem ilk açılışta hem Ayarlar'da kullanılır.
struct WidgetGuideContent: View {
    let model: AppModel

    static let steps: [(title: String, text: String)] = [
        ("Ana ekranda basılı tutun", "Boş bir yere, simgeler oynamaya başlayana kadar basılı tutun."),
        ("Düzenle › Widget Ekle", "Sol üstteki Düzenle'ye, ardından Widget Ekle'ye dokunun."),
        ("İlham'ı arayın", "Sonraki Vakit, Günün Vakitleri veya Günün Ayeti'ni seçip ekleyin."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            TimelineView(.everyMinute) { context in
                WidgetPreview(model: model, now: context.date)
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 14) {
                        Text("\(index + 1)")
                            .font(IlhamTypography.bodyEmphasis.monospacedDigit())
                            .foregroundStyle(IlhamColor.onAccent)
                            .frame(width: 30, height: 30)
                            .background(IlhamColor.accent, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(step.title)
                                .font(IlhamTypography.bodyEmphasis)
                            Text(step.text)
                                .font(IlhamTypography.caption)
                                .foregroundStyle(IlhamColor.secondaryText)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Adım \(index + 1): \(step.title). \(step.text)")
                }
            }

            Label("Kilit ekranına da ekleyebilirsiniz: kilit ekranında basılı tutun, Özelleştir'e dokunun.",
                  systemImage: "lock")
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
        }
    }
}

/// "Sonraki Vakit" küçük widget'ının görünüşü, kullanıcının kendi ilçesinin verisiyle.
/// Widget target'ı ayrı olduğundan görünüm burada sadeleştirilmiş olarak çizilir; yalnızca tanıtım içindir.
private struct WidgetPreview: View {
    let model: AppModel
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(model.districtName, systemImage: "location.fill")
                .font(.caption2)
                .foregroundStyle(IlhamColor.secondaryText)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let next {
                Text(next.prayer.displayName)
                    .font(.headline)
                    .foregroundStyle(IlhamColor.accent)
                Text(timerInterval: now...max(now, next.date), countsDown: true)
                    .font(.system(.title, design: .serif, weight: .semibold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(next.ezanCaption)
                    .font(.caption2)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .lineLimit(1)
            } else {
                Text("Sonraki Vakit")
                    .font(.headline)
                    .foregroundStyle(IlhamColor.accent)
            }
        }
        .padding(16)
        .frame(width: 164, height: 164, alignment: .leading)
        .background(IlhamColor.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sonraki Vakit widget'ı önizlemesi")
    }

    private var next: PrayerMoment? {
        guard case let .ready(_, schedule, _) = model.displayState else { return nil }
        return schedule.next(after: now)
    }
}

/// Ayarlar'dan açılan rehber.
struct WidgetGuideView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            WidgetGuideContent(model: model)
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
        }
        .ilhamScreenBackground()
        .navigationTitle("Widget ekleme")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

#Preview("Widget rehberi") {
    NavigationStack {
        WidgetGuideView(model: PreviewSupport.makeModel())
    }
}
