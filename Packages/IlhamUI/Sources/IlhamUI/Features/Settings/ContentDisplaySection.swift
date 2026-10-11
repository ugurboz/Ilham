import ContentKit
import SwiftUI

/// "Ana ekranda ve widget'ta gösterilecek içerik": günlük seçim veya favorilerden.
struct ContentDisplaySection: View {
    let model: AppModel

    var body: some View {
        Section {
            Picker("Gösterilecek içerik", selection: sourceBinding) {
                ForEach(ContentDisplayPreference.Source.allCases, id: \.self) { source in
                    Text(source.title).tag(source)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            Text("Ana ekranda ve widget'ta gösterilecek içerik")
        } footer: {
            Text("\"Favorilerimden\" seçiliyken her gün favorilerinizden biri gösterilir; widget'lar bir gün ayet, bir gün "
                + "hadis gösterir ve favorilerinizden seçer. Favoriniz yoksa günün içeriği gösterilir.")
        }
    }

    private var sourceBinding: Binding<ContentDisplayPreference.Source> {
        Binding(
            get: { model.contentDisplayPreference.source },
            set: { model.setContentDisplaySource($0) }
        )
    }
}
