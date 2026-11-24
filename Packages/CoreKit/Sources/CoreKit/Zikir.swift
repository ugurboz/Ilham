import Foundation
import Observation
import OSLog

/// Zikirmatik sayacının kalıcı durumu. iPhone ve Apple Watch aynı modeli kullanır (her cihaz kendi deposunda).
public struct ZikirState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "zikirmatik.json"

    /// Toplam çekilen zikir sayısı (turlar dahil).
    public var count: Int
    /// Bir turun hedefi (33, 99, 100 veya özel).
    public var target: Int

    public init(count: Int = 0, target: Int = 33) {
        self.count = count
        self.target = target
    }

    /// Tamamlanan tur sayısı.
    public var rounds: Int { target > 0 ? count / target : 0 }
    /// İçinde bulunulan turdaki sayı.
    public var countInRound: Int { target > 0 ? count % target : count }
    /// İçinde bulunulan turun ilerlemesi (0...1).
    public var progress: Double { target > 0 ? Double(countInRound) / Double(target) : 0 }
}

/// Zikirmatik sayacı. Sayım bellekte anında, diske kısa bir gecikmeyle (debounce) yazılır: art arda dokunuşlarda
/// (saatte Digital Crown ile saniyede birkaç kez) her seferinde atomik dosya yazımı pil ve akıcılık kaybıdır.
/// Hedef değişimi ve sıfırlama hemen yazılır; uygulama arka plana geçerken `flush()` çağrılmalıdır.
@MainActor
@Observable
public final class ZikirmatikModel {
    public static let presetTargets = [33, 99, 100]
    public static let targetRange = 1...100_000
    /// Son dokunuştan sonra diske yazmadan önce beklenen süre.
    public static let saveDelay: Duration = .milliseconds(600)

    public private(set) var state: ZikirState
    @ObservationIgnored private let store: AppGroupStore
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    private static let logger = Logger(subsystem: "com.ugurboz.ilhamapp", category: "Zikirmatik")

    public init(store: AppGroupStore) {
        self.store = store
        state = store.load(ZikirState.self, from: ZikirState.fileName) ?? ZikirState()
    }

    /// Bir artırır. Tur tamamlandıysa `true` döner.
    @discardableResult
    public func increment() -> Bool {
        state.count += 1
        scheduleSave()
        return state.countInRound == 0
    }

    public func reset() {
        state.count = 0
        flush()
    }

    /// Hedefi değiştirir. Toplam sayı korunur; tur ve turdaki sayı yeni hedefe göre yeniden hesaplanır.
    /// Geçersiz değer yok sayılır.
    public func setTarget(_ target: Int) {
        guard Self.targetRange.contains(target), target != state.target else { return }
        state.target = target
        flush()
    }

    public var isCustomTarget: Bool { !Self.presetTargets.contains(state.target) }

    /// Bekleyen yazımı hemen yapar (arka plana geçerken, sıfırlama ve hedef değişiminde).
    public func flush() {
        pendingSave?.cancel()
        pendingSave = nil
        persist()
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: Self.saveDelay)
            guard !Task.isCancelled else { return }
            self?.persist()
        }
    }

    private func persist() {
        do {
            try store.save(state, to: ZikirState.fileName)
        } catch {
            // Disk dolu ya da kapsayıcı erişilemez: sayım bellekte sürer, bir sonraki yazımda yeniden denenir.
            Self.logger.error("Zikir sayacı kaydedilemedi: \(String(describing: error), privacy: .public)")
        }
    }
}
