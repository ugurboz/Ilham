import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

private let countries = [
    DistrictCatalog.Country(id: 2, name: "TÜRKİYE", nameEn: "TURKIYE", isoCode: "TR"),
    DistrictCatalog.Country(id: 13, name: "ALMANYA", nameEn: "GERMANY", isoCode: "DE")
]

private func district(_ id: Int, _ name: String, city: String, cityId: Int, country: Int = 2) -> DistrictCatalog.District {
    DistrictCatalog.District(id: id, name: name, nameEn: name, cityId: cityId, city: city, cityEn: city, countryId: country)
}

private let sampleCatalog = DistrictCatalog(generatedAt: Date(), countries: countries, districts: [
    district(9551, "KADIKÖY", city: "İSTANBUL", cityId: 539),
    district(9541, "İSTANBUL", city: "İSTANBUL", cityId: 539),
    district(9221, "ÇANKAYA", city: "ANKARA", cityId: 506),
    district(9206, "ANKARA", city: "ANKARA", cityId: 506),
    district(9001, "AKYAZI", city: "ADAPAZARI", cityId: 501),
    district(11_002, "BERLIN", city: "BERLIN", cityId: 900, country: 13)
])

@MainActor
@Test func groupsTurkeyByCityWithCenterFirst() async {
    let model = DistrictPickerModel { sampleCatalog }
    await model.load()
    #expect(model.cityGroups.map(\.name) == ["Adapazarı", "Ankara", "İstanbul"])
    #expect(model.cityGroups.map(\.id) == [501, 506, 539]) // Türkçe sıralama, yurtdışı hariç
    #expect(model.cityGroups.last?.districts.map(\.id) == [9541, 9551]) // merkez ilçe başta
}

@MainActor
@Test func searchShowsCountryForAbroad() async {
    let model = DistrictPickerModel { sampleCatalog }
    await model.load()
    model.query = "berlin"
    #expect(model.results.map(\.id) == [11_002])
    #expect(model.results.first.map(model.subtitle(for:))?.hasSuffix(" · Almanya") == true)
    model.query = "  "
    #expect(model.results.isEmpty)
}

@MainActor
@Test func catalogFailureShowsError() async {
    let model = DistrictPickerModel { throw URLError(.notConnectedToInternet) }
    await model.load()
    guard case .failed = model.phase else { Issue.record("hata durumu bekleniyordu"); return }
}
