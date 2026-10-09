import Foundation
import PrayerTimesKit

/// İl listesinde bir il ve ilçeleri (merkez ilçe başta, diğerleri Türkçe alfabetik).
struct CityGroup: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let countryId: Int
    let districts: [DistrictCatalog.District]
}

/// Ülke seçimi için sade ülke bilgisi.
struct CountryOption: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
}

/// Türkçe sıralama ve arama yardımcıları.
enum TurkishText {
    static let locale = Locale(identifier: "tr_TR")

    /// Türkçe harf sırası: C < Ç, I < İ, O < Ö, S < Ş, U < Ü; büyük/küçük harf duyarsız.
    static func precedes(_ lhs: String, _ rhs: String) -> Bool {
        lhs.compare(rhs, options: [.caseInsensitive], range: nil, locale: locale) == .orderedAscending
    }

    /// "Kadıköy" / "KADIKÖY" / "kadikoy" → "kadikoy" (arama eşleştirmesi için).
    static func normalized(_ text: String) -> String {
        text.lowercased(with: locale)
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension DistrictCatalog.District {
    /// İlin merkez ilçesi: Diyanet'te ille aynı adı taşır (örn. İSTANBUL/İSTANBUL).
    var isCityCenter: Bool { name == city }

    /// İlçe listesindeki başlık: merkez ilçe "Merkez" olarak gösterilir.
    var browseTitle: String { isCityCenter ? "Merkez" : displayName }

    /// Arama sonucundaki başlık: "Kadıköy, İstanbul" veya "İstanbul Merkez".
    var searchTitle: String { isCityCenter ? "\(displayCity) Merkez" : "\(displayName), \(displayCity)" }
}

extension DistrictCatalog {
    /// Ülkeler: Türkiye başta, diğerleri Türkçe alfabetik.
    var countryOptions: [CountryOption] {
        // Ülke adları Türkçedir ("TÜRKİYE", "ALMANYA"); Türkçe büyük/küçük harf kuralı uygulanır.
        countries
            .map { CountryOption(id: $0.id, name: District.titleCased($0.name)) }
            .sorted { lhs, rhs in
                let lhsTurkey = lhs.id == District.turkeyCountryId
                let rhsTurkey = rhs.id == District.turkeyCountryId
                if lhsTurkey != rhsTurkey { return lhsTurkey }
                return TurkishText.precedes(lhs.name, rhs.name)
            }
    }

    /// Bir ülkenin illeri Türkçe alfabetik; her ilde merkez ilçe başta, diğer ilçeler alfabetik.
    func cityGroups(countryId: Int) -> [CityGroup] {
        let grouped = Dictionary(grouping: districts.filter { $0.countryId == countryId }, by: \.cityId)
        return grouped.compactMap { cityId, districts -> CityGroup? in
            guard let first = districts.first else { return nil }
            return CityGroup(id: cityId, name: first.displayCity, countryId: countryId, districts: Self.browseOrder(districts))
        }
        .sorted { TurkishText.precedes($0.name, $1.name) }
    }

    /// Merkez ilçe başta, diğerleri Türkçe alfabetik.
    static func browseOrder(_ districts: [District]) -> [District] {
        districts.sorted { lhs, rhs in
            if lhs.isCityCenter != rhs.isCityCenter { return lhs.isCityCenter }
            return TurkishText.precedes(lhs.displayName, rhs.displayName)
        }
    }

    /// Tüm ülkelerde il veya ilçe adında arama. Tam ilçe adı eşleşmesi üstte, sonra il ve ilçe Türkçe sıralı.
    func browseSearch(_ query: String, limit: Int) -> [District] {
        let needle = TurkishText.normalized(query)
        guard !needle.isEmpty else { return [] }
        let matches = search(query, limit: districts.count)
        return Array(matches.sorted { lhs, rhs in
            let lhsExact = TurkishText.normalized(lhs.displayName) == needle
            let rhsExact = TurkishText.normalized(rhs.displayName) == needle
            if lhsExact != rhsExact { return lhsExact }
            if lhs.cityId != rhs.cityId {
                if lhs.displayCity != rhs.displayCity { return TurkishText.precedes(lhs.displayCity, rhs.displayCity) }
                return lhs.cityId < rhs.cityId
            }
            if lhs.isCityCenter != rhs.isCityCenter { return lhs.isCityCenter }
            return TurkishText.precedes(lhs.displayName, rhs.displayName)
        }
        .prefix(limit))
    }
}

extension CityGroup {
    /// İl içi süzme ("kadi" → Kadıköy); boş sorguda tüm ilçeler.
    func districts(matching query: String) -> [DistrictCatalog.District] {
        let needle = TurkishText.normalized(query)
        guard !needle.isEmpty else { return districts }
        return districts.filter { district in
            TurkishText.normalized(district.displayName).contains(needle)
                || (district.isCityCenter && TurkishText.normalized("Merkez").contains(needle))
        }
    }
}
