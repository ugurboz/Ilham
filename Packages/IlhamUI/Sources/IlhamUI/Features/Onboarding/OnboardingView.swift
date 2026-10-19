import SwiftUI

/// İlk açılış tanıtımı: önce konumdan ilçe (veya şimdilik İstanbul), ardından ana ekrana widget ekleme önerisi.
struct OnboardingView: View {
    private enum Step {
        case location, widget
    }

    let model: AppModel
    @State private var step = Step.location

    var body: some View {
        ScrollView {
            Group {
                switch step {
                case .location: locationStep
                case .widget: widgetStep
                }
            }
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .ilhamScreenBackground()
        .tint(IlhamColor.accent) // tam ekran sunum sekme görünümünün tint'ini devralmaz
        .interactiveDismissDisabled()
    }

    private func showWidgetStep() {
        withAnimation(.easeInOut) { step = .widget }
    }

    private var widgetStep: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(.largeTitle))
                    .foregroundStyle(IlhamColor.accent)
                    .accessibilityHidden(true)
                Text("Vakitler ana ekranınızda")
                    .font(IlhamTypography.screenTitle)
                Text("Widget ekleyin; uygulamayı açmadan sıradaki vakti ve kalan süreyi görün.")
                    .font(IlhamTypography.body)
                    .foregroundStyle(IlhamColor.secondaryText)
            }

            WidgetGuideContent(model: model)

            VStack(spacing: 12) {
                Button {
                    Task { await model.completeOnboarding() }
                } label: {
                    Text("Başla")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(IlhamProminentButtonStyle(isLarge: true))

                Text("Bu rehbere Ayarlar'dan tekrar ulaşabilirsiniz.")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
        }
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
    }

    private var locationStep: some View {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(.largeTitle))
                        .imageScale(.large)
                        .foregroundStyle(IlhamColor.accent)
                        .accessibilityHidden(true)
                    Text("İlham'a hoş geldiniz")
                        .font(IlhamTypography.screenTitle)
                    Text("Ezan vakitlerini bulunduğunuz ilçeye göre gösterelim.")
                        .font(IlhamTypography.body)
                        .foregroundStyle(IlhamColor.secondaryText)
                }

                VStack(alignment: .leading, spacing: 16) {
                    FeatureRow(
                        symbol: "location.circle",
                        title: "Konum bir kez kullanılır",
                        text: "Yalnızca ilçenizi bulmak için; saklanmaz ve sunucuya gönderilmez."
                    )
                    FeatureRow(
                        symbol: "wifi.slash",
                        title: "İnternetsiz çalışır",
                        text: "Vakitler cihazınıza kaydedilir; bağlantı olmadan da görünür."
                    )
                    FeatureRow(
                        symbol: "bell",
                        title: "Vakit bildirimleri",
                        text: "İsterseniz vakit girdiğinde haber veririz. Ayarlar'dan değiştirebilirsiniz."
                    )
                }

                VStack(spacing: 12) {
                    LocationButton(model: model, prominent: true, onSuccess: showWidgetStep)
                    Button(action: showWidgetStep) {
                        Text("Şimdilik İstanbul")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(model.locationState.isInProgress)

                    Text("İlçenizi daha sonra Ayarlar'dan değiştirebilirsiniz.")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
            }
    }
}

private struct FeatureRow: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(IlhamColor.accent)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(IlhamTypography.bodyEmphasis)
                Text(text).font(IlhamTypography.caption).foregroundStyle(IlhamColor.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Tanıtım") {
    OnboardingView(model: PreviewSupport.makeModel(onboardingCompleted: false))
}
