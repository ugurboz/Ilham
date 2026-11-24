import ContentKit
import Foundation
@testable import IlhamUI
import PrayerTimesKit
import Testing

@MainActor
struct DerivedStateTests {
    @Test func goalChangeNotifiesOnlyWhenCompletionFlips() {
        let now = PrayerSchedule.makeDate(day: "2026-10-09", time: "12:00", timeZone: PrayerSchedule.turkeyTimeZone) ?? .now
        let goal = DailyGoalModel(store: makeStore(), now: { now })
        var calls = 0
        goal.onChange = { calls += 1 }
        goal.toggle(.ogle)      // vakit işareti: kuyruk değişmez
        goal.toggle(.verse)     // yarım gün
        #expect(calls == 0)
        goal.toggle(.hadith)    // gün tamamlandı
        #expect(calls == 1)
        goal.toggle(.ikindi)
        #expect(calls == 1)
        goal.toggle(.hadith)    // tamamlanma geri alındı
        #expect(calls == 2)
    }

    @Test func contentCacheFollowsContentItems() {
        let model = makeModel()
        let first = ContentItem(id: "h-1", kind: .hadith, arabic: nil, turkish: "Sabır güzeldir.", reference: "Buhârî, 1",
                                attribution: "test")
        model.contentItems = [first]
        #expect(model.derivedContent.searchIndex.search("sabir").map(\.id).contains("h-1"))
        let second = ContentItem(id: "h-2", kind: .hadith, arabic: nil, turkish: "Şükür.", reference: "Buhârî, 2",
                                 attribution: "test")
        model.contentItems = [second]
        #expect(!model.derivedContent.searchIndex.search("sabir").map(\.id).contains("h-1"))
        #expect(model.derivedContent.notificationSnippets == AppModel.notificationSnippets(from: [second]))
    }
}
