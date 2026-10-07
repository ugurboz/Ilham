import Foundation
import Observation
import PrayerTimesKit

/// İlçe seçici durumu: katalog yükleme, gruplama ve arama.
@MainActor
@Observable
final class DistrictPickerModel {
    enum Phase {
        case loading
        case loaded
        case failed(String)
    }

    struct CityGroup: Identifiable {
        let id: Int
        let name: String
        let districts: [DistrictCatalog.District]
    }

    static let turkeyISOCode = "TR"
    static let searchLimit = 100

    private(set) var phase: Phase = .loading
    private(set) var cityGroups: [CityGroup] = []
    private(set) var countryNames: [Int: String] = [:]
    var query = ""

    @ObservationIgnored private var catalog: DistrictCatalog?
    @ObservationIgnored private let loadCatalog: () async throws -> DistrictCatalog

    init(loadCatalog: @escaping () async throws -> DistrictCatalog) {
        self.loadCatalog = loadCatalog
    }

    func load() async {
        if catalog != nil { return }
        phase = .loading
        do {
            let catalog = try await loadCatalog()
            self.catalog = catalog
            countryNames = Dictionary(catalog.countries.map { ($0.id, DistrictCatalog.District.titleCase($0.name)) }) { first, _ in first }
            cityGroups = Self.turkeyGroups(in: catalog)
            phase = .loaded
        } catch {
            phase = .failed("İlçe listesi yüklenemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.")
        }
    }

    /// Arama sonuçları (boş sorguda boş).
    var results: [DistrictCatalog.District] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let catalog, !trimmed.isEmpty else { return [] }
        return catalog.search(trimmed, limit: Self.searchLimit)
    }

    var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// "Kadıköy · İstanbul" veya yurtdışı için "Berlin · Almanya".
    func subtitle(for district: DistrictCatalog.District) -> String {
        guard let catalog,
              let country = catalog.countries.first(where: { $0.id == district.countryId }),
              country.isoCode != Self.turkeyISOCode,
              let countryName = countryNames[country.id]
        else { return district.displayCity }
        return "\(district.displayCity) · \(countryName)"
    }

    /// Türkiye ilçeleri şehre göre gruplu; şehirler ve ilçeler Türkçe sıralı, merkez ilçe başta.
    static func turkeyGroups(in catalog: DistrictCatalog) -> [CityGroup] {
        guard let turkey = catalog.countries.first(where: { $0.isoCode == turkeyISOCode }) else { return [] }
        let locale = Locale(identifier: "tr_TR")
        let grouped = Dictionary(grouping: catalog.districts.filter { $0.countryId == turkey.id }, by: \.cityId)
        return grouped.compactMap { cityId, districts -> CityGroup? in
            guard let first = districts.first else { return nil }
            let sorted = districts.sorted { lhs, rhs in
                let lhsCenter = lhs.name == lhs.city
                let rhsCenter = rhs.name == rhs.city
                if lhsCenter != rhsCenter { return lhsCenter }
                return lhs.displayName.compare(rhs.displayName, locale: locale) == .orderedAscending
            }
            return CityGroup(id: cityId, name: first.displayCity, districts: sorted)
        }
        .sorted { $0.name.compare($1.name, locale: locale) == .orderedAscending }
    }
}

extension DistrictCatalog.District {
    /// Ülke adları gibi katalog dışı metinler için aynı Türkçe başlık biçimi.
    static func titleCase(_ text: String) -> String {
        DistrictCatalog.District(id: 0, name: text, nameEn: text, cityId: 0, city: text, cityEn: text, countryId: 0).displayName
    }
}
