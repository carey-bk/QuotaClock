import XCTest
@testable import QuotaCore

final class AuditFixesTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    func testNonCNYOrUSDBalanceValidatesAndDoesNotPoisonSnapshotPublication() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("audit-currency-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let writer = SnapshotPublisher(
            shared: SnapshotStore(url: dir.appendingPathComponent("shared.json")),
            display: SnapshotStore(url: dir.appendingPathComponent("display.json"))
        )
        let definition = try XCTUnwrap(ProviderEngineCatalog.all.first { $0.id == "gemini" })
        let payload = Data(#"[{"provider":"gemini","usage":{"providerCost":{"balance":42.5,"currencyCode":"EUR"}}}]"#.utf8)
        let product = try ProviderEngineAdapter.parse(payload, definition: definition, at: base)
        struct StaticAdapter: ProductAdapter {
            let quota: ProductQuota
            var descriptor: ProductDescriptor { ProviderCatalog.product(quota.id) }
            func fetchProduct(at date: Date) async throws -> ProductQuota { quota }
        }
        var prefs = PlatformPreferences()
        prefs.enabledProducts = [definition.productID]
        let coordinator = ProviderRefreshCoordinator(
            adapters: [StaticAdapter(quota: product)],
            publisher: writer,
            existing: nil,
            preferences: prefs
        )
        await coordinator.refreshAll(manual: true) { _ in }
        let failed = await coordinator.lastPublicationFailed()
        XCTAssertFalse(failed)
        let snapshot = try writer.shared.read()
        XCTAssertEqual(snapshot.providers.first?.balances?.first?.currency, "EUR")
        XCTAssertEqual(snapshot.providers.first?.balances?.first?.total, Decimal(string: "42.5"))
    }

    func testProviderEngineConfigurationValidatesEnterpriseHostHeadersAndDelete() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("audit-engine-cfg-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }

        var badKey = ProviderEngineSettings()
        badKey.apiKey = "secret\r\nX-Injected: 1"
        XCTAssertThrowsError(try ProviderEngineConfiguration.save(badKey, provider: "gemini", root: root))

        var badHostHTTP = ProviderEngineSettings()
        badHostHTTP.enterpriseHost = "http://internal.example.com"
        XCTAssertThrowsError(try ProviderEngineConfiguration.save(badHostHTTP, provider: "gemini", root: root))

        var badHostLinkLocal = ProviderEngineSettings()
        badHostLinkLocal.enterpriseHost = "https://169.254.169.254/latest"
        XCTAssertThrowsError(try ProviderEngineConfiguration.save(badHostLinkLocal, provider: "gemini", root: root))

        var good = ProviderEngineSettings()
        good.enterpriseHost = "https://enterprise.example.com"
        good.apiKey = "valid-key"
        try ProviderEngineConfiguration.save(good, provider: "gemini", root: root)
        XCTAssertEqual(try ProviderEngineConfiguration.load("gemini", root: root).enterpriseHost, "https://enterprise.example.com")

        try ProviderEngineConfiguration.delete("gemini", root: root)
        let url = try ProviderEngineConfiguration.url("gemini", root: root)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testGenericAPIEndpointRejectsPathTraversalAndLinkLocal() {
        let traversal = GenericAPIConfiguration(name: "Test", baseURL: "https://api.example.com/v1/../../admin", model: "gpt-4o")
        XCTAssertThrowsError(try traversal.endpoint())

        let linkLocal = GenericAPIConfiguration(name: "Test", baseURL: "https://169.254.169.254/v1", model: "gpt-4o")
        XCTAssertThrowsError(try linkLocal.endpoint())
    }

    func testPlatformPreferencesLoadCheckedBacksUpCorruptData() {
        let suite = "com.quotaclock.test.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { XCTFail("No suite"); return }
        defer { defaults.removePersistentDomain(forName: suite) }
        let corrupt = Data("{not-json".utf8)
        defaults.set(corrupt, forKey: "platform.preferences.v2")
        let result = PlatformPreferences.loadChecked(defaults: defaults)
        XCTAssertTrue(result.recoveredFromCorruption)
        XCTAssertEqual(defaults.data(forKey: "platform.preferences.v2.corrupt"), corrupt)
    }

    func testQuotaAlertDetectorRearmsOnEarlyResetAndChecksAllBalances() {
        var detector = QuotaAlertDetector()
        var settings = QuotaAlertSettings()
        settings.low = true; settings.lowThreshold = 20; settings.reset = true; settings.lowBalance = true; settings.balanceThreshold = 10

        func snapshot(remaining: Double, resetAt: Date, updated: Date, balances: [BalanceAmount]? = nil) -> QuotaSnapshot {
            var provider = ProviderQuota(
                id: "claude-code", displayName: "Claude", planName: nil,
                limits: [LimitWindow(id: "5h", displayName: "5-hour", remainingPercentage: remaining, resetAt: resetAt, windowDuration: 18_000, isPrimary: true)],
                lastUpdated: updated, balances: balances
            )
            provider.health = ProviderHealth(state: .healthy, lastAttempt: updated, lastSuccess: updated)
            return QuotaSnapshot(generatedAt: updated, providers: [provider])
        }

        let t0 = base
        let r0 = t0.addingTimeInterval(18_000)
        // Baseline
        _ = detector.consume(snapshot(remaining: 50, resetAt: r0, updated: t0, balances: [BalanceAmount(currency: "USD", total: 20)]), settings: settings, now: t0)
        // Drops below low threshold + balance drops below threshold (even while limits are non-empty)
        let t1 = t0.addingTimeInterval(600)
        let firstAlerts = detector.consume(snapshot(remaining: 15, resetAt: r0, updated: t1, balances: [BalanceAmount(currency: "USD", total: 5)]), settings: settings, now: t1)
        XCTAssertTrue(firstAlerts.contains { $0.kind == .low })
        XCTAssertTrue(firstAlerts.contains { $0.kind == .lowBalance })

        // Early reset (e.g. Reset Credit) before r0: resetAt advances and remaining jumps back up.
        let t2 = t0.addingTimeInterval(3_600)
        let r1 = t2.addingTimeInterval(18_000)
        let resetAlerts = detector.consume(snapshot(remaining: 100, resetAt: r1, updated: t2, balances: [BalanceAmount(currency: "USD", total: 5)]), settings: settings, now: t2)
        XCTAssertTrue(resetAlerts.contains { $0.kind == .reset })

        // New cycle drops low again -> must fire .low again (re-armed by early reset)
        let t3 = t2.addingTimeInterval(600)
        let secondLow = detector.consume(snapshot(remaining: 10, resetAt: r1, updated: t3, balances: [BalanceAmount(currency: "USD", total: 5)]), settings: settings, now: t3)
        XCTAssertTrue(secondLow.contains { $0.kind == .low })
    }

    func testMenuBarIndicatorUsesTimeBasedStaleness() {
        let old = base.addingTimeInterval(-ProviderRefreshCoordinator.freshnessThreshold - 60)
        var provider = ProviderQuota(
            id: "codex", displayName: "Codex", planName: nil,
            limits: [LimitWindow(id: "5h", displayName: "5-hour", remainingPercentage: 80, isPrimary: true)],
            lastUpdated: old
        )
        provider.health = ProviderHealth(state: .healthy, lastAttempt: old, lastSuccess: old)
        let snapshot = QuotaSnapshot(generatedAt: old, providers: [provider])
        let indicator = MenuBarIndicator(snapshot: snapshot, now: base)
        XCTAssertTrue(indicator.isStale)
    }

    func testDeepSeekLocalUsageWorksWithNonGregorianCalendar() throws {
        let json = Data(#"{"version":1,"days":{"2027-01-15":{"deepseek-official":{"deepseek-flash":{"inputTokens":100,"outputTokens":50,"cacheReadTokens":0,"cacheWriteTokens":0,"cost":0.01}}}}}"#.utf8)
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(secondsFromGMT: 0)!
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = try XCTUnwrap(gregorian.date(from: DateComponents(year: 2027, month: 1, day: 15, hour: 12)))
        let meters = try DeepSeekLocalUsage.meters(data: json, at: date, calendar: buddhist)
        XCTAssertEqual(meters.first?.value, 150)
    }

    func testClaudeLocalUsageIncrementalScanWithoutMmap() async throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("audit-claude-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let projectDir = home.appendingPathComponent(".claude/projects/demo", isDirectory: true)
        try FileManager.default.createDirectory(at: projectDir, withIntermediateDirectories: true)
        let logFile = projectDir.appendingPathComponent("session.jsonl")
        let line1 = #"{"type":"assistant","timestamp":"2027-01-14T10:00:00Z","sessionId":"s1","message":{"id":"m1","usage":{"input_tokens":100,"output_tokens":50}}}"# + "\n"
        try Data(line1.utf8).write(to: logFile)

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = try XCTUnwrap(utc.date(from: DateComponents(year: 2027, month: 1, day: 15, hour: 12)))
        let usage = ClaudeLocalUsage()
        let first = await usage.statistics(scope: .claudeCLI, at: now, home: home, calendar: utc, force: true)
        XCTAssertEqual(first.totalTokens, 150)

        let line2 = #"{"type":"assistant","timestamp":"2027-01-14T11:00:00Z","sessionId":"s1","message":{"id":"m2","usage":{"input_tokens":200,"output_tokens":50}}}"# + "\n"
        let handle = try FileHandle(forWritingTo: logFile)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(line2.utf8))
        try handle.close()
        let second = await usage.statistics(scope: .claudeCLI, at: now, home: home, calendar: utc, force: true)
        XCTAssertEqual(second.totalTokens, 400)
    }
}
