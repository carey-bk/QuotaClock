import XCTest
@testable import QuotaCore

final class TokenActivityTests: XCTestCase {
    private let calendar: Calendar = { var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: "Australia/Sydney")!; calendar.firstWeekday = 2; return calendar }()
    private func local(_ month: Int, _ day: Int, year: Int = 2026, hour: Int = 12) -> Date { calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))! }
    private func reported(_ month: Int, _ day: Int, _ tokens: Int64) -> UsageDay { UsageDay(date: TokenActivity.utc.date(from: DateComponents(year: 2026, month: month, day: day))!, tokens: tokens) }

    func testDayCountsTheLargerOfLogsAndAccountReports() {
        var activity = TokenActivity()
        activity.recordLogs("codex", ["2026-10-05": ["gpt-6": 70, "": 5], "2026-10-06": ["gpt-6": 40]])
        activity.recordReport("codex", source: "a", [reported(10, 5, 60), reported(10, 6, 30)])
        activity.recordReport("codex", source: "b", [reported(10, 5, 40)])
        XCTAssertEqual(activity.tokens("codex", on: "2026-10-05"), 100, "both accounts together, not added to the logs")
        XCTAssertEqual(activity.tokens("codex", on: "2026-10-06"), 40, "the account's figure still lags behind")
        XCTAssertEqual(activity.tokens("codex", on: "2026-10-07"), 0)
    }
    func testRecordedDaysNeverShrinkWhenLogsAreCleanedOrReadInParts() {
        var activity = TokenActivity()
        activity.recordLogs("claude-code", ["2026-10-05": ["claude-opus-5-5": 90]])
        activity.recordLogs("claude-code", ["2026-10-05": ["claude-opus-5-5": 20], "junk": ["x": 5], "2026-10-04": [:]])
        XCTAssertEqual(activity.logs, ["2026-10-05": ["claude-code": ["claude-opus-5-5": 90]]])
        activity.recordLogs("claude-code", ["2026-10-05": ["claude-opus-5-5": 80, "claude-haiku-5-5": 30]])
        XCTAssertEqual(activity.tokens("claude-code", on: "2026-10-05"), 110)
    }
    func testServicesIncludeTodayAndCoverTheSameDays() {
        let now = local(10, 6) // The week clocks change.
        var activity = TokenActivity()
        activity.recordLogs("claude-code", ["2026-10-06": ["claude-opus-5-5": 50]])
        activity.recordReport("codex", source: "a", [reported(10, 4, 30), reported(9, 30, 30), reported(9, 29, 500)])
        let services = activity.services(last: 7, of: [("claude-code", "Claude"), ("codex", "Codex"), ("idle", "Idle")], now: now, calendar: calendar)
        XCTAssertEqual(services.map(\.title), ["Codex", "Claude"])
        XCTAssertEqual(services.map(\.total), [60, 50])
        XCTAssertEqual(services[0].days.map { calendar.component(.day, from: $0.date) }, [30, 1, 2, 3, 4, 5, 6])
        XCTAssertEqual(services[1].days.map(\.tokens), [0, 0, 0, 0, 0, 0, 50])
        XCTAssertEqual(activity.totals(last: 2, of: ["claude-code", "codex"], now: now, calendar: calendar).map(\.tokens), [0, 50])
    }
    func testAccountsOfOneServiceKeepTheirOwnDays() {
        var activity = TokenActivity()
        activity.recordLogs("codex", ["2026-10-06": ["gpt-6": 90]])
        activity.recordReport("codex", source: "a", [reported(10, 5, 10), reported(10, 6, 20)]); activity.recordReport("codex", source: "b", [reported(10, 6, 30)])
        func days(_ source: String, shared: Bool) -> [Int64] { activity.days(last: 2, of: source, in: "codex", shared: shared, now: local(10, 6), calendar: calendar).map(\.tokens) }
        XCTAssertEqual(days("a", shared: true), [10, 20]); XCTAssertEqual(days("b", shared: true), [0, 30])
        XCTAssertEqual(days("a", shared: false), [10, 90], "a lone account may count this Mac's logs as its own")
    }
    func testRecentDaysTravelWithTheSnapshotAndMoveOnAtMidnight() async throws {
        let one = AccountPresentation(id: UUID(), signature: "One"), two = AccountPresentation(id: UUID(), signature: "Two")
        func quota(_ id: String, _ account: AccountPresentation? = nil) -> ProviderQuota {
            var value = ProviderQuota(id: account.map { DisplaySourceID.make(provider: id, account: $0.id) } ?? id, displayName: id, planName: nil, limits: [], lastUpdated: local(10, 6))
            value.account = account; return value
        }
        let first = quota("codex", one), second = quota("codex", two), claude = quota("claude-code")
        var activity = TokenActivity()
        activity.recordLogs("claude-code", ["2026-10-05": ["m": 5], "2026-10-06": ["m": 6]])
        activity.recordReport("codex", source: first.id, [reported(10, 6, 20)]); activity.recordReport("codex", source: second.id, [reported(10, 6, 30)])
        let recent = activity.recent(sources: [(first.id, "codex"), (second.id, "codex"), (claude.id, "claude-code")], now: local(10, 6), calendar: calendar)
        XCTAssertEqual(recent.end, "2026-10-06"); XCTAssertEqual(Set(recent.sources.keys), [first.id, second.id])
        func last(_ quota: ProviderQuota, _ now: Date, _ count: Int = 2) -> [Int64] { recent.days(of: quota, last: count, now: now, calendar: calendar).map(\.tokens) }
        XCTAssertEqual(last(claude, local(10, 6)), [5, 6]); XCTAssertEqual(last(second, local(10, 6)), [0, 30])
        XCTAssertEqual(last(claude, local(10, 7, hour: 0)), [6, 0], "a new day begins at nothing")
        XCTAssertEqual(last(claude, local(10, 30)), [0, 0]); XCTAssertEqual(last(claude, local(12, 30)), [0, 0])
        XCTAssertEqual(last(claude, local(10, 5)), [0, 0], "the clock went back")
        XCTAssertEqual(last(quota("codex", AccountPresentation(id: UUID(), signature: "New")), local(10, 6)), [], "an account without figures does not borrow its service's")
        XCTAssertEqual(recent.services([("codex", "Codex"), ("claude-code", "Claude"), ("idle", "Idle")], now: local(10, 7), calendar: calendar).map(\.total), [50, 11])

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let display = SnapshotStore(url: folder.appendingPathComponent("display.json"))
        let coordinator = ProviderRefreshCoordinator(adapters: [any ProviderAdapter](), publisher: SnapshotPublisher(shared: SnapshotStore(url: folder.appendingPathComponent("shared.json")), display: display), existing: nil, enabled: [])
        let published = try await coordinator.setTokens(recent)
        XCTAssertEqual(published?.tokens, recent); XCTAssertEqual(try display.read().tokens, recent)
        let again = try await coordinator.setTokens(recent)
        XCTAssertNil(again, "nothing new to publish")
        let configured = try await coordinator.configure(PlatformPreferences())
        XCTAssertEqual(configured.tokens, recent, "later snapshots keep the figures")
        do { _ = try await coordinator.setTokens(TokenDays(end: "2026-10-06", services: ["a": [-1]])); XCTFail("accepted a negative count") } catch { }
        let kept = await coordinator.current(); XCTAssertEqual(kept.tokens, recent)
    }
    func testModelsMergeEffortLevelsDatesAndApps() {
        var activity = TokenActivity()
        activity.recordLogs("claude-code", ["2026-10-06": ["claude-opus-5-5": 50, "": 900], "2026-10-01": ["claude-haiku-5-5-20261001": 7]])
        activity.recordLogs("antigravity", ["2026-10-06": ["claude-opus-5-5-medium": 5, "gemini-4-neon": 40, "models/gemini-4-hydrogen-tiered-high": 3]])
        func names(_ days: Int) -> [String] { activity.models(last: days, of: ["claude-code", "antigravity"], now: local(10, 6), calendar: calendar).map { "\($0.name) \($0.tokens)" } }
        XCTAssertEqual(names(1), ["claude-opus-5-5 55", "gemini-4-neon 40", "gemini-4-hydrogen 3"])
        XCTAssertEqual(names(7), ["claude-opus-5-5 55", "gemini-4-neon 40", "claude-haiku-5-5 7", "gemini-4-hydrogen 3"])
        XCTAssertEqual(ModelTokens.name("gpt-6.1-codex-max"), "gpt-6.1-codex-max", "part of the name, not an effort level")
        XCTAssertEqual(["gpt-6.3-astra", "claude-opus-5-5", "gemini-4-neon", "llama-5"].map { ModelTokens(name: $0, tokens: 1).makerID }, ["codex", "claude-code", "gemini", nil])
    }
    func testGridEndsTodayAndKeepsMonthNamesApart() {
        let now = local(12, 19) // A Saturday; weeks begin on Monday here.
        var activity = TokenActivity()
        activity.recordLogs("a", ["2026-12-19": ["m": 400], "2026-12-18": ["m": 300], "2026-12-17": ["m": 200], "2026-12-16": ["m": 70], "2026-12-15": ["m": 10]])
        let grid = ActivityGrid(activity.totals(last: 365, of: ["a"], now: now, calendar: calendar), weeks: 8, calendar: calendar)
        XCTAssertEqual(grid.weeks.count, 8); XCTAssertTrue(grid.weeks.allSatisfy { $0.count == 7 })
        XCTAssertEqual(grid.weeks.last?.map { $0?.level }, [0, 1, 2, 3, 4, 4, nil], "by amount; Sunday is still to come")
        XCTAssertEqual(grid.weeks.last?[5]?.tokens, 400)
        XCTAssertEqual(calendar.component(.weekday, from: grid.weeks[0][0]!.date), 2)
        XCTAssertEqual(grid.months.map { calendar.component(.month, from: $0.date) }, [11, 12], "October's last days leave no room for its name")
        for pair in zip(grid.months, grid.months.dropFirst()) { XCTAssertGreaterThanOrEqual(pair.1.week - pair.0.week, 3) }
        let young = ActivityGrid(activity.totals(last: 3, of: ["a"], now: now, calendar: calendar), weeks: 2, calendar: calendar)
        XCTAssertEqual(young.weeks.map { $0.compactMap { $0 }.count }, [0, 3])
        XCTAssertEqual(ActivityGrid([], weeks: 4, calendar: calendar).weeks, [])
    }
    func testRemovingAnAccountForgetsItsDays() {
        var activity = TokenActivity()
        activity.recordLogs("codex", ["2026-10-06": ["gpt-6": 10]]); activity.recordLogs("other", ["2026-10-06": ["x": 1]])
        activity.recordReport("codex", source: "a", [reported(10, 6, 20)]); activity.recordReport("codex", source: "b", [reported(10, 6, 30)])
        activity.remove(source: "a", service: "codex", isLast: false)
        XCTAssertEqual(activity.tokens("codex", on: "2026-10-06"), 30)
        activity.remove(source: "b", service: "codex", isLast: true)
        XCTAssertEqual(activity.tokens("codex", on: "2026-10-06"), 0)
        XCTAssertEqual(activity.tokens("other", on: "2026-10-06"), 1)
    }

    // MARK: Store

    private actor Engine: ProviderEngineTransport {
        private(set) var asked: [String] = []
        func usage(provider: String) async throws -> Data { throw ProviderFetchError.unavailable }
        func cost(provider: String, days: Int) async throws -> Data? {
            asked.append("\(provider) \(days)")
            if provider == "codex" { return Data("[]".utf8) }
            return Data(#"[{"provider":"\#(provider)","daily":[{"date":"2026-10-06","totalTokens":12,"modelBreakdowns":[{"modelName":"m","totalTokens":10}]},{"date":"2026-10-05","totalTokens":true}]}]"#.utf8)
        }
    }
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("activity-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
    func testStoreReadsAYearOnceThenAWeekAndSurvivesRestart() async throws {
        let engine = Engine(), url = try folder().appendingPathComponent("tokens.json"), now = local(10, 6)
        let store = TokenActivityStore(url: url, transport: engine, calendar: calendar)
        let read = await store.readLogs(of: ["claude-code", "codex", "deepseek"], olderThan: 300, now: now)
        XCTAssertEqual(read.logs, ["2026-10-06": ["claude-code": ["m": 10, "": 2]]], "a broken answer changes nothing")
        _ = await store.readLogs(of: ["claude-code"], olderThan: 300, now: now.addingTimeInterval(60))
        _ = await store.readLogs(of: ["claude-code"], olderThan: 300, now: now.addingTimeInterval(301))
        let asked = await engine.asked
        XCTAssertEqual(asked, ["claude 365", "codex 365", "claude 8"])
        let restarted = TokenActivityStore(url: url, transport: engine, calendar: calendar), again = await restarted.current()
        XCTAssertEqual(again, read)
        _ = await restarted.readLogs(of: ["claude-code"], olderThan: 300, now: now.addingTimeInterval(2 * 86_400))
        _ = await restarted.readLogs(of: ["claude-code"], olderThan: 300, now: now.addingTimeInterval(8 * 86_400))
        let later = await engine.asked
        XCTAssertEqual(Array(later.dropFirst(3)), ["claude 8", "claude 365"], "a restart does not count the year again, a week later it is")
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int, 0o600)
    }
    func testStoreTakesReportedDaysAndDropsOldOnes() async throws {
        let store = TokenActivityStore(url: try folder().appendingPathComponent("tokens.json"), transport: Engine(), calendar: calendar)
        var usage = UsageStatistics(dailyHistory: [reported(10, 5, 1)])
        usage.reportedDays = [reported(10, 5, 9), UsageDay(date: local(1, 1, year: 2024), tokens: 4)]
        XCTAssertNil(try JSONDecoder().decode(UsageStatistics.self, from: JSONEncoder().encode(usage)).reportedDays, "snapshots stay small")
        let quota = ProviderQuota(id: "codex.1", displayName: "Codex", planName: nil, limits: [], lastUpdated: local(10, 6), usage: usage)
        let activity = await store.record([quota], now: local(10, 6))
        XCTAssertEqual(activity.reports.values.flatMap { $0.values }, [["2026-10-05": 9]])
    }
    func testUnreadableRecordIsKeptAsideNotOverwritten() async throws {
        let directory = try folder(), url = directory.appendingPathComponent("tokens.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{broken".utf8).write(to: url)
        let value = await TokenActivityStore(url: url, transport: Engine(), calendar: calendar).current()
        XCTAssertEqual(value, TokenActivity())
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: directory.path).contains { $0.contains("corrupt") })
    }
}
