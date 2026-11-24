import Foundation
import OSLog
import PrayerTimesKit
#if canImport(WatchConnectivity) && os(iOS)
import WatchConnectivity
#endif

/// Saate bağlantı soyutlaması (testlerde sahtesi verilir).
@MainActor
protocol WatchSessioning: AnyObject {
    /// Eşleşmiş bir saat var ve İlham orada kurulu mu.
    var canSend: Bool { get }
    /// Son durumu saate bırakır (`updateApplicationContext`: saat uygulaması kapalıyken de ulaşır; yalnızca son
    /// gönderilen geçerlidir).
    func send(_ data: Data) throws
    /// Oturum etkinleşince ya da saat durumu değişince (eşleşme, kurulum) çağrılır.
    var onBecameReady: (@MainActor () -> Void)? { get set }
}

/// iPhone → Apple Watch vakit eşitlemesi. Saatin tek veri kaynağı budur.
///
/// Aynı içerik tekrar gönderilmez (saat pili); içerik aynı kalsa da 12 saatte bir tazelenir ki saattaki
/// "iPhone'dan güncellendi" yaşı anlamlı kalsın. Gönderim hiçbir zaman arayüzü bekletmez.
@MainActor
final class WatchSync {
    static let refreshInterval: TimeInterval = 12 * 60 * 60

    private let session: any WatchSessioning
    private(set) var lastSent: WatchPayload?
    private static let logger = Logger(subsystem: "com.ugurboz.ilhamapp", category: "WatchSync")

    init(session: any WatchSessioning) {
        self.session = session
    }

    /// Oturum hazır olunca güncel durumu göndermek için.
    func onReady(_ provide: @escaping @MainActor () -> (PrayerDisplayState, Date)) {
        session.onBecameReady = { [weak self] in
            let (state, now) = provide()
            self?.lastSent = nil // saat yeni kurulmuş/eşleşmiş olabilir: içerik aynı olsa da gönder
            self?.push(state: state, now: now)
        }
    }

    func push(state: PrayerDisplayState, now: Date) {
        guard session.canSend else { return }
        let payload = WatchPayload.make(from: state, now: now)
        if let lastSent, lastSent.hasSameContent(as: payload),
           now.timeIntervalSince(lastSent.generatedAt) < Self.refreshInterval {
            return
        }
        do {
            try session.send(payload.encoded())
            lastSent = payload
        } catch {
            Self.logger.error("Saate gönderilemedi: \(String(describing: error), privacy: .public)")
        }
    }

    /// Uygulamadaki gerçek oturum; saat desteklenmiyorsa (iPad, macOS testleri) `nil`.
    static func system() -> WatchSync? {
        #if canImport(WatchConnectivity) && os(iOS)
        guard WCSession.isSupported() else { return nil }
        return WatchSync(session: SystemWatchSession())
        #else
        return nil
        #endif
    }
}

#if canImport(WatchConnectivity) && os(iOS)
/// `WCSession` uyarlaması. Temsilci çağrıları arka plan kuyruğunda gelir; ana aktöre geçilerek işlenir.
@MainActor
final class SystemWatchSession: NSObject, WatchSessioning {
    var onBecameReady: (@MainActor () -> Void)?
    private let session = WCSession.default

    override init() {
        super.init()
        session.delegate = self
        session.activate()
    }

    var canSend: Bool {
        session.activationState == .activated && session.isPaired && session.isWatchAppInstalled
    }

    func send(_ data: Data) throws {
        try session.updateApplicationContext([WatchPayload.contextKey: data])
    }
}

extension SystemWatchSession: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: (any Error)?) {
        guard activationState == .activated else { return }
        Task { @MainActor in self.onBecameReady?() }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.onBecameReady?() }
    }

    /// Saat değişimi sürerken gönderim yapılmaz; `sessionDidDeactivate` sonrası yeniden etkinleşir.
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Kullanıcı başka bir saate geçti: yeni saat için oturum yeniden etkinleştirilir.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
#endif
