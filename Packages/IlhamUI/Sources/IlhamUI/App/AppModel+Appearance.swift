import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Ana ekran simgesini değiştiren ince katman.
@MainActor
protocol AppIconSetting {
    var currentAlternateIconName: String? { get }
    func setAlternateIconName(_ name: String?)
}

@MainActor
struct SystemAppIconSetter: AppIconSetting {
    var currentAlternateIconName: String? {
        #if os(iOS)
        UIApplication.shared.alternateIconName
        #else
        nil
        #endif
    }

    func setAlternateIconName(_ name: String?) {
        #if os(iOS)
        guard UIApplication.shared.supportsAlternateIcons else { return }
        UIApplication.shared.setAlternateIconName(name) { _ in }
        #endif
    }
}

extension AppModel {
    /// Temayı uygular ve kaydeder; kök görünüm `preferredColorScheme` ile hemen yansıtır.
    public func setTheme(_ newTheme: AppTheme) {
        theme = newTheme
        saveAppearance()
        applyAppIcon()
    }

    public func setDarkPalette(_ palette: DarkPalette) {
        darkPalette = palette
        DarkPalette.current = palette // dinamik renkler ve widget'lar bunu okur
        saveAppearance()
        applyAppIcon()
        #if canImport(WidgetKit) && !os(macOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    public func setAppIcon(_ choice: AppIconChoice) {
        appIcon = choice
        saveAppearance()
        applyAppIcon()
    }

    /// Şu an ana ekranda olması gereken simge.
    public var effectiveAppIcon: AppIconChoice { appIcon.resolved(theme: theme, palette: darkPalette) }

    /// Simge zaten doğruysa sistem çağrılmaz (iOS her değişimde kullanıcıya bir uyarı gösterir).
    func applyAppIcon() {
        let target = effectiveAppIcon.alternateIconName
        guard iconSetter.currentAlternateIconName != target else { return }
        iconSetter.setAlternateIconName(target)
    }

    private func saveAppearance() {
        repository.store.saveReporting(AppearanceState(theme: theme, darkPalette: darkPalette, icon: appIcon),
                                   to: AppearanceState.fileName)
    }
}
