@testable import IlhamUI
import SwiftUI
import Testing

@MainActor
struct AppearanceTests {
    @Test func defaultsToSystem() {
        #expect(makeModel().theme == .system)
    }

    @Test func themeIsPersisted() {
        let store = makeStore()
        makeModel(store: store).setTheme(.dark)
        #expect(makeModel(store: store).theme == .dark)
    }

    @Test func colorSchemeMapping() {
        #expect(AppTheme.system.colorScheme == nil)
        #expect(AppTheme.light.colorScheme == .light)
        #expect(AppTheme.dark.colorScheme == .dark)
    }
}
