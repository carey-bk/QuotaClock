import XCTest
@testable import QuotaCore

final class GlobalShortcutTests: XCTestCase {
    func testNeedsTwoModifiersOrAFunctionKey() {
        XCTAssertNil(GlobalShortcut(keyCode: 12, modifiers: [], characters: "q"))
        XCTAssertNil(GlobalShortcut(keyCode: 12, modifiers: .command, characters: "q"))
        XCTAssertNil(GlobalShortcut(keyCode: 12, modifiers: .shift, characters: "q"))
        XCTAssertEqual(GlobalShortcut(keyCode: 12, modifiers: [.option, .control], characters: "q")?.label, "⌃⌥Q")
        XCTAssertEqual(GlobalShortcut(keyCode: 96, modifiers: [], characters: "\u{F708}")?.label, "F5")
        XCTAssertEqual(GlobalShortcut(keyCode: 49, modifiers: [.command, .shift], characters: " ")?.label, "⇧⌘Space")
        XCTAssertNil(GlobalShortcut(keyCode: 200, modifiers: [.command, .shift], characters: ""))
    }
    func testSurvivesStorage() throws {
        let shortcut = try XCTUnwrap(GlobalShortcut(keyCode: 12, modifiers: [.option, .control], characters: "q"))
        XCTAssertEqual(try JSONDecoder().decode(GlobalShortcut.self, from: JSONEncoder().encode(shortcut)), shortcut)
    }
}
