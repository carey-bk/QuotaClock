import XCTest
@testable import QuotaCore

final class QuotaHistoryTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private var directory: URL!
    override func setUp() { directory = FileManager.default.temporaryDirectory.appendingPathComponent("quota-history-" + UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: directory) }
    private func product(_ value: Decimal, reset: Date? = nil, id: String = "codex.subscription", kind: MeterKind = .percentageQuota) -> ProductQuota {
        ProductQuota(id: id, providerID: "codex", displayName: "Codex", meters: [Meter(id: "m", displayName: "5-hour", kind: kind, value: value,
            currency: kind == .balance ? "CNY" : nil, resetAt: reset, updatedAt: start, reliability: .officialCLI)], at: start)
    }

    func testSamplesOnlyMeaningfulChanges() {
        var history = QuotaHistory(); let reset = start.addingTimeInterval(9_000)
        XCTAssertTrue(history.record(product(80, reset: reset), at: start))
        XCTAssertFalse(history.record(product(79.8, reset: reset.addingTimeInterval(2)), at: start.addingTimeInterval(60)))
        XCTAssertTrue(history.record(product(79.5, reset: reset), at: start.addingTimeInterval(120)))
        XCTAssertTrue(history.record(product(79.5, reset: reset.addingTimeInterval(18_000)), at: start.addingTimeInterval(180)))
        XCTAssertFalse(history.record(product(79.5, reset: reset.addingTimeInterval(18_000)), at: start.addingTimeInterval(240)))
        XCTAssertTrue(history.record(product(79.5, reset: reset.addingTimeInterval(18_000)), at: start.addingTimeInterval(180 + 900)))
        XCTAssertEqual(history.points("m").count, 4)
        XCTAssertEqual(history.firstRecorded, start)
    }
    func testBalanceRecordsSmallChanges() {
        var history = QuotaHistory()
        XCTAssertTrue(history.record(product(5.30, kind: .balance), at: start))
        XCTAssertTrue(history.record(product(5.29, kind: .balance), at: start.addingTimeInterval(60)))
        XCTAssertFalse(history.record(product(1000, kind: .usage), at: start.addingTimeInterval(120)))
    }
    func testOldSamplesCompactToHoursThenExpire() {
        var history = QuotaHistory()
        // One sample every 10 minutes for 100 days, always changing.
        for i in 0..<(100 * 144) { _ = history.record(product(Decimal(i % 100)), at: start.addingTimeInterval(Double(i) * 600)) }
        let end = start.addingTimeInterval(Double(100 * 144 - 1) * 600), points = history.points("m")
        XCTAssertGreaterThanOrEqual(points.first!.at, end.addingTimeInterval(-QuotaHistory.retention))
        let raw = points.filter { $0.at >= end.addingTimeInterval(-QuotaHistory.rawRetention) }
        XCTAssertEqual(raw.count, 8 * 144 + 1)
        let old = points.filter { $0.at < end.addingTimeInterval(-QuotaHistory.rawRetention) }
        XCTAssertEqual(old.count, 82 * 24, accuracy: 2)
        XCTAssertEqual(Set(old.map { Int($0.at.timeIntervalSince1970 / 3600) }).count, old.count)
        XCTAssertEqual(points, points.sorted { $0.at < $1.at })
    }
    func testAClockSetAheadDoesNotBlockLaterSamples() {
        var history = QuotaHistory()
        XCTAssertTrue(history.record(product(80), at: start.addingTimeInterval(86_400)))
        XCTAssertTrue(history.record(product(80), at: start))
        XCTAssertEqual(history.points("m").map(\.at), [start])
    }
    func testStorePersistsPrivatelyAndSeparatesLogins() throws {
        var store = QuotaHistoryStore(directory: directory)
        store.record(product(80, reset: start.addingTimeInterval(100)), scope: "code", at: start)
        store.record(product(20), scope: "desktop", at: start)
        var reopened = QuotaHistoryStore(directory: directory)
        XCTAssertEqual(reopened.history("codex.subscription", scope: "code").points("m"), [QuotaHistoryPoint(at: start, value: 80, resetAt: start.addingTimeInterval(100))])
        XCTAssertEqual(reopened.history("codex.subscription", scope: "desktop").points("m").map(\.value), [20])
        XCTAssertTrue(reopened.history("codex.subscription").series.isEmpty)
        let file = directory.appendingPathComponent("codex.subscription@code.json")
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int, 0o600)
        let text = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(text.contains("Codex"))
    }
    func testRemovalCoversEveryLoginAndNothingElse() throws {
        var store = QuotaHistoryStore(directory: directory)
        store.record(product(80), scope: "code", at: start); store.record(product(80), at: start)
        store.record(product(80, id: "codex.subscription2"), at: start)
        store.remove("codex.subscription")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["codex.subscription2.json"])
        XCTAssertTrue(store.history("codex.subscription", scope: "code").series.isEmpty)
    }
    func testDamagedFileStartsOver() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: directory.appendingPathComponent("codex.subscription.json"))
        var store = QuotaHistoryStore(directory: directory)
        XCTAssertTrue(store.history("codex.subscription").series.isEmpty)
        store.record(product(50), at: start)
        var reopened = QuotaHistoryStore(directory: directory)
        XCTAssertEqual(reopened.history("codex.subscription").points("m").count, 1)
    }
    func testUnsafeProductIDsStayInsideTheFolder() {
        XCTAssertEqual(QuotaHistoryStore.fileName("../../evil", scope: "a/b"), "..%2F..%2Fevil@a%2Fb.json")
    }
    func testTrendHoldsValuesAndCapsPoints() throws {
        var history = QuotaHistory()
        XCTAssertNil(history.trend("m", window: 18_000, at: start))
        _ = history.record(product(100), at: start); _ = history.record(product(60), at: start.addingTimeInterval(43_200))
        let trend = try XCTUnwrap(history.trend("m", window: 18_000, at: start.addingTimeInterval(86_400)))
        XCTAssertEqual(trend.values.count, 32)
        XCTAssertEqual(trend.values.first, 100); XCTAssertEqual(trend.values.last, 60)
        XCTAssertTrue(trend.isValid)
    }
    func testTrendReachesTheDisplayExportAndOldSnapshotsDecode() throws {
        var provider = ProviderQuota(id: "codex", displayName: "Codex", planName: nil,
            limits: [LimitWindow(id: "m", displayName: "5-hour", remainingPercentage: 50)], lastUpdated: start)
        provider.health = ProviderHealth(state: .healthy, lastSuccess: start)
        let plain = QuotaSnapshot(generatedAt: start, providers: [provider])
        XCTAssertNil(try JSONDecoder().decode(QuotaSnapshot.self, from: JSONEncoder().encode(plain)).providers[0].trend)
        provider.trend = QuotaTrend(meterID: "m", start: start, end: start.addingTimeInterval(60), values: [1, 2])
        let full = QuotaSnapshot(generatedAt: start, providers: [provider])
        XCTAssertEqual(try full.validated().displayProjection().providers[0].trend?.values, [1, 2])
        provider.trend?.values = Array(repeating: 1, count: 33)
        XCTAssertThrowsError(try QuotaSnapshot(generatedAt: start, providers: [provider]).validated())
    }
    func testCoordinatorRecordsSuccessAndPublishesTrend() async throws {
        let writer = SnapshotPublisher(shared: SnapshotStore(url: directory.appendingPathComponent("a.json")), display: SnapshotStore(url: directory.appendingPathComponent("b.json")))
        let folder = directory.appendingPathComponent("History")
        var seeded = QuotaHistoryStore(directory: folder)
        seeded.record(product(90), scope: "one", at: Date().addingTimeInterval(-7_200))
        var preferences = PlatformPreferences(); preferences.enabledProducts = ["codex.subscription"]; preferences.codexMultiAccount = false
        let coordinator = ProviderRefreshCoordinator(adapters: [HistoryAdapter(quota: product(40))], publisher: writer, existing: nil,
            preferences: preferences, history: QuotaHistoryStore(directory: folder), historyScope: { _ in "one" })
        await coordinator.refreshAll(manual: true) { _ in }
        let points = await coordinator.history("codex.subscription").points("m")
        XCTAssertEqual(points.map(\.value), [90, 40])
        let trend = await coordinator.current().providers.first?.trend
        XCTAssertEqual(trend?.values.last, 40)
        await coordinator.removeHistory("codex.subscription")
        let remaining = await coordinator.history("codex.subscription")
        XCTAssertTrue(remaining.series.isEmpty)
    }
}
private struct HistoryAdapter: ProductAdapter {
    let quota: ProductQuota
    var descriptor: ProductDescriptor { ProviderCatalog.product("codex.subscription") }
    func fetchProduct(at date: Date) async throws -> ProductQuota { quota }
}
