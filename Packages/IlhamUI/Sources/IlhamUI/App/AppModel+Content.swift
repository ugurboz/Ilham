import ContentKit
import Foundation
import PrayerTimesKit

extension AppModel {
    /// "Ana ekranda ve widget'ta gösterilecek içerik" tercihini kaydeder ve widget'ı yeniler.
    public func setContentDisplaySource(_ source: ContentDisplayPreference.Source) {
        guard source != contentDisplayPreference.source else { return }
        let preference = ContentDisplayPreference(source: source)
        contentDisplayPreference = preference
        store.saveReporting(preference, to: ContentDisplayPreference.fileName)
        WidgetReloader.reloadDailyContent()
    }

    /// Verilen gün için "Bugün" kartları (tercih ve favorilere göre; widget ile aynı seçim).
    func dailySelection(on date: Date) -> DailyContentSelection {
        DailyContentSelection(
            items: contentItems,
            date: date,
            favoriteIDs: favorites.ids,
            source: contentDisplayPreference.source,
            picker: DailyContentPicker(timeZone: dayCalendar.timeZone)
        )
    }

    /// Gün anahtarları ve gece yarısı için seçili ilçenin takvimi; vakit tablosu yokken (ilk açılış, bakım) Türkiye.
    public var dayCalendar: DayCalendar {
        guard case let .ready(_, schedule, _) = displayState else { return .turkey }
        return schedule.dayCalendar(at: now())
    }
}

extension ContentDisplayPreference.Source {
    /// Ayarlar'daki seçenek adı.
    var title: String {
        switch self {
        case .daily: "Rastgele (günlük)"
        case .favorites: "Favorilerimden"
        }
    }
}
