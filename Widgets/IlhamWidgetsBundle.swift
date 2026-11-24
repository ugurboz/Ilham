import SwiftUI
import WidgetKit

@main
struct IlhamWidgetsBundle: WidgetBundle {
    var body: some Widget {
        NextPrayerWidget()
        TodayTimesWidget()
        ImsakIftarWidget()
        DailyContentWidget()
        VerseAndPrayerWidget()
        RamadanLiveActivityWidget()
    }
}
