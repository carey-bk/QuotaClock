import XCTest
@testable import QuotaCore

final class BalanceCourseTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 8 * 3_600)!; return c }
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))! }
    private var now: Date { at(23, 12) }
    private func course(_ readings: [(Date, Double)], value: Double, readAt: Date? = nil) -> BalanceCourse {
        var history = QuotaHistory()
        for (at, value) in readings { history.append(QuotaHistoryPoint(at: at, value: value), to: "balance.CNY") }
        return BalanceCourse(history: history, meterID: "balance.CNY", value: value, readAt: readAt ?? now, now: now, calendar: calendar)
    }
    private func spent(_ course: BalanceCourse, _ day: Int) -> Double? { course.days.first { $0.date == at(day, 0) }?.spent }

    func testDropsAreSpendingAndRisesAreTopUps() {
        let course = course([(at(21, 9), 10), (at(21, 10), 9.5), (at(21, 11), 9.2), (at(22, 9), 9.2), (at(22, 10), 29.1), (at(22, 11), 28.6), (at(23, 0), 28.6)], value: 28.5)
        XCTAssertEqual(course.days.count, 90); XCTAssertEqual(course.days.last?.date, at(23, 0))
        XCTAssertEqual(spent(course, 21) ?? -1, 0.8, accuracy: 1e-9)
        XCTAssertEqual(spent(course, 22) ?? -1, 0.5, accuracy: 1e-9)
        XCTAssertEqual(spent(course, 23) ?? -1, 0.1, accuracy: 1e-9)
        XCTAssertNil(spent(course, 20), "nothing is known of the days before the first reading")
        XCTAssertEqual(course.topUps.map(\.at), [at(22, 10)])
        XCTAssertEqual(course.topUps.first?.amount ?? 0, 19.9, accuracy: 1e-9); XCTAssertEqual(course.topUps.first?.balance, 29.1)
        XCTAssertEqual(course.recordedSince, at(21, 9)); XCTAssertEqual(course.lastSpent, now)
        XCTAssertEqual(course.spent(last: 7) ?? 0, 1.4, accuracy: 1e-9)
        XCTAssertEqual(course.topUps(last: 1).count, 0); XCTAssertEqual(course.topUps(last: 2).count, 1)
        XCTAssertFalse(course.days.contains(where: \.isEstimated))
    }
    func testAnUnchangedBalanceIsKnownToHaveCostNothing() {
        let course = course([(at(18, 22, 28), 8.8), (at(19, 8), 8.8), (at(22, 9), 8.8)], value: 8.8)
        XCTAssertEqual((18...23).map { spent(course, $0) }, Array(repeating: 0, count: 6), "days without a reading between two equal ones included")
        XCTAssertNil(spent(course, 17))
        XCTAssertNil(course.lastSpent); XCTAssertNil(course.lasts(8.8)); XCTAssertEqual(course.mean(last: 7), 0)
        XCTAssertFalse(course.days.contains(where: \.isEstimated))
    }
    func testWhatWentOutUnseenIsDividedByTime() {
        let course = course([(at(20, 12), 10)], value: 7)
        XCTAssertEqual(spent(course, 20) ?? 0, 0.5, accuracy: 1e-9); XCTAssertEqual(spent(course, 21) ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(spent(course, 23) ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertEqual(course.days.filter(\.isEstimated).map(\.date), [at(20, 0), at(21, 0), at(22, 0), at(23, 0)])
        XCTAssertEqual(course.mean(last: 7) ?? 0, 1, accuracy: 1e-9); XCTAssertEqual(course.lasts(7) ?? 0, 7, accuracy: 1e-9)
        XCTAssertEqual(course.spent(last: 90) ?? 0, 3, accuracy: 1e-9, "dividing loses nothing")
    }
    func testMidnightAndCorrections() {
        let around = course([(at(22, 23, 30), 5), (at(23, 0), 4.9), (at(23, 0, 30), 4.7)], value: 4.7)
        XCTAssertEqual(spent(around, 22) ?? 0, 0.1, accuracy: 1e-9, "a reading at midnight closes the day before")
        XCTAssertEqual(spent(around, 23) ?? 0, 0.2, accuracy: 1e-9)
        let corrected = course([(at(23, 8), 5), (at(23, 9), 4.5), (at(23, 10), 4.52)], value: 4.52)
        XCTAssertTrue(corrected.topUps.isEmpty); XCTAssertEqual(spent(corrected, 23) ?? 0, 0.48, accuracy: 1e-9)
    }
    func testLittleOrOldDataPromisesNothing() {
        let empty = course([], value: 3)
        XCTAssertEqual(empty.recordedSince, now); XCTAssertEqual(empty.spent(last: 1), 0); XCTAssertNil(empty.mean(last: 7)); XCTAssertNil(empty.lasts(3))
        XCTAssertNil(course([(at(22, 20), 4)], value: 3).lasts(3), "less than two days say little about a week")
        let old = course([(at(19, 8), 4)], value: 3, readAt: at(20, 8))
        XCTAssertNil(spent(old, 21), "nothing is known since the last reading"); XCTAssertNil(old.spent(last: 1))
        let later = BalanceCourse(history: QuotaHistory(), meterID: "balance.CNY", value: 3, readAt: now.addingTimeInterval(60), now: now, calendar: calendar)
        XCTAssertNil(later.recordedSince); XCTAssertNil(later.spent(last: 90))
    }
    func testDaysOfUnequalLengthAreFollowed() {
        var berlin = Calendar(identifier: .gregorian); berlin.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let start = berlin.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 0))!, end = berlin.date(from: DateComponents(year: 2026, month: 10, day: 26, hour: 0))!
        var history = QuotaHistory(); history.append(QuotaHistoryPoint(at: start, value: 49), to: "m")
        let course = BalanceCourse(history: history, meterID: "m", value: 0, readAt: end, now: end, calendar: berlin)
        XCTAssertEqual(course.days.suffix(3).map { ($0.spent ?? -1).rounded() }, [24, 25, 0], "the day the clocks go back has 25 hours")
    }
}
