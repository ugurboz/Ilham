import CoreKit
import Foundation
import Testing

@Test func everyDestinationRoundTrips() {
    for destination in AppDestination.allCases {
        #expect(AppDestination(url: destination.url) == destination)
    }
    #expect(AppDestination.content.url.absoluteString == "ilham://content")
}

@Test func foreignOrUnknownURLsAreIgnored() throws {
    #expect(AppDestination(url: try #require(URL(string: "https://ilham.app/today"))) == nil)
    #expect(AppDestination(url: try #require(URL(string: "ilham://kible"))) == nil)
}
