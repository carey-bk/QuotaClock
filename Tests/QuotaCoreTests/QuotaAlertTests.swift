import XCTest
@testable import QuotaCore

final class QuotaAlertTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private var all: QuotaAlertSettings { var s = QuotaAlertSettings(); s.low = true; s.runsOutEarly = true; s.reset = true; s.lowBalance = true; return s }
    private func snapshot(_ remaining: Double, at now: Date, reset: Date?, id: String = "claude-code", state: ProviderHealthState = .healthy) -> QuotaSnapshot {
        var provider = ProviderQuota(id: id, displayName: "X", planName: nil,
            limits: [LimitWindow(id: "five_hour", displayName: "Session", remainingPercentage: remaining, resetAt: reset, windowDuration: 18_000, isPrimary: true)], lastUpdated: now)
        provider.health = ProviderHealth(state: state, lastSuccess: now)
        return QuotaSnapshot(generatedAt: now, providers: [provider])
    }
    private func balance(_ total: Decimal, at now: Date) -> QuotaSnapshot {
        var provider = ProviderQuota(id: "deepseek", displayName: "DeepSeek", planName: nil, limits: [], lastUpdated: now, balances: [BalanceAmount(currency: "CNY", total: total)])
        provider.health = ProviderHealth(state: .healthy, lastSuccess: now)
        return QuotaSnapshot(generatedAt: now, providers: [provider])
    }

    func testLowAlertsOncePerCycle() {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(3_600)
        func step(_ value: Double, _ minute: Double, _ reset: Date?) -> [QuotaAlertDetector.Kind] {
            let now = start.addingTimeInterval(minute * 60)
            return detector.consume(snapshot(value, at: now, reset: reset), settings: all, now: now).map(\.kind)
        }
        XCTAssertEqual(step(60, 0, reset), [])
        XCTAssertEqual(step(19, 1, reset), [.low])
        XCTAssertEqual(step(18, 2, reset), [])
        XCTAssertEqual(step(21, 3, reset), []) // Inside the margin: still the same episode.
        XCTAssertEqual(step(15, 4, reset), [])
        // A new window announces itself once and can run low again.
        let next = reset.addingTimeInterval(18_000)
        XCTAssertEqual(step(99, 61, next), [.reset])
        XCTAssertEqual(step(98, 62, next.addingTimeInterval(1)), [])
        XCTAssertEqual(step(10, 200, next), [.low])
    }
    func testFirstReadingIsOnlyABaseline() {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(3_600)
        XCTAssertTrue(detector.consume(snapshot(5, at: start, reset: reset), settings: all, now: start).isEmpty)
        let later = start.addingTimeInterval(60)
        XCTAssertTrue(detector.consume(snapshot(4, at: later, reset: reset), settings: all, now: later).isEmpty)
    }
    func testDisabledAndMutedKindsStaySilentAndDoNotReplay() {
        var detector = QuotaAlertDetector(), settings = QuotaAlertSettings(); let reset = start.addingTimeInterval(3_600)
        func step(_ value: Double, _ minute: Double) -> [QuotaAlertDetector.Kind] {
            let now = start.addingTimeInterval(minute * 60)
            return detector.consume(snapshot(value, at: now, reset: reset), settings: settings, now: now).map(\.kind)
        }
        settings.reset = true
        XCTAssertEqual(step(60, 0), []); XCTAssertEqual(step(10, 1), [])
        settings.low = true
        XCTAssertEqual(step(9, 2), [])
        settings.mutedSources = ["claude-code"]; settings.lowThreshold = 50
        XCTAssertEqual(step(8, 3), [])
    }
    func testRaisingTheThresholdAlertsOnce() {
        var detector = QuotaAlertDetector(), settings = QuotaAlertSettings(); settings.low = true
        let reset = start.addingTimeInterval(3_600)
        func step(_ minute: Double) -> Int {
            let now = start.addingTimeInterval(minute * 60)
            return detector.consume(snapshot(40, at: now, reset: reset), settings: settings, now: now).count
        }
        XCTAssertEqual(step(0), 0)
        settings.lowThreshold = 50
        XCTAssertEqual(step(1), 1); XCTAssertEqual(step(2), 0)
    }
    func testPaceNeedsAClearMargin() {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(9_000)
        _ = detector.consume(snapshot(90, at: start, reset: reset), settings: all, now: start)
        let a = start.addingTimeInterval(60)
        // 48% left halfway through runs out only minutes early.
        XCTAssertTrue(detector.consume(snapshot(48, at: a, reset: reset), settings: all, now: a).isEmpty)
        let b = start.addingTimeInterval(120), events = detector.consume(snapshot(30, at: b, reset: reset), settings: all, now: b)
        XCTAssertEqual(events.map(\.kind), [.runsOutEarly])
        XCTAssertLessThan(events[0].date!, reset)
        let c = start.addingTimeInterval(180)
        XCTAssertTrue(detector.consume(snapshot(29, at: c, reset: reset), settings: all, now: c).isEmpty)
    }
    func testResetSurvivesMissingAndExpiredTimes() {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(60)
        _ = detector.consume(snapshot(40, at: start, reset: reset), settings: all, now: start)
        let a = start.addingTimeInterval(120)
        XCTAssertTrue(detector.consume(snapshot(40, at: a, reset: reset), settings: all, now: a).isEmpty)
        // Claude reports no reset time until the new session is first used.
        let b = start.addingTimeInterval(180)
        XCTAssertEqual(detector.consume(snapshot(100, at: b, reset: nil), settings: all, now: b).map(\.kind), [.reset])
        let c = start.addingTimeInterval(240)
        XCTAssertTrue(detector.consume(snapshot(99, at: c, reset: c.addingTimeInterval(17_990)), settings: all, now: c).isEmpty)
    }
    func testUnusedWindowsAndCodexStayQuietOnReset() {
        for (id, value) in [("claude-code", 100.0), ("codex", 40.0)] {
            var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(60)
            _ = detector.consume(snapshot(value, at: start, reset: reset, id: id), settings: all, now: start)
            let later = start.addingTimeInterval(120)
            XCTAssertTrue(detector.consume(snapshot(100, at: later, reset: reset.addingTimeInterval(18_000), id: id), settings: all, now: later).isEmpty, id)
        }
    }
    func testLongPastResetIsNotReplayedAfterALaunch() {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(60), later = start.addingTimeInterval(50_000)
        _ = detector.consume(snapshot(10, at: start, reset: reset), settings: all, now: start)
        let events = detector.consume(snapshot(12, at: later, reset: later.addingTimeInterval(9_000)), settings: all, now: later)
        XCTAssertEqual(events.map(\.kind), [.low]) // The new window is judged on its own.
    }
    func testUnhealthyReadingsAreIgnored() {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(3_600), later = start.addingTimeInterval(60)
        _ = detector.consume(snapshot(60, at: start, reset: reset), settings: all, now: start)
        XCTAssertTrue(detector.consume(snapshot(1, at: later, reset: reset, state: .stale), settings: all, now: later).isEmpty)
    }
    func testBalanceAlertsOnceAndRearmsAfterTopUp() {
        var detector = QuotaAlertDetector()
        func step(_ total: Decimal, _ minute: Double) -> [QuotaAlertDetector.Kind] {
            let now = start.addingTimeInterval(minute * 60)
            return detector.consume(balance(total, at: now), settings: all, now: now).map(\.kind)
        }
        XCTAssertEqual(step(5.3, 0), []); XCTAssertEqual(step(4.9, 1), [.lowBalance]); XCTAssertEqual(step(4.8, 2), [])
        XCTAssertEqual(step(55, 3), []); XCTAssertEqual(step(4, 4), [.lowBalance])
    }
    func testReadingsWithoutNewsAreNotSavedAgain() {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(200_000)
        func step(_ value: Double, _ minute: Double, _ reset: Date) -> [QuotaAlertDetector.Kind] {
            let now = start.addingTimeInterval(minute * 60)
            return detector.consume(snapshot(value, at: now, reset: reset), settings: all, now: now).map(\.kind)
        }
        XCTAssertEqual(step(60, 0, reset), []); let saved = detector
        XCTAssertTrue(saved.differs(from: QuotaAlertDetector()))
        XCTAssertEqual(step(60, 1, reset.addingTimeInterval(3)), []); XCTAssertFalse(detector.differs(from: saved), "only the time and a wavering reset")
        XCTAssertEqual(step(60, 1_441, reset), []); XCTAssertTrue(detector.differs(from: saved), "old readings are forgotten, so the time is written once a day")
        // After a restart the state as last saved gives the same alerts.
        detector = saved
        XCTAssertEqual(step(19, 2, reset), [.low]); XCTAssertTrue(detector.differs(from: saved))
    }
    func testStateAndSettingsSurviveARestart() throws {
        var detector = QuotaAlertDetector(); let reset = start.addingTimeInterval(3_600)
        _ = detector.consume(snapshot(60, at: start, reset: reset), settings: all, now: start)
        let a = start.addingTimeInterval(60)
        XCTAssertEqual(detector.consume(snapshot(10, at: a, reset: reset), settings: all, now: a).count, 1)
        var restored = try JSONDecoder().decode(QuotaAlertDetector.self, from: JSONEncoder().encode(detector))
        let b = start.addingTimeInterval(120)
        XCTAssertTrue(restored.consume(snapshot(9, at: b, reset: reset), settings: all, now: b).isEmpty)
        let partial = try JSONDecoder().decode(QuotaAlertSettings.self, from: Data(#"{"low":true,"lowThreshold":500}"#.utf8))
        XCTAssertTrue(partial.low); XCTAssertEqual(partial.lowThreshold, 90); XCTAssertFalse(partial.reset)
    }
}
