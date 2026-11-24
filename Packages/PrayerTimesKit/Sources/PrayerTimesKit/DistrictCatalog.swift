import CoreKit
import Foundation

/// CDN'deki `districts.json`: ülke → şehir → ilçe kataloğu. İlçe arama ve konumdan eşleştirme bunu kullanır.
public struct DistrictCatalog: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "districts.json"

    public struct Country: Codable, Sendable, Equatable, Identifiable {
        /// Diyanet ülke kimliği (Türkiye = 2).
        public let id: Int
        public let name: String
        public let nameEn: String
        /// ISO 3166-1 alpha-2, konumdan eşleştirme için (örn. "TR").
        public let isoCode: String

        public init(id: Int, name: String, nameEn: String, isoCode: String) {
            self.id = id
            self.name = name
            self.nameEn = nameEn
            self.isoCode = isoCode
        }
    }

    public struct District: Codable, Sendable, Equatable, Identifiable {
        public let id: Int
        /// Diyanet'teki hali, büyük harf (örn. "KADIKÖY"). Gösterimde `displayName` kullanın.
        public let name: String
        public let nameEn: String
        public let cityId: Int
        public let city: String
        public let cityEn: String
        public let countryId: Int

        public init(id: Int, name: String, nameEn: String, cityId: Int, city: String, cityEn: String, countryId: Int) {
            self.id = id
            self.name = name
            self.nameEn = nameEn
            self.cityId = cityId
            self.city = city
            self.cityEn = cityEn
            self.countryId = countryId
        }

        /// "KADIKÖY" → "Kadıköy". Türkçe kurallar yalnızca Türkiye ilçelerinde ("BERLIN" → "Berlin", "Berlın" değil).
        public var displayName: String { Self.titleCased(name, turkish: countryId == Self.turkeyCountryId) }
        public var displayCity: String { Self.titleCased(city, turkish: countryId == Self.turkeyCountryId) }

        public static let turkeyCountryId = 2

        public static func titleCased(_ text: String, turkish: Bool = true) -> String {
            let locale = Locale(identifier: turkish ? "tr_TR" : "en_US_POSIX")
            return text.lowercased(with: locale)
                .split(separator: " ", omittingEmptySubsequences: false)
                .map { word in word.prefix(1).uppercased(with: locale) + word.dropFirst() }
                .joined(separator: " ")
        }
    }

    public let generatedAt: Date
    public let countries: [Country]
    public let districts: [District]

    public init(generatedAt: Date, countries: [Country], districts: [District]) {
        self.generatedAt = generatedAt
        self.countries = countries
        self.districts = districts
    }

    public func district(id: Int) -> District? {
        districts.first { $0.id == id }
    }

    /// İlçe veya şehir adında arama; Türkçe karakter ve büyük/küçük harf duyarsız ("kadikoy" → KADIKÖY).
    public func search(_ query: String, limit: Int = 50) -> [District] {
        let needle = PlaceNameNormalizer.normalize(query)
        guard !needle.isEmpty else { return [] }
        let matches = districts.filter { district in
            PlaceNameNormalizer.normalize(district.name).contains(needle)
                || PlaceNameNormalizer.normalize(district.city).contains(needle)
        }
        // Tam ilçe adı eşleşmesi üstte.
        return Array(matches.sorted { lhs, rhs in
            let lhsExact = PlaceNameNormalizer.normalize(lhs.name) == needle
            let rhsExact = PlaceNameNormalizer.normalize(rhs.name) == needle
            if lhsExact != rhsExact { return lhsExact }
            return (lhs.city, lhs.name) < (rhs.city, rhs.name)
        }.prefix(limit))
    }

    /// Ters coğrafi kodlamadan gelen adları Diyanet ilçesine eşler.
    ///
    /// Sıra: (1) şehir içinde ilçe adı, (2) şehrin merkez ilçesi (Diyanet'te şehirle aynı adlı ilçe).
    /// Koordinat verisi eklenince en yakın ilçe eşleştirmesi buraya ikinci yol olarak eklenebilir.
    public func match(_ place: PlaceNames) -> District? {
        guard let isoCode = place.isoCountryCode?.uppercased(),
              let country = countries.first(where: { $0.isoCode == isoCode }) else { return nil }
        let inCountry = districts.filter { $0.countryId == country.id }

        let cityNames = [place.administrativeArea, place.subAdministrativeArea].compactMap { $0 }.map(PlaceNameNormalizer.normalize)
        let inCity = inCountry.filter { district in
            cityNames.contains(PlaceNameNormalizer.normalize(district.city))
                || cityNames.contains(PlaceNameNormalizer.normalize(district.cityEn))
        }
        let districtNames = [place.subAdministrativeArea, place.locality, place.subLocality]
            .compactMap { $0 }
            .map(PlaceNameNormalizer.normalize)
        for name in districtNames {
            let named = { (district: District) in
                PlaceNameNormalizer.normalize(district.name) == name || PlaceNameNormalizer.normalize(district.nameEn) == name
            }
            if !inCity.isEmpty {
                if let found = inCity.first(where: named) { return found }
            } else {
                // İl tanınmadıysa ülke genelinde ad yalnızca tekse kabul edilir: Pazar (Rize/Tokat), Yenice
                // (Çanakkale/Karabük) gibi adlarda yanlış ilçe 5–20 dakika farklı vakit gösterirdi (B-17).
                let matches = inCountry.filter(named)
                if matches.count == 1 { return matches[0] }
            }
        }
        // Merkez ilçe: şehirle aynı adı taşıyan ilçe (örn. İSTANBUL/İSTANBUL).
        return inCity.first { PlaceNameNormalizer.normalize($0.name) == PlaceNameNormalizer.normalize($0.city) }
    }
}

/// Ters coğrafi kodlamadan (CLPlacemark) gelen adlar. CoreLocation'dan bağımsız tutulur ki eşleştirme test edilebilsin.
public struct PlaceNames: Sendable, Equatable {
    public var isoCountryCode: String?
    /// İl (örn. "İstanbul"); yurtdışında eyalet.
    public var administrativeArea: String?
    /// İlçe (Türkiye'de çoğunlukla burada).
    public var subAdministrativeArea: String?
    public var locality: String?
    public var subLocality: String?

    public init(
        isoCountryCode: String?,
        administrativeArea: String? = nil,
        subAdministrativeArea: String? = nil,
        locality: String? = nil,
        subLocality: String? = nil
    ) {
        self.isoCountryCode = isoCountryCode
        self.administrativeArea = administrativeArea
        self.subAdministrativeArea = subAdministrativeArea
        self.locality = locality
        self.subLocality = subLocality
    }
}

enum PlaceNameNormalizer {
    /// "Kadıköy" / "KADIKÖY" / "kadikoy" → "kadikoy"; "München" → "munchen", "MUENCHEN" → "muenchen".
    static func normalize(_ text: String) -> String {
        let lowered = text.lowercased(with: Locale(identifier: "tr_TR"))
        let folded = lowered
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        return String(folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(Character.init))
    }
}
