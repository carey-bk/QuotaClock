import XCTest
@testable import QuotaCore

final class FeedbackReportTests: XCTestCase {
    private let scrub = FeedbackReport.Scrubber(names: ["pat", "Pat Example", "Pats-MacBook", "Team", "x", ""], home: "/Users/pat")

    func testNothingAboutThePersonIsLeft() {
        let text = """
        user pat (Pat Example) on Pats-MacBook at /Users/pat/Library/Logs and /Users/other/x
        Codex Team pat.example+ai@mail.example.com p***t@example.com
        Authorization: Bearer abc.DEF-123 key sk-ant-REDACTED AIzaSyA1234567890abcdefghijklmnopqrstu
        eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozjgNryP4J3jVmNHl0w5N_XgL0n3I9PlFUP0THsR8U
        https://example.com/a/b?token=secret&x=1, codex.subscription.account.3F2504E0-4F89-11D3-9A0C-0305E82C3301 failed: timeout
        """
        let clean = scrub(text)
        for word in ["pat", "Example", "MacBook", "Team", "other", "mail.", "abc.DEF", "sk-ant", "AIza", "eyJ", "secret", "3F2504E0", "dozjg"] {
            XCTAssertNil(clean.range(of: word, options: word == "Example" || word == "Team" ? [] : .caseInsensitive), word + " in " + clean)
        }
        XCTAssertTrue(clean.contains("~/Library/Logs")); XCTAssertTrue(clean.contains("https://example.com/a/b?…"))
        XCTAssertTrue(clean.contains("codex.subscription.account.<id> failed: timeout"))
    }
    func testOrdinaryWordsStay() {
        let line = "12-22 21:40:11.120 E  QuotaClock[812:9f3] [com.quotaclock:refresh] claude usage HTTP 429 retry-after=0 path compatible steam"
        XCTAssertEqual(scrub(line), line)
        XCTAssertEqual(FeedbackReport.Scrubber(names: [], home: "/")("a / b"), "a / b")
    }
    func testCrashReportsStayReadable() {
        let text = #"{"crashReporterKey" : "3F2504E0-4F89-11D3-9A0C-0305E82C3301","incident":"A","uuid":"11111111-2222-3333-4444-555555555555","path":"/Users/pat/x","symbol":"$s10QuotaClock15SnapshotControllerC7refresh8productIDySSSg_tF0123456789"} __CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE0_PERFORM_FUNCTION__"#
        let clean = scrub.crash(text)
        for word in ["3F2504E0", #""incident":"A""#, "pat/"] { XCTAssertFalse(clean.contains(word), clean) }
        for word in ["11111111-2222-3333-4444-555555555555", "$s10QuotaClock15SnapshotControllerC7refresh8productIDySSSg_tF0123456789", "SOURCE0_PERFORM_FUNCTION__"] { XCTAssertTrue(clean.contains(word), clean) }
    }
    func testLogKeepsWhatIsWorthReading() {
        let text = """
        Timestamp               Ty Process[PID:TID]
        2026-12-22 21:00:00.000 Df QuotaClock[1:2] [com.quotaclock:publisher] Published revision=A providers=8
        2026-12-22 21:00:01.000 Df QuotaWidget[1:2] [com.quotaclock:widget] Read revision=A
        2026-12-22 21:00:02.000 E  xctest[1:2] [com.quotaclock:refresh] a.p refresh failed: timeout
        2026-12-22 21:00:03.000 E  QuotaClock[1:2] [com.quotaclock:refresh] claude-code refresh failed: timeout
         NSErrorFailingURLStringKey=https://example.com/?q=1
        2026-12-22 21:00:04.000 Df legacyScreenSaver[1:2] [com.quotaclock:saver] Export read revision=A
        2026-12-22 21:00:05.000 Df QuotaClock[1:2] [com.quotaclock:panel] toggle: opening
        """
        XCTAssertEqual(FeedbackReport.log(text).split(separator: "\n").count, 2)
        XCTAssertTrue(FeedbackReport.log(text, most: 1).hasSuffix("toggle: opening"))
    }
    func testIssueAddressIsFilledInAndNeverTooLong() throws {
        let repository = URL(string: "https://github.com/owner/name")!
        let url = FeedbackReport.issue(repository: repository, title: "图表 1+1 & more", body: "第一行\n#2")
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(url.path, "/owner/name/issues/new"); XCTAssertEqual(items.map(\.value), ["图表 1+1 & more", "第一行\n#2"])
        XCTAssertFalse(url.absoluteString.contains("1+1")); XCTAssertNil(url.fragment)
        XCTAssertLessThan(FeedbackReport.issue(repository: repository, title: "a", body: String(repeating: "长", count: 20_000)).absoluteString.count, 7_200)
    }
    func testTitleIsTheFirstLine() {
        XCTAssertEqual(FeedbackReport.title("\n  Bars vanish \nmore", else: "Feedback"), "Bars vanish")
        XCTAssertEqual(FeedbackReport.title(" \n ", else: "Feedback"), "Feedback")
        XCTAssertEqual(FeedbackReport.title(String(repeating: "a", count: 200), else: "").count, 70)
    }
    func testArchiveHoldsTheFilesAndNothingElse() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let report = FeedbackReport(files: [.init(name: "summary.txt", text: "ok"), .init(name: "log.txt", text: "")])
        let archive = try report.pack(as: "QuotaClock-feedback", in: directory)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["QuotaClock-feedback.zip"])
        let process = Process(), output = Pipe(); process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip"); process.arguments = ["-Z1", archive.path]; process.standardOutput = output
        try process.run(); let names = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self); process.waitUntilExit()
        XCTAssertEqual(names.split(separator: "\n").sorted(), ["QuotaClock-feedback/", "QuotaClock-feedback/summary.txt"])
    }
}
