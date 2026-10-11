import Foundation
@testable import IlhamUI
import Testing

@MainActor
final class FakeIconSetter: AppIconSetting {
    var currentAlternateIconName: String?
    var calls: [String?] = []

    func setAlternateIconName(_ name: String?) {
        calls.append(name)
        currentAlternateIconName = name
    }
}

@MainActor
struct AppIconTests {
    @Test func matchThemeFollowsThemeAndPalette() {
        #expect(AppIconChoice.matchTheme.resolved(theme: .light, palette: .navy) == .standard)
        #expect(AppIconChoice.matchTheme.resolved(theme: .system, palette: .charcoal) == .standard)
        #expect(AppIconChoice.matchTheme.resolved(theme: .dark, palette: .navy) == .navy)
        #expect(AppIconChoice.matchTheme.resolved(theme: .dark, palette: .charcoal) == .charcoal)
        #expect(AppIconChoice.navy.resolved(theme: .light, palette: .charcoal) == .navy)
    }

    @Test func changesIconOnlyWhenNeededAndPersists() {
        let store = makeStore()
        let model = makeModel(store: store)
        let setter = FakeIconSetter()
        model.iconSetter = setter
        model.setTheme(.dark)
        #expect(setter.calls.isEmpty) // varsayılan ana simge: tema değişince dokunulmaz
        model.setAppIcon(.matchTheme)
        #expect(setter.calls == ["AppIcon-Navy"])
        model.setDarkPalette(.charcoal)
        model.setDarkPalette(.charcoal)
        #expect(setter.calls == ["AppIcon-Navy", "AppIcon-Charcoal"]) // aynı simge için ikinci çağrı yok
        model.setTheme(.light)
        #expect(setter.calls.last == .some(nil))
        let reloaded = makeModel(store: store)
        #expect(reloaded.appIcon == .matchTheme && reloaded.theme == .light && reloaded.darkPalette == .charcoal)
    }

    @Test func oldAppearanceFilesKeepStandardIcon() throws {
        let state = try JSONDecoder().decode(AppearanceState.self, from: Data(#"{"theme":"dark","darkPalette":"charcoal"}"#.utf8))
        #expect(state.icon == .standard)
    }
}
