import XCTest
@testable import QuotaCore

final class AntigravityProviderTests: XCTestCase {
    private struct FixedTransport: ProviderEngineTransport {
        let data: Data
        func usage(provider: String) async throws -> Data {
            XCTAssertEqual(provider, "antigravity")
            return data
        }
    }
    private let payload = Data("""
    [{"provider":"antigravity","source":"cli",
      "rateWindowLabels":{"primary":"Gemini Models","secondary":"Claude and GPT models"},
      "usage":{"updatedAt":"2026-12-18T02:00:00Z",
        "identity":{"providerID":"antigravity","accountEmail":"person@example.com","loginMethod":"g1-pro-tier"},
        "primary":{"usedPercent":20,"windowMinutes":300,"resetsAt":"2026-12-18T05:00:00Z"},
        "secondary":{"usedPercent":65,"windowMinutes":300,"resetsAt":"2026-12-18T04:00:00Z"},
        "extraRateWindows":[{"id":"gemini-3-flash","title":"Gemini 3 Flash","usageKnown":true,
          "window":{"usedPercent":0,"windowMinutes":300,"resetsAt":"2026-12-18T06:00:00Z"}}]}}]
    """.utf8)

    func testParsesPooledWindowsAsNativeProduct() async throws {
        let product = try await AntigravityProvider(transport: FixedTransport(data: payload)).fetchProduct(at: .now)
        XCTAssertEqual(product.id, "antigravity.local")
        XCTAssertEqual(product.providerID, "antigravity")
        XCTAssertEqual(product.planName, "Pro")
        XCTAssertEqual(product.meters.map(\.displayName), ["Gemini", "Claude/GPT", "Gemini 3 Flash"])
        XCTAssertEqual(product.meters.map(\.value), [80, 35, 100])
        XCTAssertEqual(product.meters.first?.windowDuration, 18_000)
        XCTAssertTrue(product.meters.allSatisfy { $0.kind == .percentageQuota })
    }

    func testAccountEmailNeverBecomesPlanName() throws {
        let leaked = Data(String(decoding: payload, as: UTF8.self)
            .replacingOccurrences(of: "\"g1-pro-tier\"", with: "\"person@example.com\"").utf8)
        let product = try AntigravityProvider.parse(leaked, at: .now)
        XCTAssertNil(product.planName)
        XCTAssertFalse(String(describing: product).contains("person@example.com"))
    }

