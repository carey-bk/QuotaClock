import XCTest
@testable import QuotaCore

final class DeepSeekLocalUsageTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!; return c }
    private var now: Date { ISO8601DateFormatter().date(from: "2026-09-27T12:00:00Z")! }
    private func data(model: String = "deepseek-v4-flash", input: Any = 100, day: String = "2026-09-27") throws -> Data {
        try JSONSerialization.data(withJSONObject: ["version": 1, "days": [day: ["deepseek-official": [model: ["inputTokens": input, "outputTokens": 20, "cacheReadTokens": 200, "cacheWriteTokens": 30, "reasoningTokens": 15, "cost": 0.0012]], "other-provider": ["model": ["inputTokens": 999999]]]]])
    }
    func testTokensExcludeReasoningDoubleCountAndOtherProviders() throws {
        let meters = try DeepSeekLocalUsage.meters(data: data(), at: now, calendar: calendar)
        XCTAssertEqual(meters.count, 2)
        XCTAssertEqual(meters[0].value, 350)
        XCTAssertEqual(NSDecimalNumber(decimal: meters[1].value).doubleValue, 0.0012, accuracy: 1e-12)
        XCTAssertEqual(meters[1].currency, "CNY")
        XCTAssertFalse(meters[0].primaryEligible)
        XCTAssertEqual(meters[0].resetAt, ISO8601DateFormatter().date(from: "2026-09-27T16:00:00Z"))
    }
    func testMissingTodayIsUnknownNotZeroAndResetsAtLocalMidnight() throws {
        XCTAssertTrue(try DeepSeekLocalUsage.meters(data: data(day: "2026-09-26"), at: now, calendar: calendar).isEmpty)
        let midnight = ISO8601DateFormatter().date(from: "2026-09-27T16:00:00Z")!
        XCTAssertTrue(try DeepSeekLocalUsage.meters(data: data(), at: midnight, calendar: calendar).isEmpty)
    }
    func testUnverifiedModelPriceIsNotPresentedAsCost() throws {
        for model in ["deepseek-v4-pro", "unknown-model"] {
            let meters = try DeepSeekLocalUsage.meters(data: data(model: model), at: now, calendar: calendar)
            XCTAssertEqual(meters.map(\.id), ["local.today.tokens"])
            XCTAssertEqual(meters[0].value, 350)
        }
    }
    func testMalformedTokensDoNotBecomeUsage() throws {
        for input: Any in [-1, true, 1.5, "100", 1e25] {
            XCTAssertThrowsError(try DeepSeekLocalUsage.meters(data: data(input: input), at: now, calendar: calendar))
        }
    }
    func testTheWholeLedgerBecomesAHistoryOnce() async throws {
        let row = { (input: Any, cost: Double) -> [String: Any] in ["inputTokens": input, "outputTokens": 20, "cacheReadTokens": 200, "cacheWriteTokens": 30, "reasoningTokens": 15, "cost": cost] }
        let days: [String: Any] = ["2026-09-20": ["deepseek-official": ["deepseek-v4-flash": row(100, 1.5), "deepseek-flash": row(50, 0.25)]],
                                   "2026-09-22": ["deepseek-official": ["deepseek-flash": row(-1, 3)]], "2026-09-23": ["other-provider": ["model": row(1, 1)]]]
        let data = try JSONSerialization.data(withJSONObject: ["version": 1, "days": days])
        let scan = try DeepSeekLocalUsage.scan(data)
        XCTAssertEqual(scan.days, ["2026-09-20": ["deepseek-v4-flash": 350, "deepseek-flash": 300]], "a day that cannot be read is left out, and so are other services")
        XCTAssertEqual(scan.cacheReads, ["2026-09-20": 400])
        XCTAssertTrue(scan.costs.isEmpty, "yuan are no dollars")
        XCTAssertEqual(try DeepSeekLocalUsage.spent(data, since: "2026-01-01") ?? 0, 4.75, accuracy: 1e-9)
        XCTAssertEqual(try DeepSeekLocalUsage.spent(data, since: "2026-09-21") ?? 0, 3, accuracy: 1e-9)
        XCTAssertNil(try DeepSeekLocalUsage.spent(data, since: "2026-09-24"))
        XCTAssertNil(try DeepSeekLocalUsage.spent(self.data(model: "deepseek-v4-pro"), since: "2026-01-01"), "its price for Pro is outdated")

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ledger-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let ledger = folder.appendingPathComponent("ledger.json"); try data.write(to: ledger)
        let store = TokenActivityStore(url: folder.appendingPathComponent("tokens.json"), calendar: calendar, ledger: ledger)
        var read = await store.readLogs(of: ["deepseek"], olderThan: 300, now: now)
        XCTAssertEqual(read.tokens("deepseek", on: "2026-09-20"), 650)
        XCTAssertFalse(read.knowsCosts)
        // The current day also comes with the balance. It must not count twice.
        var provider = ProviderQuota(id: "deepseek", displayName: "DeepSeek", planName: nil, limits: [], lastUpdated: now)
        var product = ProductQuota(id: "deepseek.api", providerID: "deepseek", displayName: "DeepSeek API", meters: try DeepSeekLocalUsage.meters(data: self.data(), at: now, calendar: calendar), at: now)
        product.defaultMeterID = nil; provider.products = [product]
        try self.data().write(to: ledger)
        _ = await store.record([provider], now: now)
        read = await store.readLogs(of: ["deepseek"], olderThan: 300, now: now.addingTimeInterval(301))
        XCTAssertEqual(read.tokens("deepseek", on: "2026-09-27"), 350)
        XCTAssertEqual(read.tokens("deepseek", on: "2026-09-20"), 650, "a day stays after the ledger dropped it")
    }
}
