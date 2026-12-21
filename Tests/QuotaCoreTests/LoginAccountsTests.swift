import XCTest
@testable import QuotaCore

/// A product that reads whoever is signed in keeps each login apart, as Antigravity did not on 2026-12-19.
final class LoginAccountsTests: XCTestCase {
    private var directory: URL!
    private let now = Date()
    override func setUp() { directory = FileManager.default.temporaryDirectory.appendingPathComponent("logins-" + UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: directory) }

    private func reading(_ left: Decimal, resetIn hours: Double, login: String?, id: String = AntigravityProvider.productID) -> ProductQuota {
        let meter = Meter(id: "week", displayName: "Weekly", kind: .percentageQuota, value: left, resetAt: now.addingTimeInterval(hours * 3_600),
                          windowDuration: 604_800, updatedAt: now, reliability: .communityVerified)
        var product = ProductQuota(id: id, providerID: ProviderCatalog.product(id).providerID, displayName: "X", meters: [meter], at: now)
        product.accountKey = login; product.accountLabel = login.map { "\($0)***@gmail.com" }
        return product
    }
    private func coordinator(_ readings: [ProductQuota], scope: String? = nil, seed: ((inout QuotaHistoryStore) -> Void)? = nil) -> ProviderRefreshCoordinator {
        let writer = SnapshotPublisher(shared: SnapshotStore(url: directory.appendingPathComponent("a.json")), display: SnapshotStore(url: directory.appendingPathComponent("b.json")))
        var store = QuotaHistoryStore(directory: directory.appendingPathComponent("History"))
        seed?(&store)
        var preferences = PlatformPreferences(); preferences.enabledProducts = Set(readings.map(\.id))
        return ProviderRefreshCoordinator(adapters: [Readings(readings)], publisher: writer, existing: nil, preferences: preferences,
                                          history: QuotaHistoryStore(directory: directory.appendingPathComponent("History")), historyScope: { _ in scope })
    }

