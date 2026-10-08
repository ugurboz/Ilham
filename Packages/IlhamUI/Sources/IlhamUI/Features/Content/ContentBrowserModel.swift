import ContentKit
import Foundation
import Observation

/// Tüm ayet ve hadisleri kart kart gezme: tür süzgeci, konum ("2 / 142"), önceki/sonraki.
/// Açılışta (ve süzgeç değişip mevcut kart listede kalmadığında) günün kaydından başlar.
@MainActor
@Observable
final class ContentBrowserModel {
    enum Filter: String, CaseIterable, Hashable, Identifiable {
        case all, verse, hadith

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: "Tümü"
            case .verse: "Ayet"
            case .hadith: "Hadis"
            }
        }

        func includes(_ item: ContentItem) -> Bool {
            switch self {
            case .all: true
            case .verse: item.kind == .verse
            case .hadith: item.kind == .hadith
            }
        }
    }

    private(set) var filter: Filter
    /// Süzgeçten geçen kayıtlar (kütüphane sırası).
    private(set) var items: [ContentItem]
    /// Gösterilen kartın kimliği (sayfalı görünümün seçimi).
    var selectedID: String?

    @ObservationIgnored private let allItems: [ContentItem]
    /// Günün kayıtları (önce ayet, sonra hadis); başlangıç konumu için.
    @ObservationIgnored private let todayIDs: [String]
    @ObservationIgnored private var indexByID: [String: Int] = [:]

    init(items: [ContentItem], todayIDs: [String], filter: Filter = .all) {
        allItems = items
        self.todayIDs = todayIDs
        self.filter = filter
        self.items = []
        apply(filter: filter, keeping: nil)
    }

    /// Gösterilen kartın sırası (0 tabanlı).
    var index: Int? {
        selectedID.flatMap { indexByID[$0] }
    }

    var current: ContentItem? {
        index.map { items[$0] }
    }

    /// "2 / 142"; liste boşsa "0 / 0".
    var positionText: String {
        "\(index.map { $0 + 1 } ?? 0) / \(items.count)"
    }

    /// VoiceOver için: "142 kayıttan 2."
    var positionAccessibilityText: String {
        "\(items.count) kayıttan \(index.map { $0 + 1 } ?? 0)."
    }

    var canGoPrevious: Bool {
        (index ?? 0) > 0
    }

    var canGoNext: Bool {
        guard let index else { return false }
        return index < items.count - 1
    }

    func goPrevious() {
        guard canGoPrevious, let index else { return }
        selectedID = items[index - 1].id
    }

    func goNext() {
        guard canGoNext, let index else { return }
        selectedID = items[index + 1].id
    }

    func setFilter(_ newValue: Filter) {
        guard newValue != filter else { return }
        apply(filter: newValue, keeping: selectedID)
    }

    /// Mevcut kart yeni listede varsa onda kalır; yoksa günün kaydına, o da yoksa ilk karta gider.
    private func apply(filter newValue: Filter, keeping currentID: String?) {
        filter = newValue
        items = allItems.filter { newValue.includes($0) }
        indexByID = Dictionary(items.enumerated().map { ($1.id, $0) }) { first, _ in first }
        let candidates = [currentID].compactMap { $0 } + todayIDs
        selectedID = candidates.first { indexByID[$0] != nil } ?? items.first?.id
    }
}
