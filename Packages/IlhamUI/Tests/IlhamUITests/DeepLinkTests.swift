import CoreKit
@testable import IlhamUI
import Testing

struct DeepLinkTests {
    @Test func everyDestinationHasItsOwnTab() {
        let tabs = AppDestination.allCases.map(AppRootView.Tab.init)
        #expect(Set(tabs).count == AppDestination.allCases.count)
        #expect(AppRootView.Tab(.content) == .content)
    }
}
