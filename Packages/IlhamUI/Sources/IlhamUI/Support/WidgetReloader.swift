import Foundation
#if canImport(WidgetKit) && os(iOS)
import WidgetKit
#endif

/// Widget zaman çizelgelerini yeniler. Uygulama öndeyken yapılan yenilemeler sistem bütçesinden düşmez.
enum WidgetReloader {
    /// Günün ayetini/hadisini gösteren widget'ların `kind`'ları (`Widgets/DailyContentWidget.swift`,
    /// `Widgets/PrayerTimesWidgets.swift` ile aynı olmalı).
    static let dailyContentKinds = ["DailyContentWidget", "VerseAndPrayerWidget"]

    /// Favoriler veya gösterim tercihi değişince günün içeriğini gösteren widget'lar yeniden seçsin.
    static func reloadDailyContent() {
        #if canImport(WidgetKit) && os(iOS)
        for kind in dailyContentKinds { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
        #endif
    }
}
