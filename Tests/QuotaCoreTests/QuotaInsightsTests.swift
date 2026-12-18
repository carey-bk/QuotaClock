import XCTest
@testable import QuotaCore

final class QuotaInsightsTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testPaceProjectsExhaustionFromElapsedShare() {
        // Half of a 5h window gone with 60% used: the rest burns out in 1h40m, before the reset.
        let reset = now.addingTimeInterval(9_000)
        XCTAssertEqual(QuotaPace.project(remaining: 40, resetAt: reset, window: 18_000, at: now),
                       .runsOut(now.addingTimeInterval(6_000)))
        // 20% used over the same time lasts.
        XCTAssertEqual(QuotaPace.project(remaining: 80, resetAt: reset, window: 18_000, at: now), .lastsUntilReset)
        XCTAssertEqual(QuotaPace.project(remaining: 0, resetAt: reset, window: 18_000, at: now), .runsOut(now))
    }
    func testPaceNeedsAKnownMatureWindow() {
        XCTAssertNil(QuotaPace.project(remaining: 50, resetAt: now.addingTimeInterval(17_900), window: 18_000, at: now))
        XCTAssertNil(QuotaPace.project(remaining: 50, resetAt: nil, window: 18_000, at: now))
        XCTAssertNil(QuotaPace.project(remaining: 50, resetAt: now.addingTimeInterval(100), window: nil, at: now))
        XCTAssertNil(QuotaPace.project(remaining: 50, resetAt: now.addingTimeInterval(-1), window: 18_000, at: now))
        XCTAssertEqual(QuotaPace.window(for: .init(id: "five_hour", displayName: "Session", remainingPercentage: 1)), 18_000)
        XCTAssertEqual(QuotaPace.window(for: .init(id: "seven_day", displayName: "Weekly", remainingPercentage: 1)), 604_800)
        XCTAssertNil(QuotaPace.window(for: .init(id: "monthly", displayName: "Monthly", remainingPercentage: 1)))
    }
    func testMatrixGroupsFamiliesAndWindows() throws {
        let names = ["Gemini 5h", "Gemini Weekly", "Claude/GPT 5h", "Claude/GPT Weekly"]
        let matrix = try XCTUnwrap(QuotaMatrix(names) { $0 })
        XCTAssertEqual(matrix.families, ["Gemini", "Claude/GPT"])
        XCTAssertEqual(matrix.windows, [.fiveHour, .weekly])
        XCTAssertEqual(matrix.item("Claude/GPT", .weekly), "Claude/GPT Weekly")
        XCTAssertNil(QuotaMatrix(["Gemini 5h", "Gemini Weekly"]) { $0 }, "one family is not a grid")
        XCTAssertNil(QuotaMatrix(["Gemini 5h", "Monthly"]) { $0 })
        XCTAssertNil(QuotaMatrix(["Gemini 5h", "Gemini 5h", "Claude 5h"]) { $0 })
    }
}
