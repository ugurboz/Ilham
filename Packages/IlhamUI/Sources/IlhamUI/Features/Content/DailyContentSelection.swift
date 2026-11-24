import ContentKit
import Foundation

/// Günün ayeti ve hadisi: her tür kendi listesinden bağımsız seçilir (widget ile aynı sonuç).
/// Tercih "Favorilerimden" ise o türdeki favorilerden seçilir; favori yoksa günlük seçime düşülür.
/// Bir türde kayıt yoksa o kart gösterilmez.
struct DailyContentSelection: Equatable {
    let verse: ContentItem?
    let hadith: ContentItem?
    /// Favorilerden gösterilmesi istendiği halde favorisi olmadığı için günlük seçime düşülen türler.
    let fallbackKinds: [ContentKind]

    init(
        items: [ContentItem],
        date: Date,
        favoriteIDs: [String] = [],
        source: ContentDisplayPreference.Source = .daily,
        picker: DailyContentPicker = DailyContentPicker()
    ) {
        func select(_ kind: ContentKind) -> DisplayedContent? {
            DisplayedContentSelector.select(kind: kind, from: items, favoriteIDs: favoriteIDs, source: source, on: date, picker: picker)
        }
        let verse = select(.verse)
        let hadith = select(.hadith)
        self.verse = verse?.item
        self.hadith = hadith?.item
        fallbackKinds = [verse, hadith].compactMap { $0?.isFallback == true ? $0?.item.kind : nil }
    }

    /// Gösterilecek kartlar: önce ayet, sonra hadis.
    var cards: [ContentItem] {
        [verse, hadith].compactMap { $0 }
    }

    /// Favori yokken gösterilen küçük not.
    var fallbackNote: String? {
        switch fallbackKinds {
        case []: nil
        case [.verse]: "Favorilerinizde ayet yok; günün ayeti gösteriliyor."
        case [.hadith]: "Favorilerinizde hadis yok; günün hadisi gösteriliyor."
        default: "Henüz favoriniz yok; günün içeriği gösteriliyor."
        }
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
    /// Paylaşım metni: Türkçe metin, kaynak ve uygulamanın App Store bağlantısı.
    var shareText: String {
        AppLinks.withShareFooter("\(turkish)\n— \(reference)")
    }
}
