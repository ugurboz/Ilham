import SwiftUI

/// "Görünüm": Sistem / Açık / Koyu, koyu temanın rengi (Lacivert / Antrasit) ve uygulama simgesi.
struct AppearanceSection: View {
    let model: AppModel

    var body: some View {
        Section {
            Picker("Tema", selection: themeBinding) {
                ForEach(AppTheme.allCases, id: \.self) { theme in
                    Text(theme.title).tag(theme)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if model.theme != .light {
                Picker("Koyu tema rengi", selection: paletteBinding) {
                    ForEach(DarkPalette.allCases, id: \.self) { palette in
                        Text(palette.title).tag(palette)
                    }
                }
            }
            NavigationLink {
                AppIconPicker(model: model)
            } label: {
                LabeledContent("Uygulama simgesi") {
                    HStack(spacing: 8) {
                        Text(model.appIcon.title)
                        AppIconThumbnail(choice: model.effectiveAppIcon, size: 28)
                    }
                }
            }
        } header: {
            Text("Görünüm")
        } footer: {
            Text("Sistem seçiliyse iPhone'un açık/koyu ayarı izlenir; koyu görünümde seçtiğiniz renk kullanılır.")
        }
    }

    private var paletteBinding: Binding<DarkPalette> {
        Binding(get: { model.darkPalette }, set: { model.setDarkPalette($0) })
    }

    private var themeBinding: Binding<AppTheme> {
        Binding(get: { model.theme }, set: { model.setTheme($0) })
    }
}

/// Simge seçimi: renkler uygulamanın temalarıyla aynıdır.
private struct AppIconPicker: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                ForEach(AppIconChoice.allCases, id: \.self) { choice in
                    Button {
                        model.setAppIcon(choice)
                    } label: {
                        HStack(spacing: 14) {
                            AppIconThumbnail(choice: choice.resolved(theme: model.theme, palette: model.darkPalette), size: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(choice.title).foregroundStyle(.primary)
                                if choice == .matchTheme {
                                    Text("Açık temada yeşil, koyu temada seçtiğiniz koyu renk")
                                        .font(IlhamTypography.caption)
                                        .foregroundStyle(IlhamColor.secondaryText)
                                }
                            }
                            Spacer()
                            if model.appIcon == choice {
                                Image(systemName: "checkmark").foregroundStyle(IlhamColor.accent)
                            }
                        }
                    }
                    .accessibilityAddTraits(model.appIcon == choice ? .isSelected : [])
                }
            } footer: {
                Text("Simge değişince iPhone kısa bir bilgi penceresi gösterir. Sistem temasında yeşil simge kalır; "
                    + "iPhone'un koyu ana ekran ayarına kendiliğinden uyar.")
            }
            .listRowBackground(IlhamColor.listRow)
        }
        .ilhamListBackground()
        .navigationTitle("Uygulama simgesi")
    }
}

struct AppIconThumbnail: View {
    let choice: AppIconChoice
    let size: CGFloat

    var body: some View {
        Image(choice.previewImageName, bundle: .main)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous).strokeBorder(.secondary.opacity(0.25)))
            .accessibilityHidden(true)
    }
}
