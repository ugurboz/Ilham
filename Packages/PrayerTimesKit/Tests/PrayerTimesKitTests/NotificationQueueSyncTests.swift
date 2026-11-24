import Foundation
@testable import PrayerTimesKit
import Testing

/// Sistemi taklit eder: en yakın `capacity` bildirimi tutar, işlem sırasını kaydeder.
private actor FakeCenter: PendingNotificationCenter {
    enum Op: Equatable { case add(String), remove([String]) }
    private(set) var queue: [String: (date: Date, fingerprint: String)] = [:]
    private(set) var ops: [Op] = []
    /// Her işlemden sonra kuyrukta kalan sayı (hiç boşalmadığını görmek için).
    private(set) var sizes: [Int] = []
    let capacity: Int

    init(capacity: Int = 64) { self.capacity = capacity }

    func seed(_ notifications: [PlannedNotification]) {
        for item in notifications {
            queue[item.identifier] = (item.fireDate, NotificationQueueSync.fingerprint(of: item))
        }
    }

    func pendingFingerprints() async -> [String: String] { queue.mapValues(\.fingerprint) }

    func add(_ notification: PlannedNotification, fingerprint: String) async throws {
        ops.append(.add(notification.identifier))
        queue[notification.identifier] = (notification.fireDate, fingerprint)
        if queue.count > capacity { // iOS: en yakın 64 kalır
            let keep = queue.sorted { $0.value.date < $1.value.date }.prefix(capacity).map(\.key)
            queue = queue.filter { keep.contains($0.key) }
        }
        sizes.append(queue.count)
    }

    func remove(identifiers: [String]) async {
        ops.append(.remove(identifiers))
        identifiers.forEach { queue[$0] = nil }
        sizes.append(queue.count)
    }
}

private let base = Date(timeIntervalSince1970: 2_000_000_000)

private func note(_ index: Int, title: String = "Öğle") -> PlannedNotification {
    PlannedNotification(identifier: "ilham.ogle.\(index)", fireDate: base.addingTimeInterval(Double(index) * 3600),
                        title: title, body: "")
}

@Test func unchangedQueueDoesNothing() async throws {
    let center = FakeCenter()
    let desired = (1...10).map { note($0) }
    await center.seed(desired)
    try await NotificationQueueSync.apply(desired, to: center, now: base)
    #expect(await center.ops.isEmpty)
}

@Test func rollingForwardAddsBeforeRemoving() async throws {
    let center = FakeCenter()
    await center.seed((1...10).map { note($0) })
    let desired = (3...12).map { note($0) }
    try await NotificationQueueSync.apply(desired, to: center, now: base)
    let ops = await center.ops
    #expect(ops == [.add("ilham.ogle.11"), .add("ilham.ogle.12"), .remove(["ilham.ogle.1", "ilham.ogle.2"])])
    #expect(await center.sizes.allSatisfy { $0 >= 10 }) // kuyruk hiçbir an boşalmadı
    #expect(Set(await center.queue.keys) == Set(desired.map(\.identifier)))
}

@Test func changedContentIsReplacedInPlace() async throws {
    let center = FakeCenter()
    await center.seed([note(1), note(2)])
    try await NotificationQueueSync.apply([note(1), note(2, title: "Öğle (yeni ses)")], to: center, now: base)
    #expect(await center.ops == [.add("ilham.ogle.2")])
}

@Test func additionsDroppedByTheSystemLimitAreRetried() async throws {
    let center = FakeCenter(capacity: 5)
    await center.seed((1...5).map { note($0) })
    let desired = (4...8).map { note($0) }
    try await NotificationQueueSync.apply(desired, to: center, now: base)
    #expect(Set(await center.queue.keys) == Set(desired.map(\.identifier)))
}

@Test func pastNotificationsAreNotScheduled() async throws {
    let center = FakeCenter()
    try await NotificationQueueSync.apply([note(1), note(2)], to: center, now: base.addingTimeInterval(1.5 * 3600))
    #expect(Set(await center.queue.keys) == ["ilham.ogle.2"])
}
