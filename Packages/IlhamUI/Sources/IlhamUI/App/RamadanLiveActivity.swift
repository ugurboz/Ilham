import Foundation
import PrayerTimesKit
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
import OSLog
#endif

/// Ramazan'da kilit ekranı ve Dynamic Island'daki sahur/iftar geri sayımı.
///
/// Uygulama her açılışta / arka plan yenilemesinde / ilçe değişince `sync` çağırır: hedefe 6 saatten az kaldıysa
/// geri sayım başlar ya da güncellenir, Ramazan değilse veya ayar kapalıysa kapanır. Push kullanılmaz.
/// Aktöre bağlı değildir: `Activity` değerleri Sendable olmadığından ana aktörden gönderilemez; iş, çağıranın
/// aktöründen bağımsız tek bir görevde yürür.
enum RamadanLiveActivity {
    /// Ayarlar'daki anahtar (cihaza özel tercih).
    static let enabledKey = "ilham.ramadanLiveActivity"

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    static func sync(state: PrayerDisplayState, districtName: String, now: Date) async {
        #if canImport(ActivityKit) && os(iOS)
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "IlhamDemoRamadanActivity") { return } // demo açıkken dokunma
        #endif
        var content: RamadanActivityContent?
        if case let .ready(_, schedule, _) = state, isEnabled {
            content = RamadanActivityPlanner.content(schedule: schedule, now: now)
        }
        await apply(content, districtName: districtName)
        #endif
    }

    #if DEBUG
    /// Görsel kontrol için (yalnızca DEBUG): `-IlhamDemoRamadanActivity 1` ile 2 saat sonra iftar varmış gibi.
    static func startDemoIfRequested(districtName: String) async {
        #if canImport(ActivityKit) && os(iOS)
        guard UserDefaults.standard.bool(forKey: "IlhamDemoRamadanActivity") else { return }
        let now = Date()
        let demo = RamadanActivityContent(phase: .iftar, fastDay: 12, start: now.addingTimeInterval(-4 * 3600),
                                          target: now.addingTimeInterval(2 * 3600 + 17 * 60), targetTime: "18:42")
        await apply(demo, districtName: districtName)
        #endif
    }
    #endif

    #if canImport(ActivityKit) && os(iOS)
    private static let logger = Logger(subsystem: "com.ugurboz.ilhamapp", category: "RamadanLiveActivity")

    private static func apply(_ content: RamadanActivityContent?, districtName: String) async {
        let running = Activity<RamadanActivityAttributes>.activities
        guard let content, ActivityAuthorizationInfo().areActivitiesEnabled else {
            for activity in running { await activity.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let update = ActivityContent(state: content, staleDate: RamadanActivityPlanner.staleDate(for: content))
        if let current = running.first(where: { $0.attributes.districtName == districtName }) {
            if current.content.state != content { await current.update(update) }
            for other in running where other.id != current.id { await other.end(nil, dismissalPolicy: .immediate) }
            return
        }
        for activity in running { await activity.end(nil, dismissalPolicy: .immediate) }
        do {
            _ = try Activity.request(attributes: RamadanActivityAttributes(districtName: districtName), content: update)
        } catch {
            logger.error("Ramazan geri sayımı başlatılamadı: \(String(describing: error), privacy: .public)")
        }
    }
    #endif
}
