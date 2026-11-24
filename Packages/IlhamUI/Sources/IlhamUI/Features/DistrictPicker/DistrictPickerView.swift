import PrayerTimesKit
import SwiftUI

/// İl → ilçe seçici. En üstte "Konumumu kullan" (ilçe doğrudan konumdan bulunur), altında iller; ile dokununca
/// ilçeleri. Üst düzeyde il ve ilçe adında arama.
/// Seçilen ilçenin vakitleri indirilip doğrulanmadan seçim değişmez; başarıda kapanır, hatada açık kalır.
struct DistrictPickerView: View {
    let model: AppModel
    /// İlçe başarıyla seçildiğinde (listeden ya da konumdan), kapanmadan hemen önce çağrılır.
    var onDistrictChosen: () -> Void = {}
    @State private var picker: DistrictPickerModel
    @Environment(\.dismiss) private var dismiss

    init(model: AppModel, onDistrictChosen: @escaping () -> Void = {}) {
        self.model = model
        self.onDistrictChosen = onDistrictChosen
        _picker = State(initialValue: DistrictPickerModel(
            currentDistrictId: { [model] in model.selection.districtId },
            loadCatalog: { [model] in try await model.loadCatalog() },
            selectDistrict: { [model] district in await model.selectDistrict(district, origin: .manual) }
        ))
    }

    var body: some View {
        @Bindable var picker = picker
        NavigationStack {
            content
                .navigationTitle("İl Seç")
                .searchable(text: $picker.query, prompt: "İl veya ilçe ara")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Kapat") { dismiss() }
                    }
                    if picker.countries.count > 1 {
                        ToolbarItem(placement: .primaryAction) { countryMenu }
                    }
                }
                .navigationDestination(for: CityRoute.self) { route in
                    if let city = picker.city(id: route.cityId) {
                        CityDistrictsView(picker: picker, city: city) { finish() }
                    }
                }
                .pickerSelectionStatus(picker)
        }
        .interactiveDismissDisabled(picker.isSelecting)
        .task { await picker.load() }
    }

    private func finish() {
        onDistrictChosen()
        dismiss()
    }

    @ViewBuilder
    private var content: some View {
        switch picker.phase {
        case .loading:
            ProgressView("İl listesi yükleniyor…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case let .failed(message):
            ContentUnavailableView {
                Label("Liste yüklenemedi", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Tekrar dene") { Task { await picker.load() } }
                    .buttonStyle(IlhamProminentButtonStyle())
            }
        case .loaded:
            if picker.isSearching {
                searchResults(cities: picker.cityResults, districts: picker.results)
            } else {
                cityList
            }
        }
    }

    private var countryMenu: some View {
        @Bindable var picker = picker
        return Menu {
            Picker("Ülke", selection: $picker.countryId) {
                ForEach(picker.countries) { country in
                    Text(country.name).tag(country.id)
                }
            }
        } label: {
            Label(picker.countryName, systemImage: "globe")
                .labelStyle(.titleAndIcon)
        }
        .accessibilityLabel("Ülke: \(picker.countryName)")
    }

    private var cityList: some View {
        List {
            Section {
                LocationButton(model: model) { finish() }
                    .disabled(picker.isSelecting)
                    .listRowBackground(IlhamColor.listRow)
            } footer: {
                Text("Konumunuz yalnızca ilçenizi bulmak için kullanılır; saklanmaz ve sunucuya gönderilmez.")
            }
            Section("İller") {
                ForEach(picker.cities) { city in
                    cityRow(city)
                }
            }
        }
        .ilhamListBackground()
    }

    private func cityRow(_ city: CityGroup) -> some View {
        NavigationLink(value: CityRoute(cityId: city.id)) {
            HStack {
                Text(city.name).foregroundStyle(.primary)
                Spacer()
                if picker.containsSelection(city) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(IlhamColor.accent)
                        .accessibilityLabel("Seçili ilçe bu ilde")
                }
                Text("\(city.districts.count) ilçe")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
            }
        }
        .disabled(picker.isSelecting)
        .listRowBackground(IlhamColor.listRow)
    }

    /// Sonuçlar bir kez hesaplanıp verilir (arama tüm kataloğu tarar): önce iller, sonra ilçeler.
    private func searchResults(cities: [CityGroup], districts: [DistrictCatalog.District]) -> some View {
        List {
            if !cities.isEmpty {
                Section("İller") {
                    ForEach(cities) { city in cityRow(city) }
                }
            }
            if !districts.isEmpty {
                Section("İlçeler") {
                    ForEach(districts) { district in
                        DistrictRow(
                            picker: picker,
                            district: district,
                            title: district.searchTitle,
                            subtitle: picker.countrySubtitle(for: district),
                            onSelected: { finish() }
                        )
                        .listRowBackground(IlhamColor.listRow)
                    }
                }
            }
        }
        .ilhamListBackground()
        .overlay {
            if cities.isEmpty && districts.isEmpty {
                ContentUnavailableView.search(text: picker.query)
            }
        }
    }
}

/// İl satırından ilçe listesine geçiş.
struct CityRoute: Hashable {
    let cityId: Int
}

/// Bir ilin ilçeleri: merkez ilçe "Merkez" adıyla başta; il içinde süzme.
struct CityDistrictsView: View {
    let picker: DistrictPickerModel
    let city: CityGroup
    let onSelected: () -> Void
    @State private var query = ""

    var body: some View {
        let districts = city.districts(matching: query)
        List(districts) { district in
            DistrictRow(picker: picker, district: district, title: district.browseTitle, subtitle: nil, onSelected: onSelected)
                .listRowBackground(IlhamColor.listRow)
        }
        .ilhamListBackground()
        .overlay {
            if districts.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle(city.name)
        .searchable(text: $query, prompt: "\(city.name) içinde ara")
        .pickerSelectionStatus(picker)
    }
}

/// Seçilebilir ilçe satırı: seçili işareti ve indirme sırasında ilerleme göstergesi.
struct DistrictRow: View {
    let picker: DistrictPickerModel
    let district: DistrictCatalog.District
    let title: String
    let subtitle: String?
    let onSelected: () -> Void

    var body: some View {
        Button {
            Task {
                if await picker.select(district) { onSelected() }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle).font(IlhamTypography.caption).foregroundStyle(IlhamColor.secondaryText)
                    }
                }
                Spacer()
                if picker.selectingDistrictId == district.id {
                    ProgressView()
                        .accessibilityLabel("Vakitler indiriliyor")
                } else if picker.isSelected(district) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(IlhamColor.accent)
                        .accessibilityLabel("Seçili")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(picker.isSelecting)
        .accessibilityLabel(district.searchTitle)
    }
}

private struct PickerSelectionStatus: ViewModifier {
    let picker: DistrictPickerModel

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom) {
            if let error = picker.selectionError {
                Button {
                    picker.dismissError()
                } label: {
                    StatusBanner(kind: .warning, title: "İlçe değiştirilemedi", message: error)
                        .background(IlhamColor.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Kapatmak için dokunun")
                .padding()
            }
        }
    }
}

extension View {
    /// Seçim hatasını listenin altında satır içi gösterir.
    func pickerSelectionStatus(_ picker: DistrictPickerModel) -> some View {
        modifier(PickerSelectionStatus(picker: picker))
    }
}

#Preview("İl Seç") {
    DistrictPickerView(model: PreviewSupport.makeModel())
}
