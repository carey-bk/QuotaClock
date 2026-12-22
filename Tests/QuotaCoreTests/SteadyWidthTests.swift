import XCTest
@testable import QuotaCore

final class SteadyWidthTests: XCTestCase {
    private func page(_ room: CGFloat, _ window: CGFloat) -> SteadyWidth { var page = SteadyWidth(); page.measure(room, window: window, followed: false); return page }

    func testALeavingSidebarGivesTheWholeWindowAtOnce() {
        var page = page(735, 980)
        for room in stride(from: CGFloat(742), to: 979, by: 20) {
            page.measure(room, window: 980, followed: false)
            XCTAssertEqual(page.width, 980); XCTAssertEqual(page.target, 980)
        }
        for room: CGFloat in [979.5, 980] { page.measure(room, window: 980, followed: false); XCTAssertEqual(page.width, 980); XCTAssertNil(page.target) }
    }
    func testAReturningSidebarTakesWhatItTookBefore() {
        var page = page(735, 980)
        page.measure(742, window: 980, followed: false); page.measure(980, window: 980, followed: false)
        // On its way the system asks for the old and the new room in turn.
        for room: CGFloat in [977, 980, 958, 980, 936, 980] { page.measure(room, window: 980, followed: false); XCTAssertEqual(page.width, 735) }
        // Nor does a press of the mouse on the way change where the page ends up.
        page.measure(900, window: 980, followed: true); XCTAssertEqual(page.width, 735)
        page.measure(735, window: 980, followed: false)
        XCTAssertEqual(page.width, 735); XCTAssertNil(page.target)
    }
    func testADraggedDividerAndAResizedWindowAreFollowed() {
        var page = page(735, 980)
        page.measure(700, window: 980, followed: true); XCTAssertEqual(page.width, 700)
        page.measure(760, window: 1040, followed: false); XCTAssertEqual(page.width, 760); XCTAssertNil(page.target)
        // The sidebar is remembered as it was left.
        page.measure(800, window: 1040, followed: false); page.measure(1040, window: 1040, followed: false)
        page.measure(1030, window: 1040, followed: false); XCTAssertEqual(page.width, 760)
    }
    func testAnUnknownSidebarIsFollowed() {
        var page = page(980, 980)
        page.measure(960, window: 980, followed: false)
        XCTAssertEqual(page.width, 960); XCTAssertNil(page.target)
    }
    func testAMovementThatEndsElsewhereIsPutRight() {
        var page = page(735, 980)
        page.measure(760, window: 980, followed: false); XCTAssertEqual(page.width, 980)
        page.settle(735, window: 980); XCTAssertEqual(page.width, 735); XCTAssertNil(page.target)
        // A window that changes on the way ends the movement as well.
        page.measure(760, window: 980, followed: false); page.measure(900, window: 1200, followed: false)
        XCTAssertEqual(page.width, 900); XCTAssertNil(page.target)
    }
}
