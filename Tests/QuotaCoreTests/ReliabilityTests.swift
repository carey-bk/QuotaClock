import XCTest
@testable import QuotaCore

/// What keeps one source in trouble from bothering the others, the user or a service.
final class ReliabilityTests: XCTestCase {
    private var root: URL!
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-reliability-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: root) }

    /// Answers as told, and counts how often it was asked.
    private actor Script {
        private(set) var reads = 0
        private var steps: [@Sendable () async throws -> Void]
        init(_ steps: [@Sendable () async throws -> Void]) { self.steps = steps }
        func next() -> (@Sendable () async throws -> Void)? { reads += 1; return steps.isEmpty ? nil : steps.removeFirst() }
    }
    private final class Box: @unchecked Sendable {
        private let lock = NSLock(); private var stored: String?
        init(_ value: String?) { stored = value }
        var value: String? { get { lock.lock(); defer { lock.unlock() }; return stored } set { lock.lock(); defer { lock.unlock() }; stored = newValue } }
    }
    private struct Adapter: ProductAdapter {
        let descriptor: ProductDescriptor, script: Script
        var login: Box?
        var loginStamp: String? { login?.value }
        init(_ id: String, _ script: Script, login: Box? = nil) {
            descriptor = ProductDescriptor(id: id + ".p", providerID: id, displayName: id, reliability: .officialCLI, connection: "key"); self.script = script; self.login = login
        }
        func fetchProduct(at date: Date) async throws -> ProductQuota {
            if let step = await script.next() { try await step() }
            return ProductQuota(id: descriptor.id, providerID: descriptor.providerID, displayName: descriptor.displayName,
                                meters: [Meter(id: "m", displayName: "Weekly", kind: .percentageQuota, value: 40, updatedAt: date, reliability: .officialCLI)], at: date)
        }
    }
    private func coordinator(_ adapters: [Adapter], display: URL? = nil, limit: Duration = .seconds(30)) -> ProviderRefreshCoordinator {
        var preferences = PlatformPreferences(); preferences.enabledProducts = Set(adapters.map(\.descriptor.id))
        let publisher = SnapshotPublisher(shared: SnapshotStore(url: root.appendingPathComponent("shared.json")), display: SnapshotStore(url: display ?? root.appendingPathComponent("display.json")))
        return ProviderRefreshCoordinator(adapters: adapters, publisher: publisher, existing: nil, preferences: preferences, readLimit: limit)
    }
    private func health(_ coordinator: ProviderRefreshCoordinator, _ id: String) async -> ProviderHealth? {
        await coordinator.current().providers.first { $0.id == id }?.products?.first?.health
    }

    func testASourceThatNeverAnswersDoesNotHoldUpTheOthersAndIsNotAskedTwice() async throws {
        let gate = AsyncStream.makeStream(of: Void.self)
        // Ignores being cancelled, like a program waiting behind a permission dialog.
        let stuck = Script([{ await Task.detached { for await _ in gate.stream {} }.value }]), fine = Script([])
        let coordinator = coordinator([Adapter("stuck", stuck), Adapter("fine", fine)], limit: .milliseconds(300))
        let start = Date()
        await coordinator.refreshAll(manual: true) { _ in }
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
        let first = await health(coordinator, "stuck"), other = await health(coordinator, "fine")
        XCTAssertEqual(first?.state, .error); XCTAssertEqual(first?.reason, "Request timed out")
        XCTAssertEqual(other?.state, .healthy)
        await coordinator.refreshAll(manual: true) { _ in }
        var reads = await stuck.reads
        XCTAssertEqual(reads, 1, "A second program must not be started beside the first")
        gate.continuation.finish()
        for _ in 0..<200 {
            await coordinator.refreshAll(manual: true) { _ in }
            if await health(coordinator, "stuck")?.state == .healthy { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        reads = await stuck.reads
        XCTAssertEqual(reads, 2, "It is read again once the first one is over")
        let last = await health(coordinator, "stuck")
        XCTAssertEqual(last?.state, .healthy)
    }
    func testRemovedLoginStopsItsRead() async throws {
        let cancelled = expectation(description: "The read itself is cancelled")
        let script = Script([{ do { try await Task.sleep(for: .seconds(20)) } catch { cancelled.fulfill(); throw error } }])
        let coordinator = coordinator([Adapter("a", script)])
        let refresh = Task { await coordinator.refreshAll(manual: true) { _ in } }
        while await script.reads == 0 { try await Task.sleep(for: .milliseconds(5)) }
        _ = await coordinator.invalidate("a.p")
        await fulfillment(of: [cancelled], timeout: 3)
        await refresh.value
    }
    func testBusyAccountKeepsItsFigures() async throws {
        let script = Script([{}, { throw AccountError.busy }]), coordinator = coordinator([Adapter("a", script)])
        await coordinator.refreshAll(manual: true) { _ in }
        await coordinator.refreshAll(manual: true) { _ in }
        let health = await health(coordinator, "a")
        XCTAssertEqual(health?.state, .healthy); XCTAssertNil(health?.reason)
        let soon = await coordinator.hasAutomaticRefreshDue(at: .now.addingTimeInterval(5), catchingUp: true), later = await coordinator.hasAutomaticRefreshDue(at: .now.addingTimeInterval(61), catchingUp: true)
        XCTAssertFalse(soon); XCTAssertTrue(later)
    }
    func testPausedLoginKeepsFiguresAndIsReadAgainOnceRenewed() async throws {
        let login = Box("1"), script = Script([{}, { throw ProviderFetchError.loginPaused }]), coordinator = coordinator([Adapter("a", script, login: login)])
        await coordinator.refreshAll(manual: true) { _ in }
        await coordinator.refreshAll(manual: true) { _ in }
        var health = await health(coordinator, "a")
        XCTAssertEqual(health?.state, .stale); XCTAssertEqual(health?.usingLastKnownGood, true)
        XCTAssertEqual(health?.reason, "Claude renews its login when you use it next")
        var due = await coordinator.hasAutomaticRefreshDue(at: .now.addingTimeInterval(600))
        XCTAssertFalse(due)
        login.value = "2"
        due = await coordinator.hasAutomaticRefreshDue()
        XCTAssertTrue(due)
        await coordinator.refreshAll { _ in }
        health = await self.health(coordinator, "a")
        XCTAssertEqual(health?.state, .healthy)
    }
    func testRejectedLoginIsNotTriedAgainUntilItChanges() async throws {
        let login = Box(nil), script = Script([{ throw ProviderFetchError.authenticationRequired }, { throw ProviderFetchError.authenticationRequired }])
        let coordinator = coordinator([Adapter("a", script, login: login)])
        await coordinator.refreshAll(manual: true) { _ in }
        login.value = "new"
        await coordinator.refreshAll { _ in }
        await coordinator.refreshAll { _ in }
        let reads = await script.reads
        XCTAssertEqual(reads, 2)
    }
    func testFullDiskDoesNotTurnIntoConstantRequests() async throws {
        // A folder in the place of the file cannot be written.
        let display = root.appendingPathComponent("blocked"); try FileManager.default.createDirectory(at: display.appendingPathComponent("x"), withIntermediateDirectories: true)
        let script = Script([]), coordinator = coordinator([Adapter("a", script)], display: display)
        for _ in 0..<5 { await coordinator.refreshAll { _ in } }
        let reads = await script.reads, failed = await coordinator.lastPublicationFailed()
        XCTAssertTrue(failed); XCTAssertEqual(reads, 1)
    }
    func testClaudeLoginRenewedDuringTheReadIsUsedAtOnce() async throws {
        final class Logins: @unchecked Sendable { let lock = NSLock(); var left = ["old", "new"]; func next() -> String? { lock.lock(); defer { lock.unlock() }; return left.count > 1 ? left.removeFirst() : left.first } }
        struct HTTP: ProviderHTTPClient {
            func data(for request: URLRequest) async throws -> (Data, URLResponse) {
                let renewed = request.value(forHTTPHeaderField: "Authorization") == "Bearer new"
                return (Data(#"{"five_hour":{"utilization":25}}"#.utf8), HTTPURLResponse(url: request.url!, statusCode: renewed ? 200 : 401, httpVersion: nil, headerFields: nil)!)
            }
        }
        let logins = Logins(), quota = try await ClaudeProviderAdapter(credential: { logins.next() }, client: HTTP()).fetchQuota(at: .now)
        XCTAssertEqual(quota.primaryLimit?.remainingPercentage, 75)
    }
    func testOnlyARenewableClaudeLoginCountsAsPaused() {
        let now = Date(timeIntervalSince1970: 100)
        func paused(_ entry: String) -> Bool { ClaudeCredentialSource.isPaused(Data("{\"claudeAiOauth\":\(entry)}".utf8), at: now) }
        XCTAssertTrue(paused(#"{"accessToken":"a","refreshToken":"r","expiresAt":99000}"#))
        XCTAssertFalse(paused(#"{"accessToken":"a","refreshToken":"r","expiresAt":101000}"#))
        XCTAssertFalse(paused(#"{"accessToken":"a","expiresAt":99000}"#))
        XCTAssertFalse(paused(#"{"accessToken":"","refreshToken":"r","expiresAt":99000}"#))
        XCTAssertFalse(paused(#"{"accessToken":"a","refreshToken":"r","expiresAt":true}"#))
    }
    func testLogsThatCannotBeCountedAreNotCountedAgainAtEveryRefresh() async {
        actor Engine: ProviderEngineTransport {
            private(set) var calls = 0
            func usage(provider: String) async throws -> Data { throw ProviderFetchError.unavailable }
            func cost(provider: String, days: Int) async throws -> Data? { calls += 1; throw ProviderFetchError.timeout }
        }
        let engine = Engine(), store = TokenActivityStore(url: root.appendingPathComponent("tokens.json"), transport: engine), now = Date()
        for minute in 0..<14 { _ = await store.readLogs(of: ["codex"], olderThan: 30, now: now.addingTimeInterval(Double(minute) * 60)) }
        var calls = await engine.calls
        XCTAssertEqual(calls, 1)
        _ = await store.readLogs(of: ["codex"], olderThan: 30, now: now.addingTimeInterval(901))
        calls = await engine.calls
        XCTAssertEqual(calls, 2)
    }
}
