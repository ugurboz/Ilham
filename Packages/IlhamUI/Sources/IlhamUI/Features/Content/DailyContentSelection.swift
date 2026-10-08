import ContentKit
import Foundation

/// Günün ayeti ve hadisi: her tür kendi listesinden bağımsız seçilir (widget ile aynı sonuç).
/// Bir türde kayıt yoksa o kart gösterilmez.
struct DailyContentSelection: Equatable {
    let verse: ContentItem?
    let hadith: ContentItem?

    init(items: [ContentItem], date: Date, picker: DailyContentPicker = DailyContentPicker()) {
        verse = picker.pick(from: items.filter { $0.kind == .verse }, on: date)
        hadith = picker.pick(from: items.filter { $0.kind == .hadith }, on: date)
    }

    /// Gösterilecek kartlar: önce ayet, sonra hadis.
    var cards: [ContentItem] {
        [verse, hadith].compactMap { $0 }
    }
}

extension ContentKind {
    /// Favori listesindeki rozet.
    var badgeTitle: String {
        switch self {
        case .verse: "Ayet"
        case .hadith: "Hadis"
        }
    }

    /// Bugün kartının başlığı.
    var dailyTitle: String {
        switch self {
        case .verse: "Günün Ayeti"
        case .hadith: "Günün Hadisi"
        }
    }
}

extension ContentItem {
    /// Paylaşım metni: Türkçe metin ve kaynak.
    var shareText: String {
        "\(turkish)\n— \(reference)"
    }
}
