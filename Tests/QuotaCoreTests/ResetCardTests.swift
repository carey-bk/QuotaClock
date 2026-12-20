import XCTest
@testable import QuotaCore

/// Resets that services hand out. Codex was the first to do so, but nothing here may depend on it.
final class ResetCardTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func card(_ days: Double?) -> ResetCard { ResetCard(expiresAt: days.map { now.addingTimeInterval($0 * 86_400) }) }

    func testNoResetsLeaveNothingToDraw() {
        XCTAssertNil(UnusedResets(count: nil, cards: nil, now: now))
        XCTAssertNil(UnusedResets(count: 0, cards: nil, now: now))
        XCTAssertNil(UnusedResets(count: 0, cards: [], now: now))
        XCTAssertNil(UnusedResets(count: 1, cards: [card(-1)], now: now), "the only one has expired since")
        XCTAssertNil(UnusedResets(count: 0, cards: [card(3)], now: now), "the service's own count goes first")
    }
    func testSoonestComesFirstAndThoseWithoutAnEndLast() {
        let resets = UnusedResets(count: 4, cards: [card(9), card(nil), card(2), card(-1)], now: now)
        XCTAssertEqual(resets?.cards, [card(2), card(9), card(nil)])
        XCTAssertEqual(resets?.count, 3); XCTAssertEqual(resets?.undated, 0)
    }
    func testCountedResetsWithoutDetailsStillCount() {
        XCTAssertEqual(UnusedResets(count: 3, cards: nil, now: now)?.undated, 3)
        XCTAssertEqual(UnusedResets(count: 3, cards: [card(2)], now: now)?.undated, 2)
        XCTAssertEqual(UnusedResets(count: 3, cards: [card(2)], now: now)?.count, 3)
        // Figures saved by an older app know only the soonest one.
        let older = UnusedResets(count: 2, cards: nil, soonest: now.addingTimeInterval(86_400), now: now)
        XCTAssertEqual(older?.cards, [card(1)]); XCTAssertEqual(older?.undated, 1)
    }
    func testCodexAndClaudeTellOfEveryReset() throws {
        let codex = try CodexQuotaParser.parse(Data("""
        {"result":{"rateLimits":{"primary":{"usedPercent":10,"windowDurationMins":300}},"rateLimitResetCredits":{"availableCount":3,"credits":[
         {"status":"available","expiresAt":1800900000},{"status":"redeemed","expiresAt":1800100000},{"status":"available","expiresAt":1800500000},
         {"status":"available","expiresAt":null},{"status":"available","expiresAt":"soon"}]}}}
        """.utf8), at: now)
        XCTAssertEqual(codex.unusedResets(at: now)?.cards.map(\.expiresAt), [Date(timeIntervalSince1970: 1_800_500_000), Date(timeIntervalSince1970: 1_800_900_000), nil])
        let claude = try ClaudeQuotaParser.parse(Data("""
        {"five_hour":{"utilization":0},"cedar_ember":{"grants":[{"resets_left":2,"ends_at":"2030-01-01T00:00:00Z"},{"resets_left":1},{"resets_left":5,"ends_at":"2020-01-01T00:00:00Z"}]}}
        """.utf8), at: now)
        let end = ISO8601DateFormatter().date(from: "2030-01-01T00:00:00Z")
        XCTAssertEqual(claude.unusedResets(at: now)?.cards.map(\.expiresAt), [end, end, nil])
        XCTAssertEqual(claude.bankResetExpiresAt, end)
        let many = try ClaudeQuotaParser.parse(Data(#"{"five_hour":{"utilization":0},"cedar_ember":{"grants":[{"resets_left":900000000},{"resets_left":1}]}}"#.utf8), at: now)
        XCTAssertNil(many.resetCards, "an absurd number is counted, not listed"); XCTAssertEqual(many.bankResetCount, 900_000_001)
    }
    func testAServiceNobodyThoughtOfShowsItsResetsTheSameWay() throws {
        var product = ProductQuota(id: "brand-new.plan", providerID: "brand-new", displayName: "Plan",
                                   meters: [Meter(id: "w", displayName: "Weekly", kind: .percentageQuota, value: 40, updatedAt: now, reliability: .officialPublicAPI)], at: now)
        product.resetCards = [card(5), card(1)]
        var provider = ProviderQuota(id: "brand-new", displayName: "Brand New", planName: nil, limits: [], lastUpdated: now)
        provider.products = [product]
        let saved = try JSONDecoder().decode(ProviderQuota.self, from: JSONEncoder().encode(provider.selecting()))
        XCTAssertEqual(SourcePresentation(saved, now: now).resets?.cards, [card(1), card(5)])
        XCTAssertNil(SourcePresentation(ProviderQuota(id: "x", displayName: "X", planName: nil, limits: [], lastUpdated: now), now: now).resets)
    }
}
