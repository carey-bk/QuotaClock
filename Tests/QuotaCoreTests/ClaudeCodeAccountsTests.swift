import Foundation
import XCTest
@testable import QuotaCore

final class ClaudeCodeAccountsTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_797_800_000)
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("claude-accounts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testTheAccountOfALoginIsReadFromItsOwnSettings() throws {
        let home = try folder()
        let id = "2b1c6a9e-0f3d-4a7e-9b55-6c1d2e3f4a5b"
        try Data(#"{"oauthAccount":{"accountUuid":"\#(id.uppercased())","emailAddress":"someone@example.com"},"other":1}"#.utf8)
            .write(to: home.appendingPathComponent(".claude.json"))
        let identity = try XCTUnwrap(ClaudeCodeAccountStore.identity(configDirectory: home))
        // The same key as Claude Desktop's login of that account, so the two are known as one.
        XCTAssertEqual(identity.key, LoginKey.make("claude", id))
        XCTAssertEqual(identity.email, "someone@example.com")
        try Data(#"{"oauthAccount":{"accountUuid":"not a uuid"}}"#.utf8).write(to: home.appendingPathComponent(".claude.json"))
        XCTAssertNil(ClaudeCodeAccountStore.identity(configDirectory: home))
    }

    func testSavedAccountsAreKeptPrivatelyAndRenamed() async throws {
        let root = try folder()
        let store = ClaudeCodeAccountStore(root: root, home: root)
        let empty = try await store.accounts()
        XCTAssertEqual(empty, [])
        let account = ProviderAccount(providerID: "claude-code", signature: "Work", identityKey: "k", email: "a@b.co", connection: .independent)
        try JSONEncoder().encode([account]).write(to: root.appendingPathComponent("accounts.json"))
        try await store.rename(account.id, signature: "Home")
        let renamed = try await store.accounts()
        XCTAssertEqual(renamed.map(\.signature), ["Home"])
        XCTAssertEqual(account.productID, "claude-code.subscription.account.\(account.id.uuidString.lowercased())")
        XCTAssertEqual(account.descriptor.displayName, "Claude Subscription")
    }

    func testAnyOtherSavedClaudeAccountCanBeSwitchedTo() {
        let account = ProviderAccount(providerID: "claude-code", signature: "Work", identityKey: "k", connection: .independent)
        XCTAssertTrue(account.switchOption(currentIdentity: nil).canSwitch)
        XCTAssertTrue(account.switchOption(currentIdentity: "other").canSwitch)
        XCTAssertFalse(account.switchOption(currentIdentity: "k").canSwitch)
    }

    func testASavedAccountOfTheDesktopLoginShowsOnceWithItsReading() throws {
        func product(_ id: String, value: Decimal, account: UUID?, key: String?, at success: Date) -> ProductQuota {
            var product = ProductQuota(id: id, providerID: "claude-code", displayName: "Claude",
                meters: [Meter(id: "weekly", displayName: "Weekly", kind: .percentageQuota, value: value, updatedAt: success, reliability: .officialCLI)], at: success)
            product.account = account.map { AccountPresentation(id: $0, signature: "Work") }
            product.accountKey = key
            product.health = ProviderHealth(state: .healthy, lastAttempt: success, lastSuccess: success)
            return product
        }
        let id = UUID()
        let desktop = product("claude-code.subscription", value: 40, account: nil, key: "k", at: now)
        let saved = product("claude-code.subscription.account.x", value: 60, account: id, key: "k", at: now.addingTimeInterval(600))
        let other = product("claude-code.subscription.account.y", value: 90, account: UUID(), key: "j", at: now)
        let merged = ProviderRefreshCoordinator.mergingSavedLogins(apps: { _ in "Desktop" }, [desktop, saved, other])
        XCTAssertEqual(merged[0].loginSources, ["Desktop", "Code"])
        XCTAssertNil(merged[1].loginSources)
        // Read from Terminal's Claude Code, the saved account is no second app, and the note is not shown.
        XCTAssertEqual(ProviderRefreshCoordinator.mergingSavedLogins(apps: { _ in "Code" }, [desktop, saved])[0].loginSources, ["Code"])
        XCTAssertEqual(merged.map(\.id), ["claude-code.subscription.account.x", "claude-code.subscription.account.y"])
        XCTAssertEqual(merged[0].meters.first?.value, 40)
        XCTAssertEqual(merged[0].account?.id, id)
        // Another account beside the Desktop login stays apart.
        XCTAssertEqual(ProviderRefreshCoordinator.mergingSavedLogins([desktop, other]).count, 2)
    }

    func testAFeaturedClaudeStaysShownWhenItsLoginIsASavedAccount() throws {
        var saved = ProviderQuota(id: "claude-code.account.x", displayName: "Claude", planName: nil,
            limits: [LimitWindow(id: "five_hour", displayName: "5-hour", remainingPercentage: 35)], lastUpdated: now)
        saved.account = AccountPresentation(id: UUID(), signature: "Carey", isCurrent: false)
        var preferences = PlatformPreferences()
        preferences.providerDisplay = ProviderDisplayConfiguration(heroProviderID: "claude-code")
        var snapshot = QuotaSnapshot(generatedAt: now, providers: [saved])
        snapshot.platformPreferences = preferences
        XCTAssertEqual(snapshot.automaticDisplayHero?.id, "claude-code.account.x")
        XCTAssertNotEqual(MenuBarIndicator(snapshot: snapshot, now: now).text, "—")
    }
    func testAMergedAccountKeepsItsHistoryBetweenALaunchAndTheFirstReading() async throws {
        let home = try folder(), account = ProviderAccount(providerID: "claude-code", signature: "Work", identityKey: "k", connection: .independent)
        func product(_ id: String, meter: String, key: String?) -> ProductQuota {
            var product = ProductQuota(id: id, providerID: "claude-code", displayName: "Claude",
                meters: [Meter(id: meter, displayName: "Weekly", kind: .percentageQuota, value: 40, updatedAt: now, reliability: .officialCLI)], at: now)
            product.accountKey = key; product.health = ProviderHealth(state: .healthy, lastAttempt: now, lastSuccess: now)
            return product
        }
        var store = QuotaHistoryStore(directory: home.appendingPathComponent("History"))
        store.record(product("claude-code.subscription", meter: "seven_day", key: "k"), scope: "k", at: now)
        store.record(product(account.productID, meter: "secondary", key: "k"), scope: "k", at: now)
        // The kept figures have the other reading's meters and, once written to disk, no key.
        var kept = product(account.productID, meter: "seven_day", key: nil)
        kept.account = AccountPresentation(id: account.id, signature: "Work")
        var provider = ProviderQuota(id: account.sourceID, displayName: "Claude", planName: nil, limits: [], lastUpdated: now)
        provider.products = [kept]; provider.health = kept.health; provider.account = kept.account
        struct Plain: ProductAdapter {
            let descriptor = ProviderCatalog.product("claude-code.subscription")
            var minimumRefreshInterval: TimeInterval { 0 }
            func fetchProduct(at date: Date) async throws -> ProductQuota { throw CocoaError(.featureUnsupported) }
        }
        struct Saved: ProductAdapter, AccountProductAdapter {
            let account: ProviderAccount
            var descriptor: ProductDescriptor { account.descriptor }
            var minimumRefreshInterval: TimeInterval { 0 }
            var presentation: AccountPresentation { AccountPresentation(id: account.id, signature: account.signature) }
            var accountLabel: String? { nil }
            var loginKey: String? { account.identityKey }
            func fetchProduct(at date: Date) async throws -> ProductQuota { throw CocoaError(.featureUnsupported) }
        }
        var preferences = PlatformPreferences(); preferences.enabledProducts = ["claude-code.subscription", account.productID]
        let publisher = SnapshotPublisher(shared: SnapshotStore(url: home.appendingPathComponent("a.json")), display: SnapshotStore(url: home.appendingPathComponent("b.json")))
        let coordinator = ProviderRefreshCoordinator(adapters: [Plain(), Saved(account: account)], publisher: publisher, existing: QuotaSnapshot(generatedAt: now, providers: [provider]),
            preferences: preferences, history: QuotaHistoryStore(directory: home.appendingPathComponent("History")))
        let history = await coordinator.history(account.productID)
        XCTAssertEqual(history.points("seven_day").map(\.value), [40])
    }
}
