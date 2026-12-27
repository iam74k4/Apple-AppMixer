import XCTest
@testable import Mixaround

final class ReviewPromptTests: XCTestCase {

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }()

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func used(days: Int) -> ReviewPrompt {
        var prompt = ReviewPrompt()
        for day in 1...days { prompt.recordAdjustment(on: date(day), calendar: calendar) }
        return prompt
    }

    func testSameDayCountsOnce() {
        var prompt = ReviewPrompt()
        prompt.recordAdjustment(on: date(1, hour: 0), calendar: calendar)
        prompt.recordAdjustment(on: date(1, hour: 23), calendar: calendar)
        XCTAssertEqual(prompt.days, 1)
        prompt.recordAdjustment(on: date(2, hour: 0), calendar: calendar)
        XCTAssertEqual(prompt.days, 2)
    }

    func testDaysNeedNotBeConsecutive() {
        var prompt = ReviewPrompt()
        for day in [1, 3, 10, 11, 28] { prompt.recordAdjustment(on: date(day), calendar: calendar) }
        XCTAssertTrue(prompt.shouldAsk(version: "1.2.1", isShowing: true, hasTrouble: false))
    }

    func testDoesNotAskNewUsers() {
        let prompt = used(days: ReviewPrompt.requiredDays - 1)
        XCTAssertFalse(prompt.shouldAsk(version: "1.2.1", isShowing: true, hasTrouble: false))
    }

    func testAsksOncePerVersion() {
        var prompt = used(days: ReviewPrompt.requiredDays)
        XCTAssertTrue(prompt.shouldAsk(version: "1.2.1", isShowing: true, hasTrouble: false))
        prompt.markAsked(version: "1.2.1")
        XCTAssertFalse(prompt.shouldAsk(version: "1.2.1", isShowing: true, hasTrouble: false))
        XCTAssertTrue(prompt.shouldAsk(version: "1.3.0", isShowing: true, hasTrouble: false))
    }

    func testDoesNotAskWhileClosedOrInTrouble() {
        let prompt = used(days: ReviewPrompt.requiredDays)
        XCTAssertFalse(prompt.shouldAsk(version: "1.2.1", isShowing: false, hasTrouble: false))
        XCTAssertFalse(prompt.shouldAsk(version: "1.2.1", isShowing: true, hasTrouble: true))
    }

    func testSurvivesSaving() throws {
        var prompt = used(days: 6)
        prompt.markAsked(version: "1.2.1")
        let data = try JSONEncoder().encode(prompt)
        XCTAssertEqual(try JSONDecoder().decode(ReviewPrompt.self, from: data), prompt)
    }
}
