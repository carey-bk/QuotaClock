import CoreGraphics
import XCTest
@testable import QuotaCore

final class MenuPanelLayoutTests: XCTestCase {
    private typealias M = MenuPanelMetrics
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func content(_ count: Int) -> MenuPanelContent {
        MenuPanelContent(snapshot: QuotaSnapshot(generatedAt: now, providers: (0..<count).map {
            ProviderQuota(id: "source-\($0)", displayName: "Source \($0)", planName: nil,
                limits: [LimitWindow(id: "s", displayName: "5-hour", remainingPercentage: 50)], lastUpdated: now)
        }), now: now)
    }
    private func layout(_ count: Int, _ navigation: MenuPanelNavigation = .init(), detailed: Bool = false, available: Double = 900) -> MenuPanelLayout {
        MenuPanelLayout(content: content(count), navigation: navigation, detailed: detailed, available: available)
    }
    private var fixed: Double { M.margin * 2 + M.cardHeight + M.spacing + M.footerHeight }

    func testHeightFollowsTheNumberOfSources() {
        XCTAssertEqual(layout(0).height, M.emptyHeight + M.margin * 2)
        // A lone source is the featured card; there is no list.
        XCTAssertEqual(layout(1).listViewport, 0)
        XCTAssertEqual(layout(1).height, fixed)
        let seven = layout(7)
        XCTAssertEqual(seven.listViewport, M.listPadding * 2 + M.headingsHeight + 6 * M.rowHeight)
        XCTAssertEqual(seven.height, fixed + M.spacing + seven.listViewport)
        XCTAssertFalse(seven.listScrolls)
        XCTAssertEqual(layout(7, detailed: true).height - seven.height, M.detailedHeight - M.cardHeight)
    }
    func testManySourcesScrollOnlyTheList() {
        let twenty = layout(20, detailed: true)
        XCTAssertEqual(twenty.height, 900)
        XCTAssertTrue(twenty.detailed); XCTAssertTrue(twenty.listScrolls)
        XCTAssertEqual(twenty.listContent, M.listPadding * 2 + M.headingsHeight + 19 * M.rowHeight)
    }
    func testShortScreensGiveUpTheDetailedCardBeforeTheList() {
        let short = layout(7, detailed: true, available: 480)
        XCTAssertFalse(short.detailed)
        XCTAssertEqual(short.height, 480)
        XCTAssertGreaterThanOrEqual(short.listViewport, M.minimumList)
        // Two short rows need less than the minimum list, so the large card still fits.
        XCTAssertTrue(layout(2, detailed: true, available: 520).detailed)
    }
    func testOpeningARowAddsItsCardAndConfirmingAddsLess() {
        var open = MenuPanelNavigation(); open.toggle("source-2")
        XCTAssertEqual(layout(7, open).height - layout(7).height, M.cardHeight + M.actionsHeight + M.insetGap * 2 - M.rowHeight)
        var confirm = open; confirm.confirm("source-3")
        XCTAssertEqual(layout(7, confirm).height - layout(7).height, M.confirmHeight + M.insetGap * 2 - M.rowHeight)
        // State left over from a source that is no longer listed changes nothing.
        var gone = MenuPanelNavigation(); gone.toggle("removed")
        XCTAssertEqual(layout(7, gone), layout(7))
    }
    func testGroupsAddOneHeading() {
        let providers = ["a", "b", "c"].map { name -> ProviderQuota in
            let id = UUID(), account = AccountPresentation(id: id, signature: name, isCurrent: name == "a")
            var value = ProviderQuota(id: DisplaySourceID.make(provider: "codex", account: id), displayName: "Codex", planName: nil,
                limits: [LimitWindow(id: "s", displayName: "5-hour", remainingPercentage: 50)], lastUpdated: now)
            var product = ProductMigration.product(value); product.providerID = "codex"; product.account = account
            value.products = [product]; value.account = account
            return value
        }
        let grouped = MenuPanelContent(snapshot: QuotaSnapshot(generatedAt: now, providers: providers), now: now)
        XCTAssertEqual(MenuPanelLayout.listHeight(grouped), M.listPadding * 2 + M.headingsHeight + M.groupHeight + 2 * M.rowHeight)
    }
    func testPanelHangsBelowTheMenuBarAndStaysOnItsScreen() {
        let screen = CGRect(x: -1280, y: 40, width: 1280, height: 735)
        for alignment in MenuBarAlignment.allCases {
            for x in [-1270.0, -600, -40] {
                let anchor = CGRect(x: x, y: 775, width: 30, height: 25)
                let frame = MenuPanelLayout.frame(anchor: anchor, screen: screen, alignment: alignment)
                XCTAssertEqual(frame.maxY, anchor.minY - 6)
                XCTAssertGreaterThanOrEqual(frame.minY, screen.minY)
                XCTAssertGreaterThanOrEqual(frame.minX, screen.minX); XCTAssertLessThanOrEqual(frame.maxX, screen.maxX)
                XCTAssertEqual(frame.width, M.outerWidth)
            }
        }
    }
}
