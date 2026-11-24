import ContentKit
import Foundation
import PrayerTimesKit

/// `contentItems`'tan türeyen ve her bildirim kararında / her tuşta yeniden hesaplanması pahalı değerler.
/// Kayıt listesi değişince atılır (bkz. `AppModel.contentItems`).
struct ContentDerivedCache {
    /// Ayet, hadis ve dualar üzerinde arama dizini.
    let searchIndex: ContentSearchIndex
    /// Vakit bildirimine eklenebilecek kısa metinler.
    let notificationSnippets: [String]
    /// Dini güne özel bildirim metni.
    let religiousSnippets: [ReligiousDay: String]

    init(items: [ContentItem]) {
        searchIndex = ContentSearchIndex(items: ContentCorpus.all(items))
        notificationSnippets = AppModel.notificationSnippets(from: items)
        religiousSnippets = ReligiousDayContent.snippets(from: items)
    }
}

extension AppModel {
    var derivedContent: ContentDerivedCache {
        if let contentCache { return contentCache }
        let cache = ContentDerivedCache(items: contentItems)
        contentCache = cache
        return cache
    }
}