    func testAnotherLoginIsRememberedInsteadOfStartingANewCycle() async throws {
        let reader = coordinator([reading(40, resetIn: 100, login: "a"), reading(90, resetIn: 50, login: "b"), reading(35, resetIn: 100, login: "a")])
        await reader.refreshAll(manual: true) { _ in }
        var sources = await reader.current().providers
        XCTAssertEqual(sources.map(\.id), ["antigravity"])
        XCTAssertNil(sources[0].isSignedIn, "nothing to tell apart yet")

        await reader.refreshAll(manual: true) { _ in }
        sources = await reader.current().providers
        let a = DisplaySourceID.make(provider: "antigravity", account: LoginKey.accountID(AntigravityProvider.productID, "a"))
        XCTAssertEqual(Set(sources.map(\.id)), ["antigravity", a])
        let live = try XCTUnwrap(sources.first { $0.id == "antigravity" }), kept = try XCTUnwrap(sources.first { $0.id == a })
        XCTAssertEqual(live.accountLabel, "b***@gmail.com")
        XCTAssertEqual(SourcePresentation(live, now: now).isCurrentLogin, true)
        XCTAssertEqual(kept.accountLabel, "a***@gmail.com")
        XCTAssertEqual(kept.limits.first?.remainingPercentage, 40)
        XCTAssertEqual(SourcePresentation(kept, now: now).isCurrentLogin, false)
        XCTAssertNil(kept.nickname)
        let published = await reader.current()
        XCTAssertNoThrow(try published.validated())
        var history = await reader.history(AntigravityProvider.productID)
        XCTAssertEqual(history.points("week").map(\.value), [90])
        history = await reader.history(LoginKey.rememberedID(AntigravityProvider.productID, "a"))
        XCTAssertEqual(history.points("week").map(\.value), [40])

        // Back to the first login: its row is the live one again, and its history goes on.
        await reader.refreshAll(manual: true) { _ in }
        sources = await reader.current().providers
        let b = DisplaySourceID.make(provider: "antigravity", account: LoginKey.accountID(AntigravityProvider.productID, "b"))
        XCTAssertEqual(Set(sources.map(\.id)), ["antigravity", b])
        history = await reader.history(AntigravityProvider.productID)
        XCTAssertEqual(history.points("week").map(\.value), [40, 35])

        let forgotten = try await reader.forget(LoginKey.rememberedID(AntigravityProvider.productID, "b"))
        XCTAssertEqual(forgotten?.providers.map(\.id), ["antigravity"])
        history = await reader.history(LoginKey.rememberedID(AntigravityProvider.productID, "b"))
        XCTAssertTrue(history.series.isEmpty)
    }
    func testAReadingWithoutALoginKeepsToTheOneBefore() async {
        let reader = coordinator([reading(40, resetIn: 100, login: "a"), reading(38, resetIn: 100, login: nil)])
        await reader.refreshAll(manual: true) { _ in }
        await reader.refreshAll(manual: true) { _ in }
        let sources = await reader.current().providers
        XCTAssertEqual(sources.map(\.id), ["antigravity"])
        XCTAssertEqual(sources.first?.accountLabel, "a***@gmail.com")
        let history = await reader.history(AntigravityProvider.productID)
        XCTAssertEqual(history.points("week").map(\.value), [40, 38])
    }
    func testTheFirstNamedLoginTakesOverTheHistoryOfBefore() async {
        let claude = "claude-code.subscription"
        let reader = coordinator([reading(60, resetIn: 20, login: "k", id: claude)], scope: "desktop") { store in
            store.record(self.reading(80, resetIn: 20, login: nil, id: claude), scope: "desktop", at: self.now.addingTimeInterval(-3_600))
        }
        await reader.refreshAll(manual: true) { _ in }
        let history = await reader.history(claude)
        XCTAssertEqual(history.points("week").map(\.value), [80, 60])
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("History").path)) ?? []
        XCTAssertEqual(files.sorted(), ["claude-code.subscription@k.json"])
    }
    func testARememberedLoginIsFullAgainAfterItsReset() throws {
        var signedIn = reading(30, resetIn: -2, login: "a")
        signedIn.health = ProviderHealth(state: .healthy, lastSuccess: now.addingTimeInterval(-86_400))
        let kept = try XCTUnwrap(signedIn.remembered(at: now))
        XCTAssertTrue(kept.isRememberedLogin)
        XCTAssertEqual(kept.health?.state, .stale)
        XCTAssertEqual(kept.refilled(at: now).meters.first?.value, 100)
        XCTAssertNil(kept.refilled(at: now).meters.first?.resetAt)
        XCTAssertEqual(kept.refilled(at: now.addingTimeInterval(-3 * 3_600)).meters.first?.value, 30, "not before")
        XCTAssertEqual(signedIn.refilled(at: now).meters.first?.value, 30, "the login read now is never guessed")
        XCTAssertNil(kept.remembered(at: now), "already remembered")
    }
    func testOldReadingsAreSortedWhereTheResetJumped() throws {
        var history = QuotaHistory()
        let change = now.addingTimeInterval(-10 * 3_600)
        // The plugin noted the change five minutes after the readings show it.
        for (minutes, value, reset) in [(-200.0, 20.0, 30.0), (-10, 0, 30), (-5, 89.7, 50), (0, 89, 50), (60, 80, 50)] {
            history.append(QuotaHistoryPoint(at: change.addingTimeInterval(minutes * 60), value: value, resetAt: change.addingTimeInterval(reset * 3_600)), to: "week")
        }
        let parts = history.split(by: [(at: .distantPast, key: "a"), (at: change, key: "b")])
        XCTAssertEqual(parts["a"]?.points("week").map(\.value), [20, 0])
        XCTAssertEqual(parts["b"]?.points("week").map(\.value), [89.7, 89, 80])
        let template = reading(89, resetIn: 50, login: "b")
        let kept = try XCTUnwrap(template.remembered(key: "a", label: "a***@gmail.com", history: try XCTUnwrap(parts["a"])))
        XCTAssertEqual(kept.meters.first?.value, 0)
        XCTAssertEqual(kept.health?.lastSuccess, change.addingTimeInterval(-600))
        XCTAssertEqual(kept.id, LoginKey.rememberedID(AntigravityProvider.productID, "a"))
    }
    func testTheEngineNamesTheAntigravityAccount() throws {
        func reading(_ email: String?) throws -> ProductQuota {
            let identity = email.map { #","identity":{"accountEmail":"\#($0)"}"# } ?? ""
            let json = #"[{"provider":"antigravity","source":"cli","usage":{"primary":{"usedPercent":10,"windowMinutes":10080},"updatedAt":"2026-12-21T02:00:00Z"\#(identity)}}]"#
            return try AntigravityProvider.parse(Data(json.utf8), at: now)
        }
        let signedIn = try reading("someone@gmail.com")
        XCTAssertEqual(signedIn.accountKey, LoginKey.make("antigravity", "someone@gmail.com"))
        XCTAssertEqual(signedIn.accountLabel, "s***e@gmail.com")
        XCTAssertNil(try reading(nil).accountKey)
        XCTAssertNil(try reading("not an address").accountKey)
    }
    func testClaudeLoginsAreKnownByTheirAccountID() throws {
        let id = "4f9a3b0e-2c1d-4e5f-8a7b-9c0d1e2f3a4b"
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("Library/Application Support/Claude"), withIntermediateDirectories: true)
        try Data(#"{"oauthAccount":{"accountUuid":"\#(id)","emailAddress":"c@x.com"}}"#.utf8).write(to: directory.appendingPathComponent(".claude.json"))
        XCTAssertEqual(AccountLabel.claudeAccountID(desktop: false, home: directory), id)
        XCTAssertNil(AccountLabel.claudeAccountID(desktop: true, home: directory))
        try Data(#"{"lastKnownAccountUuid":"not an id"}"#.utf8).write(to: directory.appendingPathComponent("Library/Application Support/Claude/config.json"))
        XCTAssertNil(AccountLabel.claudeAccountID(desktop: true, home: directory))
        XCTAssertEqual(LoginKey.make("claude", id), LoginKey.make("claude", id.uppercased()))
        XCTAssertNotEqual(LoginKey.make("claude", id), LoginKey.make("antigravity", id))
        XCTAssertNil(LoginKey.make("claude", " "))
        XCTAssertEqual(LoginKey.split("antigravity.local@0a1b")?.product, "antigravity.local")
        XCTAssertEqual(LoginKey.split("antigravity.local@0a1b")?.key, "0a1b")
        XCTAssertNil(LoginKey.split("antigravity.local"))
    }
}

private final class Readings: ProductAdapter, @unchecked Sendable {
    private var queue: [ProductQuota]
    private let lock = NSLock()
    let descriptor: ProductDescriptor
    init(_ readings: [ProductQuota]) { queue = readings; descriptor = ProviderCatalog.product(readings[0].id) }
    var minimumRefreshInterval: TimeInterval { 0 }
    func fetchProduct(at date: Date) async throws -> ProductQuota {
        lock.withLock { queue.count > 1 ? queue.removeFirst() : queue[0] }
    }
}
