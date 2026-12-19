import XCTest
@testable import QuotaCore

final class SettingsPolishTests: XCTestCase {
    func testFreshDefaultsAndExplicitAlignmentMigration() throws {
        let fresh = try JSONDecoder().decode(PlatformPreferences.self, from: Data("{}".utf8))
        XCTAssertEqual(fresh.menuBarAlignment, .center)
        XCTAssertEqual(fresh.refreshPreference, .automaticOneMinute)
        let existing = try JSONDecoder().decode(PlatformPreferences.self, from: Data(#"{"menuBarAlignment":"left"}"#.utf8))
        XCTAssertEqual(existing.menuBarAlignment, .left)
        for choice in RefreshPreference.allCases {
            var p = fresh; p.refreshPreference = choice
            XCTAssertEqual(try JSONDecoder().decode(PlatformPreferences.self, from: JSONEncoder().encode(p)), p)
        }
        XCTAssertEqual(RefreshPreference.allCases.map(\.interval), [30, 60, 120, 300])
    }
    func testScheduleHonorsPreferenceMinimumAndBackoff() {
        let start = Date(timeIntervalSince1970: 1000)
        XCTAssertEqual(RefreshPreference.thirtySeconds.nextRefresh(after: start, minimum: 90, retryAfter: nil), start.addingTimeInterval(90))
        XCTAssertEqual(RefreshPreference.fiveMinutes.nextRefresh(after: start, minimum: 30, retryAfter: start.addingTimeInterval(60)), start.addingTimeInterval(300))
        XCTAssertEqual(RefreshPreference.twoMinutes.nextRefresh(after: start, minimum: 30, retryAfter: start.addingTimeInterval(600)), start.addingTimeInterval(600))
        XCTAssertEqual(RefreshPreference.thirtySeconds.nextRefresh(after: start, minimum: 30, retryAfter: .distantFuture), .distantFuture)
    }
    func testAutomaticSlowsDownOnlyWhileFiguresStandStill() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        func wait(_ choice: RefreshPreference = .automaticOneMinute, minimum: TimeInterval = 30, quiet: TimeInterval,
                  reset: TimeInterval? = nil, asleep: Bool = false) -> TimeInterval {
            choice.nextRefresh(after: start, minimum: minimum, retryAfter: nil, unchangedSince: start.addingTimeInterval(-quiet),
                               nextReset: reset.map { start.addingTimeInterval($0) }, displaysAsleep: asleep).timeIntervalSince(start)
        }
        XCTAssertEqual([-5, 300, 900, 1_500, 86_400].map { wait(quiet: $0) }, [60, 60, 180, 300, 300])
        XCTAssertEqual([0, 2_000, 86_400].map { wait(minimum: 300, quiet: $0) }, [300, 400, 600], "a slow service waits at most twice as long")
        XCTAssertEqual([100, 10, 900, -5].map { wait(quiet: 86_400, reset: $0) }, [105, 60, 300, 300], "a reset is not waited out")
        for choice in [RefreshPreference.thirtySeconds, .twoMinutes, .fiveMinutes] { XCTAssertEqual(wait(choice, quiet: 86_400), choice.interval) }
        XCTAssertEqual([wait(quiet: 0, asleep: true), wait(.thirtySeconds, quiet: 0, asleep: true)], [840, 840])
        XCTAssertLessThan(wait(quiet: 0, asleep: true), ProviderRefreshCoordinator.freshnessThreshold)
    }
    func testIdleSourceIsReadLaterUnlessSomeoneLooks() async throws {
        struct Idle: ProductAdapter {
            let descriptor = ProductDescriptor(id: "idle.usage", providerID: "idle", displayName: "Idle", reliability: .officialCLI, connection: "key")
            func fetchProduct(at date: Date) async throws -> ProductQuota { throw ProviderFetchError.unavailable }
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let now = Date()
        var product = ProductQuota(id: "idle.usage", providerID: "idle", displayName: "Idle",
            meters: [Meter(id: "week", displayName: "Weekly", kind: .percentageQuota, value: 50, updatedAt: now, reliability: .officialCLI)], at: now.addingTimeInterval(-3_600))
        product.health = ProviderHealth(state: .healthy, lastAttempt: now, lastSuccess: now)
        var provider = ProviderQuota(id: "idle", displayName: "Idle", planName: nil, limits: [], lastUpdated: now)
        provider.products = [product]; provider.health = product.health
        var preferences = PlatformPreferences(); preferences.enabledProducts = ["idle.usage"]
        let coordinator = ProviderRefreshCoordinator(adapters: [Idle()],
            publisher: SnapshotPublisher(shared: SnapshotStore(url: folder.appendingPathComponent("a.json")), display: SnapshotStore(url: folder.appendingPathComponent("b.json"))),
            existing: QuotaSnapshot(generatedAt: now, providers: [provider]), preferences: preferences)
        func due(_ seconds: TimeInterval, looking: Bool = false) async -> Bool { await coordinator.hasAutomaticRefreshDue(at: now.addingTimeInterval(seconds), catchingUp: looking) }
        let idle = [await due(61), await due(299), await due(301)], looking = [await due(59, looking: true), await due(61, looking: true)]
        XCTAssertEqual(idle, [false, false, true]); XCTAssertEqual(looking, [false, true])
        await coordinator.setDisplaysAsleep(true)
        let asleep = [await due(301), await due(841), await due(61, looking: true)]
        XCTAssertEqual(asleep, [false, true, true])
    }
    func testSurfaceDefaultsMigrationAndFollowRestoresIndependentChoices() throws {
        var p = try JSONDecoder().decode(AmbientPreferences.self, from: Data("{}".utf8))
        XCTAssertFalse(p.followsAppLanguage)
        XCTAssertEqual([p.effectiveWidgetLanguage, p.effectiveMenuLanguage, p.effectiveSaverLanguage], [.english, .english, .english])
        p = try JSONDecoder().decode(AmbientPreferences.self, from: Data(#"{"widgetLanguage":"japanese","menuLanguage":"chinese","saverLanguage":"french"}"#.utf8))
        p.language = .korean
        p.setFollowAppLanguage(true)
        XCTAssertEqual([p.effectiveWidgetLanguage, p.effectiveMenuLanguage, p.effectiveSaverLanguage], [.korean, .korean, .korean])
        p = try JSONDecoder().decode(AmbientPreferences.self, from: JSONEncoder().encode(p))
        p.setFollowAppLanguage(false)
        XCTAssertEqual([p.effectiveWidgetLanguage, p.effectiveMenuLanguage, p.effectiveSaverLanguage], [.japanese, .chinese, .french])
        p.selectSurfaceLanguage(.japanese)
        p.setLanguage(.french, for: .menuBar)
        XCTAssertEqual([p.effectiveWidgetLanguage, p.effectiveMenuLanguage, p.effectiveSaverLanguage], [.japanese, .french, .japanese])
    }
}
