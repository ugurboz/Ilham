import IlhamUI
import SwiftUI

/// Uygulamanın kök görünümü. Ekranlar `IlhamUI` paketindedir; app target yalnızca bağlar.
struct RootView: View {
    let model: AppModel

    var body: some View {
        AppRootView(model: model)
    }
}
