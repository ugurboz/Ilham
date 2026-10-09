import SwiftUI

/// "Görünüm": Sistem / Açık / Koyu ve koyu temanın rengi (Lacivert / Antrasit).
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
