import XCTest
@testable import QuotaCore

final class MenuPanelTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func source(_ id: String, name: String) -> ProviderQuota {
        var value = ProviderQuota(id: id, displayName: name, planName: nil,
            limits: [LimitWindow(id: "s", displayName: "5-hour", remainingPercentage: 50)], lastUpdated: now)
        value.health = ProviderHealth(state: .healthy, lastSuccess: now)
        return value
    }
    private func account(_ name: String, current: Bool = false) -> ProviderQuota {
        let id = UUID(), sourceID = DisplaySourceID.make(provider: "codex", account: id)
        var product = ProductMigration.product(source("codex", name: "Codex"))
        product.account = AccountPresentation(id: id, signature: name, isCurrent: current)
        var value = source(sourceID, name: "Codex"); value.products = [product]; value.account = product.account
        return value
    }
    private func snapshot(_ providers: [ProviderQuota], hero: String, hidden: Set<String> = []) -> QuotaSnapshot {
        var value = QuotaSnapshot(generatedAt: now, providers: providers), preferences = PlatformPreferences()
        preferences.providerDisplay = .init(autoHero: true, menuLimit: 1, saverLimit: 2, heroProviderID: hero)
        preferences.connectionOrder = providers.map(\.id)
        for id in hidden { var p = preferences.preference(id); p.menuBarVisible = false; preferences.display[id] = p }
        value.platformPreferences = preferences
        return value
    }

    func testListsEverySourceOnceWithoutTheOldLimit() {
        let accounts = ["A", "B", "C"].map { account($0) }
        let content = MenuPanelContent(snapshot: snapshot([source("claude-code", name: "Claude Code")] + accounts + [source("deepseek", name: "DeepSeek")], hero: "claude-code"), now: now)
        XCTAssertEqual(content.featured?.id, "claude-code")
        XCTAssertEqual(content.rows.map(\.id), ["group.codex"] + accounts.map(\.id) + ["deepseek"])
        XCTAssertEqual(content.sourceIDs, accounts.map(\.id) + ["deepseek"])
    }
    func testASingleRemainingAccountNeedsNoHeading() {
        let accounts = [account("A"), account("B", current: true)]
        let content = MenuPanelContent(snapshot: snapshot(accounts, hero: "codex"), now: now)
        XCTAssertEqual(content.featured?.id, accounts[1].id)
        XCTAssertEqual(content.rows.count, 1)
        guard case .source(_, let grouped)? = content.rows.first else { return XCTFail("Expected one source row") }
        XCTAssertFalse(grouped)
    }
    func testAnUnknownCodexLoginKeepsEveryAccountListed() {
        let accounts = [account("A"), account("B")]
        let content = MenuPanelContent(snapshot: snapshot(accounts, hero: "codex"), now: now)
        XCTAssertNil(content.featured?.headline)
        XCTAssertEqual(content.sourceIDs, accounts.map(\.id))
    }
    func testHiddenSourcesAndEmptySnapshots() {
        let content = MenuPanelContent(snapshot: snapshot([source("claude-code", name: "Claude Code"), source("deepseek", name: "DeepSeek")], hero: "claude-code", hidden: ["deepseek"]), now: now)
        XCTAssertTrue(content.rows.isEmpty)
        XCTAssertNil(MenuPanelContent(snapshot: nil, now: now).featured)
    }
    func testArrowKeysStopAtTheEnds() {
        var state = MenuPanelNavigation(); let ids = ["a", "b"]
        XCTAssertEqual(state.press(.expand, in: ids), .ignored)
        XCTAssertEqual(state.press(.down, in: ids), .handled); XCTAssertEqual(state.selectedID, "a")
        _ = state.press(.down, in: ids); _ = state.press(.down, in: ids); XCTAssertEqual(state.selectedID, "b")
        _ = state.press(.up, in: ids); _ = state.press(.up, in: ids); XCTAssertEqual(state.selectedID, "a")
        var fresh = MenuPanelNavigation(); _ = fresh.press(.up, in: ids); XCTAssertEqual(fresh.selectedID, "b")
        XCTAssertEqual(fresh.press(.down, in: []), .ignored)
    }
    func testEscapeCollapsesBeforeClosing() {
        var state = MenuPanelNavigation(); state.toggle("a")
        XCTAssertEqual(state.expandedID, "a")
        XCTAssertEqual(state.press(.escape, in: ["a"]), .handled); XCTAssertNil(state.expandedID)
        XCTAssertEqual(state.press(.escape, in: ["a"]), .closePanel)
    }
    func testReturnTogglesARowWhileTheArrowOnlyOpensIt() {
        var state = MenuPanelNavigation(); let ids = ["a", "b"]
        _ = state.press(.down, in: ids)
        _ = state.press(.expand, in: ids); _ = state.press(.expand, in: ids); XCTAssertEqual(state.expandedID, "a")
        _ = state.press(.toggle, in: ids); XCTAssertNil(state.expandedID)
        _ = state.press(.toggle, in: ids); XCTAssertEqual(state.press(.collapse, in: ids), .handled); XCTAssertNil(state.expandedID)
    }
    func testKeysNeverAnswerASwitchConfirmation() {
        var state = MenuPanelNavigation(); let ids = ["a", "b"]
        state.toggle("b"); state.confirm("a")
        XCTAssertNil(state.expandedID); XCTAssertEqual(state.confirmingID, "a")
        XCTAssertEqual(state.press(.toggle, in: ids), .ignored); XCTAssertEqual(state.press(.expand, in: ids), .ignored)
        XCTAssertEqual(state.confirmingID, "a")
        XCTAssertEqual(state.press(.escape, in: ids), .handled); XCTAssertNil(state.confirmingID)
    }
    func testOnlyOneRowIsOpenAndRemovedRowsLetGo() {
        var state = MenuPanelNavigation(); state.toggle("a"); state.toggle("b")
        XCTAssertEqual(state.expandedID, "b")
        state.toggle("b"); XCTAssertNil(state.expandedID)
        state.toggle("b"); state.retain(["a"])
        XCTAssertNil(state.expandedID); XCTAssertNil(state.selectedID)
    }
}
