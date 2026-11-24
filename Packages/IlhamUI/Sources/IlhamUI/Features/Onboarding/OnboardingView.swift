import SwiftUI

/// İlk açılış tanıtımı: konumdan ilçe veya şimdilik İstanbul.
struct OnboardingView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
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
                        title: "Konum cihazınızda kalır",
                        text: "Yalnızca ilçenizi bulmak için kullanılır; saklanmaz, sunucuya gönderilmez. "
                            + "Başka bir ilçeye gittiğinizde vakitler kendiliğinden güncellenir."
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
                    LocationButton(model: model, prominent: true) {
                        Task { await model.completeOnboarding() }
                    }
                    Button {
                        Task { await model.completeOnboarding() }
                    } label: {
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
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .ilhamScreenBackground()
        .tint(IlhamColor.accent) // tam ekran sunum sekme görünümünün tint'ini devralmaz
        .interactiveDismissDisabled()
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
