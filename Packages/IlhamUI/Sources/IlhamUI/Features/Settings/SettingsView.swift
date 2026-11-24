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
                    contactSection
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
            NavigationLink("Kaynaklar ve lisanslar") { SourcesView() }
            if let url = URL(string: "https://apps.apple.com/app/id6821627022?action=write-review") {
                Link(destination: url) { Label("İlham'ı değerlendirin", systemImage: "star") }
            }
            if let url = URL(string: "https://ugurboz.github.io/Ilham/privacy.html") {
                Link("Gizlilik politikası", destination: url)
            }
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                LabeledContent("Sürüm", value: version)
            }
        }
    }

    private var contactSection: some View {
        Section {
            contact(name: "Uğur Boz", email: "iletisim.ugurboz@gmail.com")
            contact(name: "Ufuk Rahman Gülten", email: "ufukrahmangulten@gmail.com")
        } header: {
            Text("İletişim ve destek")
        } footer: {
            Text("Soru, öneri ve hata bildirimleri için bize e-posta gönderebilirsiniz.")
        }
    }

    @ViewBuilder
    private func contact(name: String, email: String) -> some View {
        if let url = URL(string: "mailto:\(email)") {
            Link(destination: url) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).foregroundStyle(.primary)
                    Text(email).font(IlhamTypography.caption)
                }
            }
            .accessibilityLabel("\(name), e-posta gönder: \(email)")
        }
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
