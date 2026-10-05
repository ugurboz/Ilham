import Foundation
import Testing
@testable import ContentKit

private let items = (1...5).map {
    ContentItem(id: "v\($0)", kind: .verse, arabic: nil, turkish: "Meal \($0)", reference: "Ref \($0)", attribution: "test")
}

private func istanbul(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current
    return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
}

@Test func sameDaySameItem() {
    let picker = DailyContentPicker()
    #expect(picker.pick(from: items, on: istanbul(2026, 10, 5, 1)) == picker.pick(from: items, on: istanbul(2026, 10, 5, 23)))
}

@Test func nextDayDifferentItem() {
    let picker = DailyContentPicker()
    #expect(picker.pick(from: items, on: istanbul(2026, 10, 5, 12)) != picker.pick(from: items, on: istanbul(2026, 10, 6, 12)))
}

@Test func orderIndependent() {
    let picker = DailyContentPicker()
    let date = istanbul(2026, 10, 5, 12)
    #expect(picker.pick(from: items, on: date) == picker.pick(from: items.reversed(), on: date))
}

@Test func emptyReturnsNil() {
    #expect(DailyContentPicker().pick(from: [], on: Date()) == nil)
}
