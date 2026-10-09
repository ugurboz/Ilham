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
    district(9540, "ÜSKÜDAR", city: "İSTANBUL", cityId: 539),
    district(9542, "ÇATALCA", city: "İSTANBUL", cityId: 539),
    district(9543, "BEYKOZ", city: "İSTANBUL", cityId: 539),
    district(9221, "ÇANKAYA", city: "ANKARA", cityId: 506),
    district(9206, "ANKARA", city: "ANKARA", cityId: 506),
    district(9001, "AKYAZI", city: "ADAPAZARI", cityId: 501),
    district(11_002, "BERLIN", city: "BERLIN", cityId: 900, country: 13),
    district(11_003, "SPANDAU", city: "BERLIN", cityId: 900, country: 13)
])

/// Türkçe harf sırasını ayırt eden il adları (İngilizce sıralamada farklı dizilirler).
private let turkishLetterCatalog = DistrictCatalog(generatedAt: Date(), countries: countries, districts: [
    "ÜNYE", "URLA", "UŞAK", "ŞANLIURFA", "SİNOP", "ÖDEMİŞ", "ORDU", "İÇEL", "ISPARTA", "ÇORUM", "CEYHAN", "BURSA"
].enumerated().map { index, name in district(index + 1, name, city: name, cityId: 100 + index) })

@MainActor
private func makePicker(
    catalog: DistrictCatalog = sampleCatalog,
    current: Int = 9541,
    select: @escaping (DistrictCatalog.District) async -> Bool = { _ in true }
) -> DistrictPickerModel {
    DistrictPickerModel(currentDistrictId: { current }, loadCatalog: { catalog }, selectDistrict: select)
}

@Test func citiesSortWithTurkishCollation() {
    let names = turkishLetterCatalog.cityGroups(countryId: 2).map(\.name)
    #expect(names == [
        "Bursa", "Ceyhan", "Çorum", "Isparta", "İçel", "Ordu", "Ödemiş", "Sinop", "Şanlıurfa", "Urla", "Uşak", "Ünye"
    ])
}

@Test func centerDistrictFirstLabelledMerkezRestAlphabetical() throws {
    let istanbulCity = try #require(sampleCatalog.cityGroups(countryId: 2).first { $0.id == 539 })
    #expect(istanbulCity.districts.map(\.id) == [9541, 9543, 9542, 9551, 9540]) // Merkez, Beykoz, Çatalca, Kadıköy, Üsküdar
    #expect(istanbulCity.districts.map(\.browseTitle) == ["Merkez", "Beykoz", "Çatalca", "Kadıköy", "Üsküdar"])
    #expect(istanbulCity.districts(matching: "merk").map(\.id) == [9541])
    #expect(istanbulCity.districts(matching: "uskudar").map(\.id) == [9540])
}

@Test func searchTitlesShowDistrictAndCity() {
    #expect(kadikoy.searchTitle == "Kadıköy, İstanbul")
    #expect(istanbul.searchTitle == "İstanbul Merkez")
}

@MainActor
@Test func loadsTurkishCitiesExcludingAbroad() async {
    let model = makePicker()
    await model.load()
    #expect(model.phase == .loaded)
    #expect(model.cities.map(\.name) == ["Adapazarı", "Ankara", "İstanbul"])
    #expect(model.countries.map(\.name) == ["Türkiye", "Almanya"])
    #expect(model.containsSelection(model.cities[2]))
    #expect(!model.containsSelection(model.cities[0]))
}

@MainActor
@Test func opensInSelectedDistrictsCountryAndSwitchesCountry() async {
    let model = makePicker(current: 11_003)
    await model.load()
    #expect(model.countryId == 13)
    #expect(model.cities.map(\.name) == ["Berlin"])
    #expect(model.cities.first?.districts.map(\.id) == [11_002, 11_003])
    model.countryId = 2
    #expect(model.cities.count == 3)
}

@MainActor
@Test func searchMatchesCityAndDistrictNames() async {
    let model = makePicker()
    await model.load()
    model.query = "istanbul" // il adı: önce il, ilçeleri ile dokununca açılır (burada tekrarlanmaz)
    #expect(model.cityResults.map(\.id) == [539])
    #expect(model.results.isEmpty)
    model.query = "kad" // ilçe adı: il bölümü boş, ilçe sonuçta
    #expect(model.cityResults.isEmpty)
    #expect(model.results.map(\.id) == [9551])
    model.query = "çankaya" // ilçe adı
    #expect(model.results.map(\.searchTitle) == ["Çankaya, Ankara"])
    model.query = "berlin" // başka ülkedeki il: il listesinde yok, ilçeleri sonuçta
    #expect(model.cityResults.isEmpty)
    #expect(model.results.map(\.id) == [11_002, 11_003])
    #expect(model.results.first.flatMap(model.countrySubtitle(for:)) == "Almanya")
    model.query = "  "
    #expect(model.results.isEmpty && model.cityResults.isEmpty)
}

@MainActor
@Test func catalogFailureShowsErrorAndRetrySucceeds() async {
    var shouldFail = true
    let model = DistrictPickerModel(
        currentDistrictId: { 9541 },
        loadCatalog: {
            if shouldFail { throw URLError(.notConnectedToInternet) }
            return sampleCatalog
        },
        selectDistrict: { _ in true }
    )
    await model.load()
    guard case .failed = model.phase else { Issue.record("hata durumu bekleniyordu"); return }
    shouldFail = false
    await model.load()
    #expect(model.phase == .loaded)
}

@MainActor
@Test func failedSelectionKeepsPickerOpenWithError() async {
    var requested: [Int] = []
    let model = makePicker { district in
        requested.append(district.id)
        return false
    }
    await model.load()
    #expect(await model.select(kadikoy) == false)
    #expect(requested == [9551])
    #expect(model.selectionError?.contains("Kadıköy, İstanbul") == true)
    #expect(model.selectingDistrictId == nil)
    model.dismissError()
    #expect(model.selectionError == nil)
}

@MainActor
@Test func successfulSelectionClearsErrorAndCurrentDistrictSkipsNetwork() async {
    var requested: [Int] = []
    var succeed = false
    let model = makePicker { district in
        requested.append(district.id)
        return succeed
    }
    await model.load()
    _ = await model.select(kadikoy)
    succeed = true
    #expect(await model.select(kadikoy))
    #expect(model.selectionError == nil)
    #expect(await model.select(istanbul)) // zaten seçili
    #expect(requested == [9551, 9551])
}

@MainActor
@Test func pickerSelectsThroughAppModelAtomically() async {
    let client = onlineClient()
    let appModel = makeModel(client: client)
    await appModel.start()
    let picker = DistrictPickerModel(
        currentDistrictId: { appModel.selection.districtId },
        loadCatalog: { try await appModel.loadCatalog() },
        selectDistrict: { await appModel.selectDistrict($0, origin: .manual) }
    )
    await picker.load()
    client.set("9551.json", nil) // çevrimdışı gibi
    #expect(await picker.select(kadikoy) == false)
    #expect(appModel.selection.districtId == 9541) // önceki ilçe korunur
    client.set("9551.json", timetable(id: 9551, name: "KADIKÖY"))
    #expect(await picker.select(kadikoy))
    #expect(appModel.selection.districtId == 9551)
    #expect(picker.isSelected(kadikoy))
}
