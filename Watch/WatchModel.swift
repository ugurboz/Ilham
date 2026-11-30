import CoreKit
import Foundation
import Observation
import OSLog
import PrayerTimesKit
import WatchConnectivity
import WidgetKit

/// Saatin tek veri kaynağı: iPhone'dan gelen `WatchPayload`. Saat ağa çıkmaz.
///
/// Gelen paket saatin kendi App Group deposuna yazılır (komplikasyonlar oradan okur) ve komplikasyonlar
/// yeniden yüklenir. WCSession çağrıları arka planda gelir; çözme orada yapılır, yalnızca sonuç ana aktöre geçer.
@MainActor
@Observable
final class WatchModel {
    private(set) var payload: WatchPayload?
    let zikirmatik: ZikirmatikModel

    @ObservationIgnored private let store: AppGroupStore
    @ObservationIgnored private let receiver = ContextReceiver()
    private static let logger = Logger(subsystem: "com.ugurboz.ilhamapp.watchkitapp", category: "WatchModel")

    init(store: AppGroupStore = AppGroupStore()) {
        self.store = store
        payload = store.load(WatchPayload.self, from: WatchPayload.fileName)
        zikirmatik = ZikirmatikModel(store: store)
        receiver.onPayload = { [weak self] payload in self?.apply(payload) }
        receiver.activate()
    }

    func displayState(at now: Date) -> PrayerDisplayState {
        payload?.displayState(at: now) ?? .noData
    }

    /// iPhone'dan son güncellemenin üzerinden geçen süre; 2 günden azsa gösterilmez.
    func staleness(at now: Date) -> TimeInterval? {
        guard let generatedAt = payload?.generatedAt else { return nil }
        let age = now.timeIntervalSince(generatedAt)
        return age > 2 * 24 * 60 * 60 ? age : nil
    }

    private func apply(_ newPayload: WatchPayload) {
        if let payload, payload.hasSameContent(as: newPayload), payload.generatedAt >= newPayload.generatedAt { return }
        payload = newPayload
        do {
            try store.save(newPayload, to: WatchPayload.fileName)
        } catch {
            Self.logger.error("Paket kaydedilemedi: \(String(describing: error), privacy: .public)")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// WCSession temsilcisi. Paket arka planda çözülür, ana aktöre yalnızca hazır değer geçer.
private final class ContextReceiver: NSObject, WCSessionDelegate, @unchecked Sendable {
    /// Yalnızca ana aktörde atanır ve çağrılır.
    @MainActor var onPayload: ((WatchPayload) -> Void)?
    private static let logger = Logger(subsystem: "com.ugurboz.ilhamapp.watchkitapp", category: "ContextReceiver")

    @MainActor func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: (any Error)?) {
        // Saat uygulaması kapalıyken gelen son durum burada bekler.
        handle(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }

    private func handle(_ context: [String: Any]) {
        guard let data = context[WatchPayload.contextKey] as? Data else { return }
        do {
            let payload = try WatchPayload.decode(data)
            Task { @MainActor in self.onPayload?(payload) }
        } catch {
            Self.logger.error("Paket çözülemedi: \(String(describing: error), privacy: .public)")
        }
    }
}
