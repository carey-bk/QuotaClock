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

    func testToneThresholdsAndPace() {
        XCTAssertEqual(QuotaTone(remaining: nil), .unknown)
        XCTAssertEqual(QuotaTone(remaining: .nan), .unknown)
        XCTAssertEqual(QuotaTone(remaining: 9.9), .critical)
        XCTAssertEqual(QuotaTone(remaining: 10), .caution)
        XCTAssertEqual(QuotaTone(remaining: 29.9), .caution)
        XCTAssertEqual(QuotaTone(remaining: 30), .normal)
        XCTAssertEqual(QuotaTone(remaining: 55, pace: .runsOut(now)), .caution)
        XCTAssertEqual(QuotaTone(remaining: 55, pace: .lastsUntilReset), .normal)
        XCTAssertEqual([QuotaTone.normal, .critical, .unknown, .caution].max(), .critical)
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
        XCTAssertEqual(tone(50, left: 12_000), .caution)
        XCTAssertEqual(tone(5, left: 12_000), .critical)
        XCTAssertEqual(MenuBarIndicator(snapshot: nil).tone, .unknown)
    }
}
