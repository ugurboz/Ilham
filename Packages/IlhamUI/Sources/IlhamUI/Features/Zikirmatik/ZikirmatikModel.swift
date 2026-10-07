import CoreKit
import Foundation
import Observation

/// Zikirmatik sayacı; her değişiklik App Group'a atomik yazılır.
@MainActor
@Observable
public final class ZikirmatikModel {
    public static let presetTargets = [33, 99, 100]
    public static let targetRange = 1...100_000

    public private(set) var state: ZikirState
    @ObservationIgnored private let store: AppGroupStore

    public init(store: AppGroupStore) {
        self.store = store
        state = store.load(ZikirState.self, from: ZikirState.fileName) ?? ZikirState()
    }

    /// Bir artırır. Tur tamamlandıysa `true` döner.
    @discardableResult
    public func increment() -> Bool {
        state.count += 1
        persist()
        return state.countInRound == 0
    }

    public func reset() {
        state.count = 0
        persist()
    }

    /// Hedefi değiştirir. Toplam sayı korunur; tur ve turdaki sayı yeni hedefe göre yeniden hesaplanır.
    /// Geçersiz değer yok sayılır.
    public func setTarget(_ target: Int) {
        guard Self.targetRange.contains(target), target != state.target else { return }
        state.target = target
        persist()
    }

    public var isCustomTarget: Bool { !Self.presetTargets.contains(state.target) }

    private func persist() {
        try? store.save(state, to: ZikirState.fileName)
    }
}
