// swiftlint:disable empty_count
// `count` burada zikir sayacının değeri, koleksiyon değil.
import CoreKit
import Foundation
@testable import IlhamUI
import Testing

@MainActor
@Test func zikirCountPersistsAcrossInstances() {
    let store = makeStore()
    let model = ZikirmatikModel(store: store)
    model.increment()
    model.increment()
    model.flush()
    #expect(ZikirmatikModel(store: store).state.count == 2)
}

@MainActor
@Test func rapidTapsAreSavedOnceAfterAShortDelay() async throws {
    let store = makeStore()
    let model = ZikirmatikModel(store: store)
    for _ in 0..<10 { model.increment() }
    #expect(ZikirmatikModel(store: store).state.count == 0) // henüz diske yazılmadı (her dokunuşta yazım yok)
    try await Task.sleep(for: ZikirmatikModel.saveDelay + .milliseconds(400))
    #expect(ZikirmatikModel(store: store).state.count == 10)
}

@MainActor
@Test func completingTargetReportsRound() {
    let model = ZikirmatikModel(store: makeStore())
    model.setTarget(3)
    #expect(model.increment() == false)
    #expect(model.increment() == false)
    #expect(model.increment() == true)
    #expect(model.state.rounds == 1)
    #expect(model.state.countInRound == 0)
    #expect(model.state.count == 3)
}

@MainActor
@Test func changingTargetKeepsCountAndRebasesRounds() {
    let store = makeStore()
    let model = ZikirmatikModel(store: store)
    model.setTarget(3)
    for _ in 0..<5 { model.increment() }
    #expect(model.state.rounds == 1)
    #expect(model.state.countInRound == 2)

    model.setTarget(33)
    #expect(model.state.count == 5) // veri kaybı yok
    #expect(model.state.rounds == 0)
    #expect(model.state.countInRound == 5)

    model.setTarget(2)
    #expect(model.state.count == 5)
    #expect(model.state.rounds == 2)
    #expect(model.state.countInRound == 1)
    #expect(ZikirmatikModel(store: store).state == ZikirState(count: 5, target: 2))
}

@MainActor
@Test func invalidTargetIgnoredAndCustomTargetPersists() {
    let store = makeStore()
    let model = ZikirmatikModel(store: store)
    model.setTarget(99)
    model.setTarget(0) // geçersiz
    #expect(model.state.target == 99)
    #expect(model.isCustomTarget == false)
    model.setTarget(500)
    #expect(model.isCustomTarget)
    #expect(ZikirmatikModel(store: store).state.target == 500)
}

@MainActor
@Test func resetClearsCount() {
    let store = makeStore()
    let model = ZikirmatikModel(store: store)
    model.increment()
    model.reset()
    #expect(ZikirmatikModel(store: store).state.count == 0)
}
// swiftlint:enable empty_count
