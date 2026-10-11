import Foundation
#if canImport(Network)
import Network
#endif

/// İnternet bağlantısının gelip gidişini bildirir. Kullanıcıya bir şey gösterilmez; yalnızca arka planda eşitleme için.
final class ConnectivityMonitor: @unchecked Sendable {
    #if canImport(Network)
    private let monitor = NWPathMonitor()
    #endif
    private let queue = DispatchQueue(label: "com.ugurboz.ilhamapp.connectivity")
    /// Yalnızca `queue` üzerinde okunur/yazılır.
    private var wasConnected: Bool?

    /// `onConnected`, bağlantı yokken tekrar geldiğinde ana iş parçacığında çağrılır (ilk durum bildirimi sayılmaz).
    init(onConnected: @escaping @MainActor @Sendable () -> Void) {
        #if canImport(Network)
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let connected = path.status == .satisfied
            defer { self.wasConnected = connected }
            guard connected, self.wasConnected == false else { return }
            Task { @MainActor in onConnected() }
        }
        monitor.start(queue: queue)
        #endif
    }

    deinit {
        #if canImport(Network)
        monitor.cancel()
        #endif
    }
}

extension AppModel {
    /// Çevrimdışı açılışta kayıtlı vakitlerle sessizce devam edilir; bağlantı gelince vakitler arka planda tazelenir.
    /// Uygulama hedefinden bir kez çağrılır (testlerde gerçek ağ durumu karışmasın diye `start()` içinde değil).
    public func startConnectivityMonitoring() {
        guard connectivityMonitor == nil else { return }
        connectivityMonitor = ConnectivityMonitor { [weak self] in
            Task { await self?.connectivityRestored() }
        }
    }

    /// Bağlantı geri geldi: son deneme başarısızsa, veri azaldıysa ya da hiç yoksa yenile.
    func connectivityRestored() async {
        guard hasStarted else { return }
        let noData: Bool
        if case .noData = displayState { noData = true } else { noData = false }
        guard refreshErrorMessage != nil || isDataStale || noData else { return }
        await refresh()
        await followLocationIfNeeded()
    }
}
