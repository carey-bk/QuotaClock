import XCTest
@testable import QuotaCore

final class AccountLabelTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testMasksTheNameAndKeepsTheDomain() {
        XCTAssertEqual(AccountLabel.masked("person@example.com"), "p***n@example.com")
        XCTAssertEqual(AccountLabel.masked(" ab@example.com "), "a***@example.com")
        XCTAssertEqual(AccountLabel.masked("a@example.com"), "a***@example.com")
        for invalid in [nil, "", "person", "@example.com", "person@", "person@host", "a b@example.com", "person@example."] {
            XCTAssertNil(AccountLabel.masked(invalid), invalid ?? "nil")
        }
    }
    func testClaudeDesktopNeedsTheSameAccountInBothApps() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let desktop = home.appendingPathComponent("Library/Application Support/Claude")
        try FileManager.default.createDirectory(at: desktop, withIntermediateDirectories: true)
        XCTAssertNil(AccountLabel.claude(desktop: false, home: home))
        try Data(#"{"oauthAccount":{"accountUuid":"one","emailAddress":"person@example.com"}}"#.utf8).write(to: home.appendingPathComponent(".claude.json"))
        XCTAssertEqual(AccountLabel.claude(desktop: false, home: home), "p***n@example.com")
        XCTAssertNil(AccountLabel.claude(desktop: true, home: home))
        let config = desktop.appendingPathComponent("config.json")
        try Data(#"{"lastKnownAccountUuid":"two"}"#.utf8).write(to: config)
        XCTAssertNil(AccountLabel.claude(desktop: true, home: home))
        try Data(#"{"lastKnownAccountUuid":"one"}"#.utf8).write(to: config)
        XCTAssertEqual(AccountLabel.claude(desktop: true, home: home), "p***n@example.com")
    }
    func testLabelReachesTheMenuButNotTheScreenSaverExport() throws {
        var provider = ProviderQuota(id: "antigravity", displayName: "Antigravity", planName: nil,
            limits: [LimitWindow(id: "s", displayName: "5-hour", remainingPercentage: 50)], lastUpdated: now)
        provider.accountLabel = AccountLabel.masked("person@example.com")
        let snapshot = QuotaSnapshot(generatedAt: now, providers: [provider])
        XCTAssertEqual(MenuPanelContent(snapshot: snapshot, now: now).featured?.accountLabel, "p***n@example.com")
        let export = String(decoding: try JSONEncoder().encode(snapshot.displayProjection()), as: UTF8.self)
        XCTAssertFalse(export.contains("example.com"))
    }
}
