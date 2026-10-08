import Foundation
#if canImport(WidgetKit) && os(iOS)
import WidgetKit
#endif

/// Widget zaman çizelgelerini yeniler. Uygulama öndeyken yapılan yenilemeler sistem bütçesinden düşmez.
enum WidgetReloader {
    /// `Widgets/DailyContentWidget.swift` içindeki `kind` ile aynı olmalı.
    static let dailyContentKind = "DailyContentWidget"

    /// Favoriler veya gösterim tercihi değişince "Günün Ayeti" widget'ı yeniden seçsin.
    static func reloadDailyContent() {
        #if canImport(WidgetKit) && os(iOS)
        WidgetCenter.shared.reloadTimelines(ofKind: dailyContentKind)
        #endif
    }
}
