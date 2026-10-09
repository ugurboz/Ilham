import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

extension AppModel {
    /// Temayı uygular ve kaydeder; kök görünüm `preferredColorScheme` ile hemen yansıtır.
    public func setTheme(_ newTheme: AppTheme) {
        theme = newTheme
        saveAppearance()
    }

    public func setDarkPalette(_ palette: DarkPalette) {
        darkPalette = palette
        DarkPalette.current = palette // dinamik renkler ve widget'lar bunu okur
        saveAppearance()
        #if canImport(WidgetKit) && !os(macOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    private func saveAppearance() {
        try? repository.store.save(AppearanceState(theme: theme, darkPalette: darkPalette), to: AppearanceState.fileName)
    }
}
