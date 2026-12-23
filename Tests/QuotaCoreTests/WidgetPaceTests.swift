import XCTest
@testable import QuotaCore

final class WidgetPaceTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_798_000_000)

    func testPicturesAheadCoverEveryMinuteUntilTheNextReload() {
        let minutes = WidgetPace.minutesAhead
        XCTAssertEqual(minutes, minutes.sorted()); XCTAssertEqual(Set(minutes).count, minutes.count)
        XCTAssertEqual(Array(minutes.prefix(Int(WidgetPace.longest / 60) + 1)), Array(0...Int(WidgetPace.longest / 60)))
        XCTAssertEqual(minutes.last, 120)
        XCTAssertLessThan(minutes.count, 20, "each one is drawn in every appearance")
    }
    func testMovingFiguresWaitAndASourceThatComesDoesNot() {
        XCTAssertEqual(WidgetPace.due(after: now.addingTimeInterval(-20), now: now, urgent: true), now.addingTimeInterval(1.5))
        XCTAssertEqual(WidgetPace.due(after: now.addingTimeInterval(-20), now: now, urgent: false), now.addingTimeInterval(160))
        // After a while without a change, only long enough for the other sources to be read as well.
        XCTAssertEqual(WidgetPace.due(after: now.addingTimeInterval(-900), now: now, urgent: false), now.addingTimeInterval(10))
        XCTAssertEqual(WidgetPace.due(after: .distantPast, now: now, urgent: false), now.addingTimeInterval(10))
    }
    private func snapshot(_ used: Double, ids: [String] = ["codex"], read: TimeInterval = 0, reset: TimeInterval = 9_000) -> QuotaSnapshot {
        let providers = ids.map { id in
            ProviderQuota(id: id, displayName: id, planName: nil,
                          limits: [LimitWindow(id: "primary", displayName: "5-hour", remainingPercentage: 100 - used, resetAt: now.addingTimeInterval(reset), windowDuration: 18_000, isPrimary: true)], lastUpdated: now.addingTimeInterval(read))
        }
        return QuotaSnapshot(generatedAt: now.addingTimeInterval(read), providers: providers)
    }
    func testAnotherReadingWithoutANewFigureChangesNothing() {
        XCTAssertEqual(WidgetFigures(snapshot(40), now: now), WidgetFigures(snapshot(40.2, read: 60), now: now))
    }
    func testOnlyWhatIsSeenAtAGlanceIsUrgent() {
        let before = WidgetFigures(snapshot(40), now: now)
        let moved = WidgetFigures(snapshot(43), now: now)
        XCTAssertNotEqual(moved, before); XCTAssertFalse(moved.isUrgent(since: before))
        XCTAssertTrue(WidgetFigures(snapshot(85), now: now).isUrgent(since: before), "a quota that turns orange")
        XCTAssertTrue(WidgetFigures(snapshot(40, ids: ["codex", "claude-code"]), now: now).isUrgent(since: before), "a source that came")
        XCTAssertTrue(before.isUrgent(since: nil))
    }
}
