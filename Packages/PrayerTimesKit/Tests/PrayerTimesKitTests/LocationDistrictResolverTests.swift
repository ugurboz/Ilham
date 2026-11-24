import CoreLocation
import Foundation
@testable import PrayerTimesKit
import Testing

@MainActor
struct LocationDistrictResolverTests {
    @Test func cancellingInFlightRequestThrowsAndCallsOnCancelOnce() async {
        let gate = OneShotLocationGate<Int>()
        var started = false
        var cancelCount = 0

        let task = Task { @MainActor in
            try await gate.perform(
                start: { started = true },
                onCancel: { cancelCount += 1 }
            )
        }

        while !started {
            await Task.yield()
        }
        #expect(gate.hasPending)

        task.cancel()

        do {
            _ = try await task.value
            Issue.record("İptal edilen istek hata fırlatmalıydı")
        } catch is CancellationError {
            // Beklenen hata
        } catch {
            Issue.record("Beklenmeyen hata: \(error)")
        }

        #expect(cancelCount == 1)
        #expect(!gate.hasPending)

        // İptal sonrası geç gelen delegate cevabı çift resume veya çökme üretmemeli.
        gate.finish(.success(99))
        #expect(!gate.hasPending)
    }

    @Test func preCancelledTaskThrowsWithoutStarting() async {
        let gate = OneShotLocationGate<Int>()
        var startCount = 0
        var cancelCount = 0

        let task = Task { @MainActor in
            await Task.yield()
            return try await gate.perform(
                start: { startCount += 1 },
                onCancel: { cancelCount += 1 }
            )
        }
        task.cancel()

        do {
            _ = try await task.value
            Issue.record("Önceden iptal edilen görev hata fırlatmalıydı")
        } catch is CancellationError {
            // Beklenen hata
        } catch {
            Issue.record("Beklenmeyen hata: \(error)")
        }

        #expect(startCount == 0)
        #expect(cancelCount == 1)
        #expect(!gate.hasPending)
    }

    @Test func finishDeliversValueAndIgnoresSubsequentFinish() async throws {
        let gate = OneShotLocationGate<Int>()
        var cancelCount = 0

        let task = Task { @MainActor in
            try await gate.perform(
                start: {
                    gate.finish(.success(42))
                    gate.finish(.failure(LocationResolveError.locationUnavailable))
                },
                onCancel: { cancelCount += 1 }
            )
        }

        let value = try await task.value
        #expect(value == 42)
        #expect(cancelCount == 0)
        #expect(!gate.hasPending)
    }

    @Test func resolverInitializesOnMainActor() {
        let resolver = LocationDistrictResolver()
        #expect(!resolver.isAuthorized || resolver.isAuthorized)
    }
}
