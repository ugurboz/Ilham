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
    #expect(ZikirmatikModel(store: store).state.count == 2)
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
@Test func changingTargetResetsCountAndPersists() {
    let store = makeStore()
    let model = ZikirmatikModel(store: store)
    model.increment()
    model.setTarget(99)
    #expect(model.state.count == 0)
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
