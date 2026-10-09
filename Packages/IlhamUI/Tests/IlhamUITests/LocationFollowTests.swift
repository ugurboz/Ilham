import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct LocationFollowTests {
    @Test func locationSelectionFollowsUserOnActivation() async {
        let location = FakeLocation(.success(istanbul))
        let model = makeModel(location: location)
        await model.start()
        #expect(await model.useCurrentLocation())
        #expect(model.selection == DistrictSelection(districtId: 9541, origin: .location))

        location.result = .success(kadikoy) // kullanıcı Kadıköy'e geçti
        await model.sceneBecameActive()
        #expect(model.selection == DistrictSelection(districtId: 9551, origin: .location))
        #expect(model.districtName == "Kadıköy")
    }

    @Test func manualSelectionStopsFollowing() async {
        let location = FakeLocation(.success(kadikoy))
        let model = makeModel(location: location)
        await model.start()
        _ = await model.selectDistrict(istanbul, origin: .manual)
        let before = location.resolveCount
        await model.sceneBecameActive()
        #expect(location.resolveCount == before)
        #expect(model.selection == DistrictSelection(districtId: 9541, origin: .manual))
    }

    @Test func withoutPermissionNothingIsAskedOrChanged() async {
        let location = FakeLocation(.success(istanbul))
        let model = makeModel(location: location)
        await model.start()
        #expect(await model.useCurrentLocation())
        location.isAuthorized = false
        location.result = .success(kadikoy)
        let before = location.resolveCount
        model.lastLocationCheck = nil
        await model.sceneBecameActive()
        #expect(location.resolveCount == before)
        #expect(model.selection.districtId == 9541)
    }

    @Test func failedLocationKeepsCurrentDistrict() async {
        let location = FakeLocation(.success(istanbul))
        let model = makeModel(location: location)
        await model.start()
        #expect(await model.useCurrentLocation())
        location.result = .failure(LocationResolveError.locationUnavailable)
        model.lastLocationCheck = nil
        await model.sceneBecameActive()
        #expect(model.selection == DistrictSelection(districtId: 9541, origin: .location))
        #expect(model.locationState == .succeeded(districtName: "İstanbul")) // sessiz: hata gösterilmez
    }
}
