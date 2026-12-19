import XCTest
@testable import QuotaCore

final class MainWindowContentTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func provider(_ id: String, family: String = "", _ limits: [LimitWindow] = [], state: ProviderHealthState = .healthy, days: [(Date, Int64)] = []) -> ProviderQuota {
        var value = ProviderQuota(id: id, displayName: family.isEmpty ? id : family, planName: nil, limits: limits, lastUpdated: now,
                                  usage: days.isEmpty ? nil : UsageStatistics(dailyHistory: days.map { UsageDay(date: $0.0, tokens: $0.1) }))
        value.health = ProviderHealth(state: state, lastSuccess: now)
        if !family.isEmpty { value.products = [ProductQuota(id: id + ".product", providerID: family, displayName: family, meters: [], at: now)] }
        return value
    }
    private func source(_ id: String, family: String = "", _ limits: [LimitWindow] = [], state: ProviderHealthState = .healthy) -> SourcePresentation {
        SourcePresentation(provider(id, family: family, limits, state: state), now: now)
    }
    private func window(_ id: String, _ remaining: Double, left: TimeInterval, length: TimeInterval) -> LimitWindow {
        LimitWindow(id: id, displayName: id, remainingPercentage: remaining, resetAt: now.addingTimeInterval(left), windowDuration: length)
    }

    // MARK: Tokens

    func testSmallServicesFoldIntoOne() {
        let services = (1...5).reversed().map { ServiceTokens(id: "s\($0)", title: "s\($0)", days: [.init(date: now, tokens: Int64($0 * 10))]) }
        let folded = ServiceTokens.folded(services, limit: 3, title: "Other")
        XCTAssertEqual(folded.map(\.title), ["s5", "s4", "Other"])
        XCTAssertEqual(folded.map(\.total), [50, 40, 60])
        XCTAssertEqual(ServiceTokens.folded(services, limit: 5, title: "Other"), services)
        XCTAssertEqual(ServiceTokens.folded([], limit: 3, title: "Other"), [])
    }

    // MARK: Sidebar order

    func testDraggingMovesServicesAsBlocksAndKeepsAccountsTogether() {
        let groups = SourceGroup.grouping([source("c1", family: "codex"), source("c2", family: "codex"), source("claude"), source("deep")])
        XCTAssertEqual(SourceRow.rows(groups), [.heading("codex"), .source("c1"), .source("c2"), .source("claude"), .source("deep")])
        func order(_ from: Int, _ to: Int) -> [String] { SourceRow.order(groups, moving: IndexSet(integer: from), to: to) }
        XCTAssertEqual(order(0, 5), ["claude", "deep", "c1", "c2"], "the heading takes its accounts along")
        XCTAssertEqual(order(1, 3), ["c2", "c1", "claude", "deep"])
        XCTAssertEqual(order(1, 5), ["c2", "c1", "claude", "deep"], "an account cannot leave its service")
        XCTAssertEqual(order(2, 0), ["c2", "c1", "claude", "deep"])
        XCTAssertEqual(order(4, 0), ["deep", "c1", "c2", "claude"])
        XCTAssertEqual(order(4, 2), ["c1", "c2", "deep", "claude"], "a service dropped between accounts goes below them")
        XCTAssertEqual(order(3, 3), ["c1", "c2", "claude", "deep"])
        XCTAssertEqual(SourceRow.order(groups, moving: IndexSet([99]), to: 0), ["c1", "c2", "claude", "deep"])
    }

    // MARK: Trend

    private func history(_ values: [(TimeInterval, Double)], kind: MeterKind = .percentageQuota) -> QuotaHistory {
        var history = QuotaHistory()
        for (offset, value) in values {
            let at = now.addingTimeInterval(offset)
            let meter = Meter(id: "m", displayName: "m", kind: kind, value: Decimal(value), currency: kind == .balance ? "CNY" : nil, updatedAt: at, reliability: .officialCLI)
            _ = history.record(ProductQuota(id: "p", providerID: "p", displayName: "p", meters: [meter], at: at), at: at)
        }
        return history
    }
    private func presentation(_ remaining: Double, left: TimeInterval, length: TimeInterval = 18_000) -> QuotaWindowPresentation {
        QuotaWindowPresentation(window("m", remaining, left: left, length: length), stale: false, now: now)
    }
    func testChartStartsANewLineAtAResetAndAcrossAGap() {
        let history = history([(-20_000, 30), (-19_000, 20), (-18_000, 100), (-17_500, 95), (-3_000, 70)])
        let chart = QuotaChart(history: history, window: presentation(60, left: 9_000), range: .day, readAt: now, now: now)
        XCTAssertEqual(chart.points.map(\.segment), [0, 0, 1, 1, 2, 2])
        XCTAssertEqual(chart.points.last?.value, 60)
        XCTAssertNil(chart.projection)
        XCTAssertEqual(chart.recordedSince, now.addingTimeInterval(-20_000))
        XCTAssertEqual(chart.nearest(to: now.addingTimeInterval(-17_400))?.value, 95)
    }
    func testCurrentWindowChartEndsAtTheResetWithItsProjection() {
        let safe = QuotaChart(history: history([(-20_000, 90)]), window: presentation(70, left: 9_000), range: .window, readAt: now, now: now)
        XCTAssertEqual(safe.domain, now.addingTimeInterval(-9_000)...now.addingTimeInterval(9_000))
        XCTAssertEqual(safe.points.count, 1, "readings before this window are left out")
        XCTAssertEqual(safe.projection?.value ?? 0, 40, accuracy: 0.01)
        XCTAssertEqual(safe.projection?.runsOut, false)
        let early = QuotaChart(history: QuotaHistory(), window: presentation(25, left: 9_000), range: .window, readAt: now, now: now)
        XCTAssertEqual(early.projection, .init(date: now.addingTimeInterval(3_000), value: 0, runsOut: true))
        XCTAssertNil(early.recordedSince)
    }
    func testTopUpsDoNotSplitABalanceLine() {
        let chart = QuotaChart(history: history([(-6_000, 1), (-5_000, 50)], kind: .balance), balance: "m", value: 49, range: .week, readAt: now, now: now)
        XCTAssertEqual(Set(chart.points.map(\.segment)), [0])
        XCTAssertEqual(chart.points.map(\.value), [1, 50, 49])
    }
    func testLongHistoriesAreThinnedWithoutLosingResets() {
        let values = (0..<4_000).map { (TimeInterval($0 - 4_000) * 100, Double(100 - $0 % 100)) }
        let chart = QuotaChart(history: history(values), window: presentation(1, left: 9_000), range: .week, readAt: now, now: now)
        XCTAssertLessThanOrEqual(chart.points.count, QuotaChart.maximumPoints + 2 * 42)
        XCTAssertEqual(Set(chart.points.map(\.segment)).count, 40)
        XCTAssertEqual(chart.points, chart.points.sorted { $0.at < $1.at })
    }
    func testRefreshIntervalReportsTheServiceLimit() async throws {
        struct Slow: ProductAdapter {
            let descriptor = ProductDescriptor(id: "slow.usage", providerID: "slow", displayName: "Slow", reliability: .officialCLI, connection: "key")
            var minimumRefreshInterval: TimeInterval { 300 }
            func fetchProduct(at date: Date) async throws -> ProductQuota { throw ProviderFetchError.unavailable }
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let publisher = SnapshotPublisher(shared: SnapshotStore(url: folder.appendingPathComponent("a.json")), display: SnapshotStore(url: folder.appendingPathComponent("b.json")))
        var preferences = PlatformPreferences(); preferences.refreshPreference = .automaticOneMinute
        let coordinator = ProviderRefreshCoordinator(adapters: [Slow()], publisher: publisher, existing: nil, preferences: preferences)
        let interval = await coordinator.refreshInterval("slow.usage"), unknown = await coordinator.refreshInterval("other")
        XCTAssertEqual(interval?.seconds, 300); XCTAssertEqual(interval?.longest, 600); XCTAssertEqual(interval?.limitedByService, true)
        XCTAssertNil(unknown)
    }

    // MARK: Resets

    private func resets(_ providers: [ProviderQuota], at date: Date? = nil) -> [UpcomingReset] {
        UpcomingReset.all(providers.map { SourcePresentation($0, now: date ?? now) }, quotas: Dictionary(uniqueKeysWithValues: providers.map { ($0.id, $0) }), now: date ?? now)
    }
    func testResetsMergeWindowsThatEndTogetherAndNameCredits() {
        var value = provider("codex", [window("5-hour", 50, left: 7_200, length: 18_000), window("w", 50, left: 7_300, length: 604_800), window("m", 50, left: 900_000, length: 2_592_000)])
        value.bankResetCount = 2; value.bankResetExpiresAt = now.addingTimeInterval(200_000)
        XCTAssertEqual(resets([value]).map(\.id), ["codex|w", "codex|credit"])
        XCTAssertEqual(resets([value]).map(\.kind), [.longer, .credit])
        XCTAssertEqual(resets([value]).last?.creditCount, 2)
        value.bankResetCount = 0
        XCTAssertEqual(resets([value]).map(\.id), ["codex|w"])
    }
    func testUntouchedWindowsHaveNoResetToWaitFor() {
        let idle = provider("idle", [window("5-hour", 100, left: 17_990, length: 18_000), window("w", 18, left: 300_000, length: 604_800)])
        let begun = provider("begun", [window("5-hour", 100, left: 17_000, length: 18_000)])
        XCTAssertEqual(SourcePresentation(idle, now: now).windows.map(\.notStarted), [true, false])
        XCTAssertEqual(SourcePresentation(begun, now: now).windows.map(\.notStarted), [false])
        // Judged when it was read: a minute-old or an hour-old reading tells the same.
        XCTAssertEqual(SourcePresentation(idle, now: now.addingTimeInterval(3_600)).windows.map(\.notStarted), [true, false])
        for later in [0, 600.0] {
            XCTAssertEqual(resets([idle, begun], at: now.addingTimeInterval(later)).map(\.id), ["begun|5-hour", "idle|w"])
        }
    }
    func testShortResetsLeaveRoomForWeeklyOnes() {
        func source(_ id: Int, week: TimeInterval?) -> ProviderQuota {
            provider("s\(id)", [window("5-hour", 50, left: Double(id) * 1_000, length: 18_000)] + (week.map { [window("w", 50, left: $0, length: 604_800)] } ?? []))
        }
        func ids(_ providers: [ProviderQuota], limit: Int = 6) -> [String] { UpcomingReset.listed(resets(providers), limit: limit).map(\.id) }
        let many = (1...8).map { source($0, week: $0 <= 4 ? Double($0) * 100_000 : nil) }
        XCTAssertEqual(ids(many), ["s1|5-hour", "s2|5-hour", "s3|5-hour", "s1|w", "s2|w", "s3|w"])
        XCTAssertEqual(ids((1...8).map { source($0, week: nil) }).count, 6)
        XCTAssertEqual(ids([source(1, week: 100_000)]), ["s1|5-hour", "s1|w"])
        XCTAssertEqual(ids((1...2).map { source($0, week: Double($0) * 100_000) }, limit: 3), ["s1|5-hour", "s2|5-hour", "s1|w"])
    }
}
