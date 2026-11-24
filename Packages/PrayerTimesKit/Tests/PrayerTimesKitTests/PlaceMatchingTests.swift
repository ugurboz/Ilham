import Foundation
@testable import PrayerTimesKit
import Testing

/// Aynı adlı iki ilçe: Pazar (Rize) ve Pazar (Tokat).
private let catalog: DistrictCatalog = {
    let data = Data("""
    {"schemaVersion":1,"generatedAt":"2026-10-07T01:00:00Z",
     "countries":[{"id":2,"name":"TÜRKİYE","nameEn":"TURKIYE","isoCode":"TR"}],
     "districts":[
      {"id":1,"name":"PAZAR","nameEn":"PAZAR","cityId":53,"city":"RİZE","cityEn":"RIZE","countryId":2},
      {"id":2,"name":"PAZAR","nameEn":"PAZAR","cityId":60,"city":"TOKAT","cityEn":"TOKAT","countryId":2},
      {"id":3,"name":"ARDEŞEN","nameEn":"ARDESEN","cityId":53,"city":"RİZE","cityEn":"RIZE","countryId":2}]}
    """.utf8)
    return (try? PrayerDataRepository.decoder.decode(DistrictCatalog.self, from: data))
        ?? DistrictCatalog(generatedAt: Date(), countries: [], districts: [])
}()

@Test func provinceDisambiguatesSameNamedDistricts() {
    #expect(catalog.match(PlaceNames(isoCountryCode: "TR", administrativeArea: "Tokat", locality: "Pazar"))?.id == 2)
    #expect(catalog.match(PlaceNames(isoCountryCode: "TR", administrativeArea: "Rize", locality: "Pazar"))?.id == 1)
}

@Test func unknownProvinceNeverGuessesAmongSameNamedDistricts() {
    // Coğrafi kodlayıcı ili tanınmayan biçimde verirse (ör. "Rize Province") ülke genelinde aynı ad belirsizdir.
    #expect(catalog.match(PlaceNames(isoCountryCode: "TR", administrativeArea: "Rize Province", locality: "Pazar")) == nil)
}

@Test func unknownProvinceStillMatchesAUniqueDistrictName() {
    #expect(catalog.match(PlaceNames(isoCountryCode: "TR", administrativeArea: "Rize Province", locality: "Ardeşen"))?.id == 3)
}
