import SwiftUI

/// "Görünüm": Sistem / Açık / Koyu.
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
        } header: {
            Text("Görünüm")
        } footer: {
            Text("Sistem seçiliyse iPhone'un açık/koyu ayarı izlenir.")
        }
    }

    private var themeBinding: Binding<AppTheme> {
        Binding(get: { model.theme }, set: { model.setTheme($0) })
    }
}