    func testEngineErrorsMapToProviderFailures() {
        let failed = Data(#"[{"provider":"antigravity","error":{"code":1,"message":"Antigravity is not running"}}]"#.utf8)
        XCTAssertThrowsError(try AntigravityProvider.parse(failed, at: .now)) {
            XCTAssertEqual($0 as? ProviderFetchError, .unavailable)
        }
        let otherProvider = Data(String(decoding: payload, as: UTF8.self)
            .replacingOccurrences(of: "\"provider\":\"antigravity\"", with: "\"provider\":\"gemini\"").utf8)
        XCTAssertThrowsError(try AntigravityProvider.parse(otherProvider, at: .now))
    }

    func testCatalogPublishesFirstClassProvider() {
        XCTAssertEqual(ProviderCatalog.name("antigravity"), "Antigravity")
        XCTAssertEqual(ProviderCatalog.providers.first { $0.id == "antigravity" }?.asset, "ProviderAntigravity")
        XCTAssertEqual(ProviderCatalog.product("antigravity.local").connection, "local")
        XCTAssertTrue(ProviderCatalog.product("antigravity.local").supported)
    }

    func testEngineArgumentsUseOnlyOptionsTheUsageCommandAccepts() {
        let arguments = BundledProviderEngine.arguments(provider: "antigravity")
        XCTAssertEqual(arguments, ["usage", "--provider", "antigravity", "--format", "json"])
        XCTAssertFalse(arguments.contains("--timeout"))
    }

    func testQuotaSummaryWindowsAreDeduplicatedAndPrimaryFollowsEngine() throws {
        let current = Data("""
        [{"provider":"antigravity","source":"cli",
          "rateWindowLabels":{"primary":"Gemini Models","secondary":"Claude and GPT"},
          "usage":{"updatedAt":"2026-12-18T03:26:00Z","identity":{"providerID":"antigravity"},
            "primary":{"windowMinutes":10080,"resetsAt":"2026-12-20T02:50:52Z","usedPercent":72.5},
            "secondary":{"windowMinutes":300,"usedPercent":0},
            "extraRateWindows":[
              {"id":"antigravity-quota-summary-3p-weekly","title":"Claude/GPT weekly","window":{"usedPercent":0,"windowMinutes":10080}},
              {"id":"antigravity-quota-summary-gemini-5h","title":"Gemini 5-hour","window":{"resetsAt":"2026-12-18T07:44:29Z","windowMinutes":300,"usedPercent":8}},
              {"id":"antigravity-quota-summary-gemini-weekly","title":"Gemini weekly","window":{"resetsAt":"2026-12-20T02:50:52Z","windowMinutes":10080,"usedPercent":72.5}},
              {"id":"antigravity-quota-summary-3p-5h","title":"Claude/GPT 5-hour","window":{"usedPercent":0,"windowMinutes":300}}]}}]
        """.utf8)
        let product = try AntigravityProvider.parse(current, at: .now)
        XCTAssertEqual(product.meters.map(\.displayName), ["Gemini 5h", "Gemini Weekly", "Claude/GPT 5h", "Claude/GPT Weekly"])
        XCTAssertEqual(product.meters.map(\.value), [92, 27.5, 100, 100])
        XCTAssertEqual(product.primary()?.displayName, "Gemini Weekly")
        XCTAssertEqual(product.primary()?.value, 27.5)
    }

    func testOfflineConversationCountsAreNotQuota() {
        let offline = Data(#"[{"provider":"antigravity","source":"offline","usage":{"primary":null,"secondary":null,"updatedAt":"2026-12-18T03:02:54Z","extraRateWindows":[{"id":"antigravity-offline-conversations","title":"Offline · 266 conversations","usageKnown":false,"window":{"usedPercent":0}}]}}]"#.utf8)
        XCTAssertThrowsError(try AntigravityProvider.parse(offline, at: .now)) {
            XCTAssertEqual($0 as? ProviderFetchError, .unavailable)
        }
    }

    func testParsesAntigravityLocalTokenCostAndFeedsSevenDayHistory() async throws {
        struct CostTransport: ProviderEngineTransport {
            let usageData: Data
            let costData: Data?
            let failCost: Bool
            func usage(provider: String) async throws -> Data { usageData }
            func cost(provider: String, days: Int) async throws -> Data? {
                if failCost { throw ProviderFetchError.unavailable }
                return costData
            }
        }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 10)))
        let costJSON = Data("""
        [{"provider":"antigravity","totals":{"totalTokens":31809772},"daily":[
          {"date":"2026-12-10","totalTokens":2500000},
          {"date":"2026-12-12","totalTokens":3700000},
          {"date":"2026-12-16","totalTokens":5300000},
          {"date":"2026-12-18","totalTokens":4600000},
          {"date":"2026-12-19","totalTokens":999999}
        ]}]
        """.utf8)
        let usage = try XCTUnwrap(AntigravityProvider.parseCost(costJSON, at: now, calendar: utc))
        XCTAssertEqual(usage.totalTokens, 31_809_772)
        XCTAssertEqual(usage.totalDays, 14, "the total is not an all-time figure")
        XCTAssertEqual(usage.peakDailyTokens, 5_300_000)
        XCTAssertEqual(usage.lastDailyTokens, 4_600_000)
        XCTAssertEqual(usage.dailyHistory?.count, 7)
        XCTAssertEqual(usage.dailyHistory?.map(\.tokens), [3_700_000, 0, 0, 0, 5_300_000, 0, 4_600_000])

        let withCost = try await AntigravityProvider(transport: CostTransport(usageData: payload, costData: costJSON, failCost: false)).fetchProduct(at: now)
        XCTAssertEqual(withCost.usage?.totalTokens, 31_809_772)

        // Cost failure must never break quota retrieval.
        let withoutCost = try await AntigravityProvider(transport: CostTransport(usageData: payload, costData: nil, failCost: true)).fetchProduct(at: now)
        XCTAssertEqual(withoutCost.meters.count, 3)
        XCTAssertNil(withoutCost.usage)

        // Wrong provider fails closed.
        let wrongProvider = Data(#"[{"provider":"claude","totals":{"totalTokens":10},"daily":[]}]"#.utf8)
        XCTAssertThrowsError(try AntigravityProvider.parseCost(wrongProvider, at: now, calendar: utc))
    }
}
