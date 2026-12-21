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
}
