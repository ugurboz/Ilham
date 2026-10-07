import PrayerTimesKit
import SwiftUI

/// Aranabilir ilçe listesi. Seçim yapılınca kapanır; tablo indirme ve bildirimler arka planda güncellenir.
struct DistrictPickerView: View {
    let model: AppModel
    @State private var picker: DistrictPickerModel
    @Environment(\.dismiss) private var dismiss

    init(model: AppModel) {
        self.model = model
        _picker = State(initialValue: DistrictPickerModel { [model] in try await model.loadCatalog() })
    }

    var body: some View {
        @Bindable var picker = picker
        NavigationStack {
            content
                .navigationTitle("İlçe Seç")
                .searchable(text: $picker.query, prompt: "İlçe veya şehir ara")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Kapat") { dismiss() }
                    }
                }
        }
        .task { await picker.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch picker.phase {
        case .loading:
            ProgressView("İlçeler yükleniyor…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case let .failed(message):
            ContentUnavailableView {
                Label("Liste yüklenemedi", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Tekrar dene") { Task { await picker.load() } }
                    .buttonStyle(.borderedProminent)
            }
        case .loaded:
            if picker.isSearching {
                searchResults(picker.results)
            } else {
                groupedList
            }
        }
    }

    /// Sonuçlar bir kez hesaplanıp verilir (arama tüm kataloğu tarar).
    private func searchResults(_ results: [DistrictCatalog.District]) -> some View {
        List {
            ForEach(results) { district in
                row(for: district, subtitle: picker.subtitle(for: district))
            }
        }
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: picker.query)
            }
        }
    }

    private var groupedList: some View {
        List {
            Section {
                Text("Yurtdışındaki şehirler için arama yapın.")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(picker.cityGroups) { group in
                Section(group.name) {
                    ForEach(group.districts) { district in
                        row(for: district, subtitle: nil)
                    }
                }
            }
        }
    }

    private func row(for district: DistrictCatalog.District, subtitle: String?) -> some View {
        Button {
            select(district)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(district.displayName).foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle).font(IlhamTypography.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if district.id == model.selection.districtId {
                    Image(systemName: "checkmark")
                        .foregroundStyle(IlhamColor.accent)
                        .accessibilityLabel("Seçili")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func select(_ district: DistrictCatalog.District) {
        let model = model
        Task { await model.selectDistrict(district, origin: .manual) }
        dismiss()
    }
}

#Preview("İlçe Seç") {
    DistrictPickerView(model: PreviewSupport.makeModel())
}
