import Foundation

extension AppModel {
    /// Temayı uygular ve kaydeder; kök görünüm `preferredColorScheme` ile hemen yansıtır.
    public func setTheme(_ newTheme: AppTheme) {
        theme = newTheme
        try? repository.store.save(AppearanceState(theme: newTheme), to: AppearanceState.fileName)
    }
}
