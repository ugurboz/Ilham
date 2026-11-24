import ContentKit
import Foundation
import OSLog
#if canImport(WidgetKit)
import WidgetKit
#endif

extension AppModel {
    static let hiddenPinnedKey = "ilham.pinned.hidden"
    private static let pinnedLogger = Logger(subsystem: "com.ugurboz.ilhamapp", category: "Pinned")

    /// Bugün ekranında gösterilecek sabitlenmiş mesaj (kullanıcı bugün gizlediyse yok).
    public func visiblePinnedMessage(at date: Date) -> PinnedMessage? {
        guard let message = pinnedFeed.active(on: .app, at: date) else { return nil }
        return hiddenPinnedKeys.contains(Self.hiddenKey(for: message, on: date)) ? nil : message
    }

    /// "Bugün gizle": yalnızca bu cihazda, bu gün için; mesaj güncellenirse (yeni revizyon) yeniden görünür.
    public func hidePinnedForToday(_ message: PinnedMessage) {
        let date = now()
        let today = DailyGoalModel.key(for: date)
        // Eski günlerin kayıtları atılır; liste büyümez.
        var keys = hiddenPinnedKeys.filter { $0.hasSuffix("#\(today)") }
        keys.insert(Self.hiddenKey(for: message, on: date))
        hiddenPinnedKeys = keys
        UserDefaults.standard.set(Array(keys), forKey: Self.hiddenPinnedKey)
    }

    /// Feed'i yeniler (en sık 15 dakikada bir; `force` ile hemen). Değiştiyse widget'lar yeniden çizilir.
    func refreshPinned(force: Bool = false) async {
        do {
            let changed = try await pinnedRepository.refresh(now: now(), force: force)
            pinnedFeed = pinnedRepository.feed
            if changed {
                #if canImport(WidgetKit) && os(iOS)
                WidgetCenter.shared.reloadAllTimelines()
                #endif
            }
        } catch {
            // Çevrimdışı ya da sunucu hatası: önbellekteki mesajlar gösterilmeye devam eder.
            Self.pinnedLogger.notice("Sabitlenmiş mesajlar yenilenemedi: \(String(describing: error), privacy: .public)")
        }
    }

    private static func hiddenKey(for message: PinnedMessage, on date: Date) -> String {
        "\(message.id)#\(message.revision)#\(DailyGoalModel.key(for: date))"
    }
}
