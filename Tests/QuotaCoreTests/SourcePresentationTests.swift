import XCTest
@testable import QuotaCore

final class SourcePresentationTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func limit(_ id: String, _ name: String, _ remaining: Double, left: TimeInterval?, window: TimeInterval?, primary: Bool = false) -> LimitWindow {
        LimitWindow(id: id, displayName: name, remainingPercentage: remaining, resetAt: left.map(now.addingTimeInterval), windowDuration: window, isPrimary: primary)
    }
    private func provider(_ id: String = "codex", _ limits: [LimitWindow], state: ProviderHealthState = .healthy, age: TimeInterval = 10) -> ProviderQuota {
        var value = ProviderQuota(id: id, displayName: id == "claude-code" ? "Claude Code" : "Codex", planName: "Plus", limits: limits, lastUpdated: now.addingTimeInterval(-age))
        value.health = ProviderHealth(state: state, lastSuccess: now.addingTimeInterval(-age))
        return value
    }

    func testToneThresholds() {
        XCTAssertEqual(QuotaTone(remaining: nil), .unknown)
        XCTAssertEqual(QuotaTone(remaining: .nan), .unknown)
        XCTAssertEqual(QuotaTone(remaining: 9.9), .critical)
        XCTAssertEqual(QuotaTone(remaining: 10), .caution)
        XCTAssertEqual(QuotaTone(remaining: 29.9), .caution)
        XCTAssertEqual(QuotaTone(remaining: 30), .normal)
        XCTAssertEqual([QuotaTone.normal, .critical, .unknown, .caution].max(), .critical)
    }
    func testCountdownRoundsUpAndNeverGoesNegative() {
        func left(_ seconds: TimeInterval) -> String { QuotaFormat.countdown(to: now.addingTimeInterval(seconds), now: now) }
        XCTAssertEqual(left(5_400), "1h30min")
        XCTAssertEqual(left(46.5 * 3_600), "1d 22h")
        XCTAssertEqual(left(604_800), "7d")
        XCTAssertEqual(left(86_400), "1d")
        XCTAssertEqual(left(86_340), "23h59min")
        XCTAssertEqual(left(18_000), "5h")
        XCTAssertEqual(left(3_601), "1h1min")
        XCTAssertEqual(left(3_600), "1h")
        XCTAssertEqual(left(3_541), "1h")
        XCTAssertEqual(left(3_540), "59min")
        XCTAssertEqual(left(1), "1min")
        XCTAssertEqual(left(0), "0min")
        XCTAssertEqual(left(-500), "0min")
    }
    func testRowPrefersShortThenLongWindowAndWorstTone() {
        let value = SourcePresentation(provider("codex", [limit("w", "Weekly", 20, left: 400_000, window: 604_800),
            limit("s", "5-hour", 87, left: 17_900, window: 18_000, primary: true)]), now: now)
        XCTAssertEqual(value.rowWindows.map(\.id), ["s", "w"])
        XCTAssertEqual(value.headline, "87%")
        XCTAssertEqual(value.primaryWindowID, "s")
        XCTAssertEqual(value.tone, .caution)
        XCTAssertEqual(value.status, .live)
    }
    func testModelGridRowUsesTheHeadlineFamily() {
        let value = SourcePresentation(provider("antigravity", [limit("a", "Gemini 5h", 87, left: nil, window: 18_000),
            limit("b", "Gemini Weekly", 24, left: nil, window: 604_800), limit("c", "Claude/GPT 5h", 100, left: nil, window: 18_000),
            limit("d", "Claude/GPT Weekly", 90, left: nil, window: 604_800, primary: true)]), now: now)
        XCTAssertEqual(value.rowFamily, "Claude/GPT")
        XCTAssertEqual(value.rowWindows.map(\.id), ["c", "d"])
    }
    func testFixedColumnsNeverHoldAnotherPeriod() {
        func columns(_ limits: [LimitWindow]) -> [String?]? {
            SourcePresentation(provider("codex", limits), now: now).rowColumns.map { [$0.fiveHour?.id, $0.weekly?.id] }
        }
        let short = limit("s", "5-hour", 1, left: 9_000, window: 18_000), week = limit("w", "Weekly", 57, left: 400_000, window: 604_800, primary: true)
        let month = limit("m", "Monthly", 40, left: 900_000, window: 2_592_000, primary: true)
        // Both figures show, whichever is lower or comes first.
        XCTAssertEqual(columns([week, short]), ["s", "w"])
        XCTAssertEqual(columns([week]), [nil, "w"])
        XCTAssertEqual(columns([short]), ["s", nil])
        XCTAssertEqual(columns([month, limit("w", "Weekly", 57, left: 400_000, window: 604_800)]), [nil, "w"])
        XCTAssertNil(columns([month]))
        XCTAssertNil(columns([]))
    }
    func testOtherPoolsAppearOnceTheyAreUsed() {
        func source(_ other: Double) -> SourcePresentation {
            SourcePresentation(provider("antigravity", [limit("a", "Gemini 5h", 65, left: 9_000, window: 18_000, primary: true), limit("b", "Gemini Weekly", 71, left: 60_000, window: 604_800),
                limit("c", "Claude/GPT 5h", other, left: 9_000, window: 18_000), limit("d", "Claude/GPT Weekly", 100, left: 60_000, window: 604_800)]), now: now)
        }
        XCTAssertEqual(source(100).pools.map(\.name), ["Gemini"])
        XCTAssertEqual(source(80).pools.map(\.name), ["Gemini", "Claude/GPT"])
        XCTAssertEqual(source(80).pools[1].fiveHour?.id, "c"); XCTAssertEqual(source(80).pools[1].weekly?.id, "d")
        XCTAssertEqual(source(80).tightestWindow?.id, "a"); XCTAssertEqual(source(12).tightestWindow?.id, "c")
    }
    func testPoolsKeepOtherPeriodsAndExtraWindowsApart() {
        func pools(_ limits: [LimitWindow]) -> [QuotaPool] { SourcePresentation(provider("x", limits), now: now).pools }
        let session = limit("s", "Session", 40, left: 9_000, window: 18_000, primary: true), week = limit("w", "Weekly", 60, left: 60_000, window: 604_800)
        XCTAssertEqual(pools([session, week]).map { [$0.fiveHour?.id, $0.weekly?.id] }, [["s", "w"]])
        XCTAssertEqual(pools([session, week, limit("f", "Fable Weekly", 30, left: 60_000, window: 604_800)]).last?.weekly?.id, "f")
        XCTAssertEqual(pools([session, week, limit("f", "Fable Weekly", 100, left: 60_000, window: 604_800)]).count, 1)
        let month = pools([limit("m", "Monthly", 70, left: 900_000, window: 2_592_000, primary: true)])
        XCTAssertEqual(month.map { $0.others.map(\.id) }, [["m"]])
        XCTAssertEqual(pools([]), [])
    }
    func testTightestWindowPrefersOneInUse() {
        func tightest(_ limits: [LimitWindow]) -> String? { SourcePresentation(provider("codex", limits), now: now).tightestWindow?.id }
        let idle = limit("s", "5-hour", 100, left: 18_000, window: 18_000)
        XCTAssertEqual(tightest([idle, limit("w", "Weekly", 100, left: 400_000, window: 604_800)]), "w")
        XCTAssertEqual(tightest([idle, limit("w", "Weekly", 18, left: 400_000, window: 604_800)]), "w")
        XCTAssertEqual(tightest([limit("s", "5-hour", 30, left: 9_000, window: 18_000), limit("w", "Weekly", 60, left: 400_000, window: 604_800)]), "s")
        XCTAssertEqual(tightest([idle]), "s")
        XCTAssertNil(tightest([]))
    }
    func testClaudeLeadsWithSessionWindow() {
        let value = SourcePresentation(provider("claude-code", [limit("seven_day", "Weekly", 41, left: 1000, window: 604_800, primary: true),
            limit("five_hour", "Session", 63, left: 1000, window: 18_000)]), now: now)
        XCTAssertEqual(value.title, "Claude")
        XCTAssertEqual(value.headline, "63%")
        XCTAssertEqual(value.headlineLabel, "Session Remaining")
    }
    func testStatusSeparatesStaleSignInAndEmpty() {
        let limits = [limit("s", "5-hour", 40, left: 9_000, window: 18_000, primary: true)]
        XCTAssertEqual(SourcePresentation(provider("codex", limits, state: .stale, age: 4_000), now: now).status, .stale(now.addingTimeInterval(-4_000)))
        XCTAssertEqual(SourcePresentation(provider("codex", limits, state: .authenticationRequired), now: now).status, .signInRequired(now.addingTimeInterval(-10)))
        XCTAssertEqual(SourcePresentation(provider("codex", [], state: .authenticationRequired), now: now).status, .signInRequired(nil))
        XCTAssertEqual(SourcePresentation(provider("codex", []), now: now).status, .empty(reason: "No data yet"))
        // A stale figure must not be projected forward.
        XCTAssertNil(SourcePresentation(provider("codex", limits, state: .stale, age: 4_000), now: now).primary?.pace)
    }
    func testOneFailedReadingDoesNotMakeFreshFiguresOutdated() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        func source(_ state: ProviderHealthState, minutesAgo: Double?) -> SourcePresentation {
            var value = ProviderQuota(id: "codex", displayName: "Codex", planName: nil, limits: [LimitWindow(id: "5h", displayName: "5-hour", remainingPercentage: 40, resetAt: nil, isPrimary: true)], lastUpdated: now)
            value.health = ProviderHealth(state: state, lastSuccess: minutesAgo.map { now.addingTimeInterval(-$0 * 60) }, usingLastKnownGood: state == .stale)
            return SourcePresentation(value, now: now)
        }
        XCTAssertFalse(source(.healthy, minutesAgo: 2).isOutdated(at: now))
        XCTAssertTrue(source(.stale, minutesAgo: 2).isStale); XCTAssertFalse(source(.stale, minutesAgo: 2).isOutdated(at: now))
        XCTAssertTrue(source(.stale, minutesAgo: 20).isOutdated(at: now)); XCTAssertTrue(source(.stale, minutesAgo: nil).isOutdated(at: now))
        XCTAssertTrue(source(.healthy, minutesAgo: 20).isOutdated(at: now), "nothing was read for a while, whatever the last state was")
        XCTAssertTrue(source(.authenticationRequired, minutesAgo: 2).isOutdated(at: now), "figures no longer follow the account")
    }
    func testBalanceHasNoWindows() {
        var value = ProviderQuota(id: "deepseek", displayName: "DeepSeek", planName: nil, limits: [], lastUpdated: now,
                                  balances: [BalanceAmount(currency: "CNY", total: 5.3, granted: 0, toppedUp: 5.3)])
        value.health = ProviderHealth(state: .healthy, lastSuccess: now)
        let shown = SourcePresentation(value, now: now)
        XCTAssertEqual(shown.headlineLabel, "Balance")
        XCTAssertNotNil(shown.headline)
        XCTAssertTrue(shown.rowWindows.isEmpty)
        XCTAssertEqual(shown.tone, .unknown)
    }
    func testGroupingKeepsDisplayOrder() {
        let a = SourcePresentation(provider("codex", []), now: now), b = SourcePresentation(provider("claude-code", []), now: now)
        let groups = SourceGroup.grouping([a, b, a])
        XCTAssertEqual(groups.map(\.id), ["codex", "claude-code"])
        XCTAssertEqual(groups[0].sources.count, 2)
    }
    func testMenuBarToneFollowsTheSharedRule() {
        func tone(_ remaining: Double, left: TimeInterval) -> QuotaTone {
            MenuBarIndicator(snapshot: QuotaSnapshot(generatedAt: now, providers: [provider("codex", [limit("s", "5-hour", remaining, left: left, window: 18_000, primary: true)])]), now: now).tone
        }
        XCTAssertEqual(tone(50, left: 3_000), .normal)
        // Running out before the reset is reported in words, never by colour.
        XCTAssertEqual(tone(50, left: 12_000), .normal)
        XCTAssertEqual(tone(29, left: 3_000), .caution)
        XCTAssertEqual(tone(5, left: 12_000), .critical)
        XCTAssertEqual(MenuBarIndicator(snapshot: nil).tone, .unknown)
    }
}
