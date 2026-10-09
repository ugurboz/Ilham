import Foundation
import Observation
import PrayerTimesKit

/// İl/ilçe seçici durumu: katalog yükleme, il listesi, arama ve atomik ilçe seçimi.
@MainActor
@Observable
final class DistrictPickerModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    static let searchLimit = 100

    private(set) var phase: Phase = .loading
    private(set) var countries: [CountryOption] = []
    /// Listelenen ülke; değişince il listesi yeniden kurulur.
    var countryId = DistrictCatalog.District.turkeyCountryId {
        didSet { if countryId != oldValue { rebuildCities() } }
    }
    private(set) var cities: [CityGroup] = []
    var query = ""
    /// Tablosu indirilmekte olan ilçe (satırda ilerleme gösterilir, diğer seçimler kapalıdır).
    private(set) var selectingDistrictId: Int?
    /// Son seçim denemesinin hatası; seçici açık kalır ve satır içinde gösterilir.
    private(set) var selectionError: String?

    @ObservationIgnored private var catalog: DistrictCatalog?
    @ObservationIgnored private let loadCatalog: () async throws -> DistrictCatalog
    @ObservationIgnored private let selectDistrict: (DistrictCatalog.District) async -> Bool
    @ObservationIgnored private let currentDistrictId: () -> Int

    init(
        currentDistrictId: @escaping () -> Int,
        loadCatalog: @escaping () async throws -> DistrictCatalog,
        selectDistrict: @escaping (DistrictCatalog.District) async -> Bool
    ) {
        self.currentDistrictId = currentDistrictId
        self.loadCatalog = loadCatalog
        self.selectDistrict = selectDistrict
    }

    /// Kataloğu yükler (yüklüyse bir şey yapmaz). Hatada `failed` olur; tekrar çağrı yeniden dener.
    func load() async {
        if catalog != nil { return }
        phase = .loading
        do {
            let catalog = try await loadCatalog()
            self.catalog = catalog
            countries = catalog.countryOptions
            // Seçili ilçenin ülkesiyle açılır (yurtdışındaki kullanıcı kendi ülkesinin illerini görür).
            let selectedCountry = catalog.district(id: currentDistrictId())?.countryId
            countryId = selectedCountry ?? DistrictCatalog.District.turkeyCountryId
            rebuildCities()
            phase = .loaded
        } catch {
            phase = .failed("İlçe listesi yüklenemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.")
        }
    }

    var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Üst düzey arama sonuçları: il veya ilçe adı, tüm ülkelerde (boş sorguda boş).
    /// Aramada önce iller gelir (ile dokununca ilçeleri açılır); adı aranan kelimeyle başlayanlar önde.
    var cityResults: [CityGroup] {
        let needle = TurkishText.normalized(query)
        guard !needle.isEmpty else { return [] }
        return cities
            .filter { TurkishText.normalized($0.name).contains(needle) }
            .sorted { lhs, rhs in
                let lhsPrefix = TurkishText.normalized(lhs.name).hasPrefix(needle)
                let rhsPrefix = TurkishText.normalized(rhs.name).hasPrefix(needle)
                return lhsPrefix != rhsPrefix ? lhsPrefix : TurkishText.precedes(lhs.name, rhs.name)
            }
    }

    /// Ardından ilçeler: il bölümünde listelenen illerin ilçeleri ile dokununca açılır, burada tekrarlanmaz;
    /// başka ülkelerdeki iller (il listesi seçili ülkeyi gösterir) ve adı eşleşen ilçeler burada kalır.
    var results: [DistrictCatalog.District] {
        guard let catalog, isSearching else { return [] }
        let listedCities = Set(cityResults.map(\.id))
        return Array(catalog.browseSearch(query, limit: catalog.districts.count)
            .filter { !listedCities.contains($0.cityId) || TurkishText.normalized($0.displayName)
                .contains(TurkishText.normalized(query)) && !$0.isCityCenter }
            .prefix(Self.searchLimit))
    }

    var countryName: String {
        countries.first { $0.id == countryId }?.name ?? ""
    }

    func city(id: Int) -> CityGroup? {
        cities.first { $0.id == id }
    }

    func isSelected(_ district: DistrictCatalog.District) -> Bool {
        district.id == currentDistrictId()
    }

    /// Seçili ilçe bu ilde mi (il satırında işaret için)?
    func containsSelection(_ city: CityGroup) -> Bool {
        let selected = currentDistrictId()
        return city.districts.contains { $0.id == selected }
    }

    /// Arama sonucunda ilin yanında yurtdışı için ülke adı ("Almanya"); Türkiye için nil.
    func countrySubtitle(for district: DistrictCatalog.District) -> String? {
        guard district.countryId != DistrictCatalog.District.turkeyCountryId else { return nil }
        return countries.first { $0.id == district.countryId }?.name
    }

    var isSelecting: Bool { selectingDistrictId != nil }

    /// İlçeyi indirip doğrulayarak seçer. Başarılıysa `true` (seçici kapanır); değilse hata mesajı kurulur.
    func select(_ district: DistrictCatalog.District) async -> Bool {
        guard selectingDistrictId == nil else { return false }
        if isSelected(district) { return true } // zaten seçili: ağa çıkmadan kapat
        selectingDistrictId = district.id
        selectionError = nil
        let success = await selectDistrict(district)
        selectingDistrictId = nil
        if !success {
            selectionError = "\(district.searchTitle) için vakitler indirilemedi. "
                + "İnternet bağlantınızı kontrol edip tekrar deneyin; önceki ilçe korunuyor."
        }
        return success
    }

    func dismissError() {
        selectionError = nil
    }

    private func rebuildCities() {
        cities = catalog?.cityGroups(countryId: countryId) ?? []
    }
}
