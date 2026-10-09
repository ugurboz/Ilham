import PrayerTimesKit
import SwiftUI

/// Ayarlar: ilçe, konum, içerik, bildirimler, hakkında.
struct SettingsView: View {
    let model: AppModel
    @State private var isPickerPresented = false

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    locationSection
                    AppearanceSection(model: model)
                    ContentDisplaySection(model: model)
                    NotificationSettingsSection(model: model)
                    aboutSection
                }
                .listRowBackground(IlhamColor.listRow)
            }
            .ilhamListBackground()
            .navigationTitle("Ayarlar")
            .sheet(isPresented: $isPickerPresented) {
                DistrictPickerView(model: model)
            }
        }
    }

    private var locationSection: some View {
        Section {
            Button {
                isPickerPresented = true
            } label: {
                LabeledContent("İlçe") {
                    Text([model.districtName, model.cityName].compactMap { $0 }.joined(separator: ", "))
                }
            }
            .foregroundStyle(.primary)
            .accessibilityHint("İlçeyi değiştirmek için dokunun")

            LocationButton(model: model)
        } header: {
            Text("Konum")
        } footer: {
            Text(model.selection.origin == .location
                ? "İlçe konumunuza göre seçildi; uygulamayı her açtığınızda konumunuz kontrol edilir, başka bir yerdeyseniz "
                    + "ilçe kendiliğinden değişir. Listeden ilçe seçerseniz otomatik değişim durur. Konum saklanmaz ve "
                    + "sunucuya gönderilmez."
                : "Konumunuz yalnızca ilçenizi bulmak için kullanılır; saklanmaz ve sunucuya gönderilmez.")
        }
    }

    private var aboutSection: some View {
        Section("Hakkında") {
            Text(LegalFooter.text)
            Text("Vakitler Diyanet takvimi ile iki ayrı kaynaktan karşılaştırılarak doğrulanır ve cihazda saklanır; "
                + "internet olmadan da çalışır.")
            Text("Kur'an Arapça metni: Tanzil Project (tanzil.net), değiştirilmeden ve atıf ile kullanılmıştır.")
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                LabeledContent("Sürüm", value: version)
            }
        }
        .font(IlhamTypography.caption)
        .foregroundStyle(IlhamColor.secondaryText)
    }
}

/// "Konumumu kullan" düğmesi ve sonucu. Ayarlar ve tanıtım ekranı ortak kullanır.
struct LocationButton: View {
    let model: AppModel
    var prominent = false
    var onSuccess: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                Task {
                    if await model.useCurrentLocation() { onSuccess() }
                }
            } label: {
                HStack {
                    Label("Konumumu kullan", systemImage: "location.fill")
                    if model.locationState.isInProgress {
                        Spacer()
                        ProgressView()
                    }
                }
                .frame(maxWidth: prominent ? .infinity : nil)
            }
            .disabled(model.locationState.isInProgress)
            .modifier(ProminentButton(isProminent: prominent))

            statusText
        }
    }

    @ViewBuilder
    private var statusText: some View {
        switch model.locationState {
        case let .succeeded(name):
            Text("\(name) seçildi.")
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
        case let .failed(failure):
            VStack(alignment: .leading, spacing: 4) {
                Text(failure.message)
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.warning)
                if failure == .permissionDenied, let url = SystemSettings.url {
                    Link("Ayarlar'da konum iznini aç", destination: url)
                        .font(IlhamTypography.caption)
                }
            }
        case .idle, .inProgress:
            EmptyView()
        }
    }
}

private struct ProminentButton: ViewModifier {
    let isProminent: Bool

    func body(content: Content) -> some View {
        if isProminent {
            content.buttonStyle(IlhamProminentButtonStyle(isLarge: true))
        } else {
            content
        }
    }
}

#Preview("Ayarlar") {
    let model = PreviewSupport.makeModel()
    return SettingsView(model: model)
        .task { await model.start() }
}
