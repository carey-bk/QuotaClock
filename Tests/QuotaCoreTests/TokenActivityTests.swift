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
    func testActivityGridEndsWithTodayWhateverItsRows() throws {
        let now = local(12, 19)
        var activity = TokenActivity()
        activity.recordLogs("a", ["2026-12-19": ["m": 400], "2026-12-18": ["m": 300], "2026-12-17": ["m": 200], "2026-12-16": ["m": 70], "2026-12-15": ["m": 10], "2026-11-02": ["m": 5], "2026-11-01": ["m": 5]])
        let first = try XCTUnwrap(activity.firstDay(of: ["a"], calendar: calendar))
        func grid(_ range: ActivityRange, rows: Int, label: Int = 3) -> ActivityGrid {
            ActivityGrid(activity.totals(last: range.days, of: ["a"], now: now, calendar: calendar), rows: rows, since: first, label: label, calendar: calendar)
        }
        for (range, rows, columns) in [(ActivityRange.sixty, 5, 12), (.half, 9, 21), (.year, 12, 31)] {
            let grid = grid(range, rows: rows)
            XCTAssertEqual(grid.columns.count, columns); XCTAssertTrue(grid.columns.allSatisfy { $0.count == rows })
            XCTAssertEqual(grid.cells.count, range.rawValue, "every range shows exactly its days")
            XCTAssertEqual(grid.cells.map(\.date), grid.cells.map(\.date).sorted(), "downwards, then to the right")
            XCTAssertEqual(grid.columns.last?.last??.date, calendar.startOfDay(for: now)); XCTAssertEqual(grid.columns.last?.last??.level, 4)
            XCTAssertEqual(Array(grid.cells.map(\.level).suffix(6)), [0, 1, 2, 3, 4, 4], "by amount")
            XCTAssertEqual(grid.cells.filter(\.isRecorded).count, 49, "from the first of November on")
            for pair in zip(grid.months, grid.months.dropFirst()) { XCTAssertGreaterThanOrEqual(pair.1.column - pair.0.column, 3) }
            XCTAssertTrue(grid.months.dropFirst().allSatisfy { calendar.component(.day, from: $0.date) == 1 })
        }
        XCTAssertEqual(grid(.year, rows: 12).months.map { calendar.component(.month, from: $0.date) }, [2, 4, 6, 8, 10, 12], "where names do not fit, every second one goes")
        XCTAssertEqual(grid(.year, rows: 7).months.count, 12)

        let all = grid(.year, rows: 12).summary(.tokens)
        XCTAssertEqual(all.active, 7); XCTAssertEqual(all.streak, 5); XCTAssertEqual(all.busiest?.tokens, 400)
        XCTAssertNil(grid(.year, rows: 12).summary(.cost).busiest, "no prices, no dearest day")
        XCTAssertEqual(ActivityGrid([], rows: 7, calendar: calendar).columns, [])
    }
    func testActivitySquaresFillTheSameAreaForEveryRange() {
        for width in stride(from: 220.0, through: 900, by: 20) {
            let height = ActivityFit.height(width: width, within: 96...116)
            XCTAssertTrue((96...116).contains(height))
            for range in ActivityRange.allCases {
                let fit = ActivityFit(range.days, width: width, height: height)
                XCTAssertGreaterThanOrEqual(fit.rows * fit.columns, range.days); XCTAssertLessThan((fit.columns - 1) * fit.rows, range.days, "no empty column")
                XCTAssertEqual(fit.stepX * (Double(fit.columns) - ActivityFit.gap), width, accuracy: 0.001)
                XCTAssertEqual(fit.stepY * (Double(fit.rows) - ActivityFit.gap), height, accuracy: 0.001)
                XCTAssertLessThan(fit.skew, log(1.3), "still squares at \(width)")
            }
        }
    }
    func testARangeIsComparedWithTheTimeBeforeIt() {
        func days(_ tokens: [Int64]) -> [ServiceTokens.Day] {
            tokens.enumerated().map { .init(date: calendar.date(byAdding: .day, value: $0.offset - tokens.count + 1, to: local(12, 19))!, tokens: $0.element, cost: CostEstimate(usd: Double($0.element) / 10)) }
        }
        let today = days(Array(repeating: 100, count: 6) + Array(repeating: 20, count: 7) + [30])
        XCTAssertEqual(UsageRange.today.reach, today.count)
        XCTAssertEqual(UsageRange.today.share(today, .tokens, since: nil) ?? 0, 1.5, accuracy: 0.001, "against the mean of the last seven days")
        let weeks = days(Array(repeating: 40, count: 7) + Array(repeating: 10, count: 7))
        XCTAssertEqual(UsageRange.week.share(weeks, .cost, since: weeks[0].date) ?? 0, 0.25, accuracy: 0.001)
        XCTAssertNil(UsageRange.week.share(weeks, .tokens, since: weeks[1].date), "half a week of records is nothing to compare with")
        XCTAssertNil(UsageRange.month.share(weeks, .tokens, since: weeks[0].date))
        XCTAssertEqual(UsageRange.mean(weeks, since: nil)?.tokens, 25)
        XCTAssertEqual(UsageRange.mean(weeks, since: weeks[7].date)?.cost?.usd ?? 0, 1, accuracy: 0.001, "days before the first record do not count")
        XCTAssertNil(UsageRange.mean([], since: nil))
    }
    func testTheMonthBeginsOnItsFirstDay() {
        var activity = TokenActivity()
        activity.recordLogs("a", ["2026-11-30": ["m": 1_000], "2026-12-01": ["m": 5], "2026-12-02": ["m": 7]])
        let month = activity.month(of: ["a"], now: local(12, 2), calendar: calendar)
        XCTAssertEqual(month.map(\.tokens), [5, 7])
        XCTAssertEqual(activity.month(of: ["a"], now: local(12, 1), calendar: calendar), [], "on the first it is today alone")
        XCTAssertEqual(activity.month(of: ["a"], now: local(12, 31), calendar: calendar).count, 31)
    }
    func testFiguresRankByTheChosenUnit() {
        func service(_ id: String, _ tokens: Int64, _ usd: Double?) -> ServiceTokens {
            ServiceTokens(id: id, title: id, days: [.init(date: local(12, 18), tokens: tokens, cost: usd.map { CostEstimate(usd: $0) }), .init(date: local(12, 19), tokens: 0)])
        }
        let services = [service("a", 30, 1), service("b", 20, 9), service("c", 10, nil), service("d", 5, nil)]
        XCTAssertEqual(services.ranked(by: .tokens) { $0.value($1) }.map(\.id), ["a", "b", "c", "d"])
        XCTAssertEqual(services.ranked(by: .cost) { $0.value($1) }.map(\.id), ["b", "a", "c", "d"], "those without a price keep their order at the end")
        let sum = ServiceTokens.sum(services.flatMap(\.days))
        XCTAssertEqual(sum?.tokens, 65); XCTAssertEqual(sum?.cost?.usd, 10); XCTAssertNil(ServiceTokens.sum([]))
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
        let store = TokenActivityStore(url: url, transport: engine, calendar: calendar, ledger: url.appendingPathExtension("none"))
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

    // MARK: API Cost & Weekly Quota Windows

    func testParseScanExtractsCostsUnpricedHourlyAndCodexWindows() throws {
        let codexJSON = Data(#"""
        [{
          "provider": "codex",
          "daily": [{
            "date": "2026-12-19",
            "totalTokens": 1200,
            "totalCost": 1.75,
            "modelBreakdowns": [
              {"modelName": "gpt-6.3-astra", "totalTokens": 700, "cost": 1.25},
              {"modelName": "experimental-x", "totalTokens": 300, "unpricedTokens": 300}
            ]
          }],
          "hourly": [
            {"hour": "2026-12-19T10:00:00Z", "totalTokens": 900, "totalCost": 1.25},
            {"hour": "2026-12-19T11:00:00Z", "totalTokens": 300, "unpricedTokens": 300}
          ],
          "codexWindows": [
            {"planType": "Plus", "secondaryResetAt": 1798051535, "totalTokens": 900, "totalCost": 1.25},
            {"planType": "team", "secondaryResetAt": 1797984257, "totalTokens": 300, "totalCost": 0.50, "unpricedTokens": 100}
          ]
        }]
        """#.utf8)
        let scan = try TokenLogs.parseScan(codexJSON, engineID: "codex")
        XCTAssertEqual(scan.days["2026-12-19"], ["gpt-6.3-astra": 700, "experimental-x": 300, "": 200])
        XCTAssertEqual(scan.costs["2026-12-19"]?["gpt-6.3-astra"], CostEstimate(usd: 1.25, unpricedTokens: 0))
        XCTAssertEqual(scan.costs["2026-12-19"]?["experimental-x"], CostEstimate(usd: 0, unpricedTokens: 300))
        XCTAssertEqual(scan.costs["2026-12-19"]?[""], CostEstimate(usd: 0.50, unpricedTokens: 0))
        XCTAssertEqual(scan.hourly.count, 2)
        XCTAssertEqual(scan.hourly[1].unpricedTokens, 300)
        XCTAssertEqual(scan.codexWindows.count, 2)
        XCTAssertEqual(scan.codexWindows[0].planType, "plus")
        XCTAssertEqual(scan.codexWindows[1].unpricedTokens, 100)

        let nonUSDJSON = Data(#"""
        [{
          "provider": "claude",
          "currencyCode": "CNY",
          "daily": [{"date": "2026-12-19", "totalTokens": 500, "totalCost": 3.5, "modelBreakdowns": [{"modelName": "m", "totalTokens": 500, "cost": 3.5}]}],
          "hourly": [{"hour": "2026-12-19T10:00:00Z", "totalTokens": 500, "totalCost": 3.5}]
        }]
        """#.utf8)
        let cnyScan = try TokenLogs.parseScan(nonUSDJSON, engineID: "claude")
        XCTAssertEqual(cnyScan.days["2026-12-19"], ["m": 500])
        XCTAssertTrue(cnyScan.costs.isEmpty, "non-USD currencies must never mix into USD totals")
        XCTAssertTrue(cnyScan.hourly.isEmpty)
    }

    func testCostsAggregateAcrossServicesModelsAndRepricingUpdates() {
        let now = local(12, 19)
        var activity = TokenActivity()
        activity.recordLogScan("antigravity", TokenLogScan(
            days: ["2026-12-19": ["gemini-4-neon-h": 100, "gemini-4-argon-trial": 50]],
            costs: ["2026-12-19": [
                "gemini-4-neon-h": CostEstimate(usd: 0, unpricedTokens: 100),
                "gemini-4-argon-trial": CostEstimate(usd: 0.40, unpricedTokens: 0)
            ]]))
        XCTAssertEqual(activity.cost("antigravity", on: "2026-12-19"), CostEstimate(usd: 0.40, unpricedTokens: 100))

        // Repricing with identical token total replaces unpriced estimate when unpricedTokens decreases.
        activity.recordLogScan("antigravity", TokenLogScan(
            days: ["2026-12-19": ["gemini-4-neon-h": 100, "gemini-4-argon-trial": 50]],
            costs: ["2026-12-19": [
                "gemini-4-neon-h": CostEstimate(usd: 1.10, unpricedTokens: 0),
                "gemini-4-argon-trial": CostEstimate(usd: 0.40, unpricedTokens: 0)
            ]]))
        XCTAssertEqual(activity.cost("antigravity", on: "2026-12-19"), CostEstimate(usd: 1.50, unpricedTokens: 0))

        activity.recordLogScan("claude-code", TokenLogScan(
            days: ["2026-12-19": ["claude-opus-5-5-medium": 200]],
            costs: ["2026-12-19": ["claude-opus-5-5-medium": CostEstimate(usd: 2.50, unpricedTokens: 20)]]))
        // DeepSeek reports tokens without USD cost; USD totals must exclude it rather than inventing $0.
        activity.recordReport("deepseek", source: "deepseek", [reported(12, 19, 80)])

        let services = activity.services(last: 7, of: [("claude-code", "Claude"), ("antigravity", "Antigravity"), ("deepseek", "DeepSeek")], now: now, calendar: calendar)
        XCTAssertEqual(services.map(\.id), ["claude-code", "antigravity", "deepseek"])
        XCTAssertEqual(services[0].cost, CostEstimate(usd: 2.50, unpricedTokens: 20))
        XCTAssertEqual(services[1].cost, CostEstimate(usd: 1.50, unpricedTokens: 0))
        XCTAssertNil(services[2].cost)

        let folded = ServiceTokens.folded(services, limit: 2, title: "Other")
        XCTAssertEqual(folded.count, 2)
        XCTAssertEqual(folded[1].cost, CostEstimate(usd: 1.50, unpricedTokens: 0))

        let totals = activity.totals(last: 2, of: ["claude-code", "antigravity", "deepseek"], now: now, calendar: calendar)
        XCTAssertEqual(totals.last?.tokens, 430)
        XCTAssertEqual(totals.last?.cost, CostEstimate(usd: 4.00, unpricedTokens: 20))

        let models = activity.models(last: 7, of: ["claude-code", "antigravity"], now: now, calendar: calendar)
        XCTAssertEqual(models.map(\.name), ["claude-opus-5-5", "gemini-4-neon", "gemini-4-argon"])
        XCTAssertEqual(models[0].cost, CostEstimate(usd: 2.50, unpricedTokens: 20))
        XCTAssertEqual(models[1].cost, CostEstimate(usd: 1.10, unpricedTokens: 0))
        XCTAssertEqual(models[2].cost, CostEstimate(usd: 0.40, unpricedTokens: 0))
    }

    /// As on 2026-12-19: Claude Desktop and a saved Claude Code account both read the logs of this Mac.
    func testLoginsThatReadTheSameLogsAreNotAddedUp() {
        let day = ISO8601DateFormatter().date(from: "2026-12-19T00:00:00Z")!, key = "2026-12-19"
        var activity = TokenActivity()
        for source in ["claude-code", "claude-code.account.x"] { activity.recordReport("claude-code", source: source, [UsageDay(date: day, tokens: 196)]) }
        XCTAssertEqual(activity.tokens("claude-code", on: key), 196)
        activity.recordLogs("claude-code", [key: ["claude-opus-5-5": 200]])
        XCTAssertEqual(activity.tokens("claude-code", on: key), 200, "the logs were read after the report")
        for source in ["codex.account.a", "codex.account.b"] { activity.recordReport("codex", source: source, [UsageDay(date: day, tokens: 50)]) }
        XCTAssertEqual(activity.tokens("codex", on: key), 100, "Codex accounts each count their own")
    }

    func testQuotaWindowCostAlignsHourlyToExactResetWindow() {
        let weekEnd = Date(timeIntervalSince1970: 1_797_775_200) // exact top-of-hour boundary
        let weekStart = weekEnd.addingTimeInterval(-604_800)
        let now = weekEnd.addingTimeInterval(-3_600)
        // Simulate 1-second early jitter on reported resetAt (e.g. 21:59:59 instead of 22:00:00).
        let jitteredReset = weekEnd.addingTimeInterval(-1)
        let limit = LimitWindow(id: "seven_day", displayName: "Weekly", remainingPercentage: 30, resetAt: jitteredReset, windowDuration: 604_800)
        let quota = ProviderQuota(id: "claude-code", displayName: "Claude", planName: "Max", limits: [limit], lastUpdated: now)
        let presentation = SourcePresentation(quota, now: now)

        var activity = TokenActivity()
        XCTAssertNil(activity.quotaWindowCost(for: presentation, provider: quota, among: [presentation], now: now))

        activity.recordLogScan("claude-code", TokenLogScan(
            days: ["2026-12-19": ["claude-opus-5-5": 100]],
            hourly: [
                HourlyUsage(hour: weekStart.addingTimeInterval(-3_600), tokens: 999, costUSD: 42.07), // previous quota week
                HourlyUsage(hour: weekStart, tokens: 300, costUSD: 120.00),
                HourlyUsage(hour: weekEnd.addingTimeInterval(-3_600), tokens: 200, costUSD: 70.46, unpricedTokens: 15),
                HourlyUsage(hour: weekEnd, tokens: 888, costUSD: 99.00) // next quota week
            ]))

        let window = activity.quotaWindowCost(for: presentation, provider: quota, among: [presentation], now: now)
        XCTAssertNotNil(window)
        XCTAssertEqual(window?.tokens, 500)
        XCTAssertEqual(window?.cost.usd ?? -1, 190.46, accuracy: 0.0001)
        XCTAssertEqual(window?.cost.unpricedTokens, 15)
        XCTAssertEqual(window?.isAmbiguous, false)

        // Window that has not started yet should not show a quota-week cost.
        let notStartedLimit = LimitWindow(id: "seven_day", displayName: "Weekly", remainingPercentage: 100, resetAt: now.addingTimeInterval(604_800), windowDuration: 604_800)
        let notStartedQuota = ProviderQuota(id: "claude-code", displayName: "Claude", planName: "Max", limits: [notStartedLimit], lastUpdated: now)
        let notStartedPres = SourcePresentation(notStartedQuota, now: now)
        XCTAssertNil(activity.quotaWindowCost(for: notStartedPres, provider: notStartedQuota, among: [notStartedPres], now: now))
    }

    func testCodexQuotaWindowMatchesPerAccountAndDetectsAmbiguity() {
        let now = Date(timeIntervalSince1970: 1_797_700_000)
        func codex(_ id: String, plan: String, resetAt: Int64) -> (ProviderQuota, SourcePresentation) {
            let account = AccountPresentation(id: UUID(), signature: id)
            let limit = LimitWindow(id: "weekly", displayName: "Weekly", remainingPercentage: 60, resetAt: Date(timeIntervalSince1970: Double(resetAt)), windowDuration: 604_800)
            var quota = ProviderQuota(id: DisplaySourceID.make(provider: "codex", account: account.id), displayName: "Codex", planName: plan, limits: [limit], lastUpdated: now)
            quota.account = account
            return (quota, SourcePresentation(quota, now: now))
        }
        let (hanzQ, hanzP) = codex("hanz", plan: "Plus", resetAt: 1_798_051_535)
        let (aliceQ, aliceP) = codex("alice", plan: "Team", resetAt: 1_797_984_257)
        let (teamQ, teamP) = codex("team", plan: "Team", resetAt: 1_797_980_296)
        let (idleQ, idleP) = codex("idle", plan: "Plus", resetAt: 1_798_255_939)
        let all = [hanzP, aliceP, teamP, idleP]

        var activity = TokenActivity()
        activity.recordLogScan("codex", TokenLogScan(
            days: ["2026-12-19": ["gpt-6.3-astra": 100]],
            codexWindows: [
                CodexWindowUsage(planType: "plus", secondaryResetAt: 1_798_051_500, tokens: 75_000_000, costUSD: 48.81), // 35s jitter
                CodexWindowUsage(planType: "team", secondaryResetAt: 1_797_984_260, tokens: 47_000_000, costUSD: 4.94),
                CodexWindowUsage(planType: "team", secondaryResetAt: 1_797_980_296, tokens: 34_000_000, costUSD: 9.56)
            ]))

        let hanzWin = activity.quotaWindowCost(for: hanzP, provider: hanzQ, among: all, now: now)
        XCTAssertEqual(hanzWin?.tokens, 75_000_000)
        XCTAssertEqual(hanzWin?.cost.usd ?? -1, 48.81, accuracy: 0.0001)
        XCTAssertEqual(hanzWin?.isAmbiguous, false)

        let aliceWin = activity.quotaWindowCost(for: aliceP, provider: aliceQ, among: all, now: now)
        XCTAssertEqual(aliceWin?.cost.usd ?? -1, 4.94, accuracy: 0.0001)

        let teamWin = activity.quotaWindowCost(for: teamP, provider: teamQ, among: all, now: now)
        XCTAssertEqual(teamWin?.cost.usd ?? -1, 9.56, accuracy: 0.0001)

        // An account that was not used on this Mac has nothing to show.
        XCTAssertNil(activity.quotaWindowCost(for: idleP, provider: idleQ, among: all, now: now))

        // Two same-plan accounts within 180s are flagged ambiguous; a different-plan account at the same timestamp is not.
        let (_, clashTeamP) = codex("team2", plan: "Team", resetAt: 1_797_984_310)
        let (diffPlanQ, diffPlanP) = codex("plusSameTime", plan: "Plus", resetAt: 1_797_984_260)
        let withClash = all + [clashTeamP, diffPlanP]
        XCTAssertEqual(activity.quotaWindowCost(for: aliceP, provider: aliceQ, among: withClash, now: now)?.isAmbiguous, true)
        XCTAssertNil(activity.quotaWindowCost(for: diffPlanP, provider: diffPlanQ, among: withClash, now: now), "What the team account used is not shown for the Plus account")

        // Single Codex account without codexWindows falls back to hourly slicing.
        var hourlyOnly = TokenActivity()
        hourlyOnly.recordLogScan("codex", TokenLogScan(
            days: ["2026-12-19": ["gpt-6.3-astra": 500]],
            hourly: [HourlyUsage(hour: Date(timeIntervalSince1970: 1_798_051_200 - 3_600), tokens: 500, costUSD: 2.10)]))
        let singleWin = hourlyOnly.quotaWindowCost(for: hanzP, provider: hanzQ, among: [hanzP], now: now)
        XCTAssertEqual(singleWin?.cost.usd ?? -1, 2.10, accuracy: 0.0001)
    }

    func testCostCoverageTellsWhatOtherDevicesUsed() {
        let now = ISO8601DateFormatter().date(from: "2026-12-19T12:00:00Z")!, calendar = TokenActivity.utc
        var activity = TokenActivity()
        activity.recordLogScan("codex", TokenLogScan(days: ["2026-12-18": ["gpt-6.2-sol": 40], "2026-12-19": ["gpt-6.2-sol": 10]],
                                                     costs: ["2026-12-18": ["gpt-6.2-sol": CostEstimate(usd: 4)], "2026-12-19": ["gpt-6.2-sol": CostEstimate(usd: 1)]]))
        activity.recordReport("codex", source: "a", [UsageDay(date: ISO8601DateFormatter().date(from: "2026-12-18T00:00:00Z")!, tokens: 100)])
        let days = activity.services(last: 2, of: [("codex", "Codex")], now: now, calendar: calendar)[0].days
        XCTAssertEqual(days.map(\.tokens), [100, 10])
        XCTAssertEqual(days.map(\.localTokens), [40, 10])
        XCTAssertEqual(ServiceTokens.costCoverage(days), 45)
        XCTAssertNil(ServiceTokens.costCoverage(days.suffix(1)), "Everything was used on this Mac")
        XCTAssertNil(ServiceTokens.costCoverage([]))
        XCTAssertEqual(activity.totals(last: 2, of: ["codex"], now: now, calendar: calendar).map(\.localTokens), [40, 10])
    }

    private actor PricedEngine: ProviderEngineTransport {
        private(set) var asked: [String] = []
        func usage(provider: String) async throws -> Data { throw ProviderFetchError.unavailable }
        func cost(provider: String, days: Int) async throws -> Data? {
            asked.append("\(provider) \(days)")
            return Data(#"[{"provider":"\#(provider)","daily":[{"date":"2026-10-06","totalTokens":10,"totalCost":0.25,"modelBreakdowns":[{"modelName":"claude-opus-5-5","totalTokens":10,"cost":0.25}]}]}]"#.utf8)
        }
    }

    func testRecordOfAnOlderAppCountsTheYearOnceMoreForItsCosts() async throws {
        let directory = try folder(), url = directory.appendingPathComponent("tokens.json"), now = local(10, 6)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // The year was counted today, but by an app that only took over the tokens.
        let legacy = Data(#"{"version":1,"logs":{"2026-10-06":{"claude-code":{"claude-opus-5-5":10}}},"reports":{},"yearCounted":{"claude-code":"2026-10-06"}}"#.utf8)
        try legacy.write(to: url)

        let engine = PricedEngine()
        let store = TokenActivityStore(url: url, transport: engine, calendar: calendar)
        let first = await store.readLogs(of: ["claude-code"], olderThan: 300, now: now)
        XCTAssertEqual(first.cost("claude-code", on: "2026-10-06"), CostEstimate(usd: 0.25, unpricedTokens: 0))
        _ = await store.readLogs(of: ["claude-code"], olderThan: 300, now: now.addingTimeInterval(301))
        let asked = await engine.asked
        XCTAssertEqual(asked, ["claude 365", "claude 8"], "the whole year once, then the usual eight days")
        let restarted = TokenActivityStore(url: url, transport: engine, calendar: calendar)
        _ = await restarted.readLogs(of: ["claude-code"], olderThan: 300, now: now.addingTimeInterval(900))
        let later = await engine.asked
        XCTAssertEqual(later.last, "claude 8", "it stays known after a restart")
    }
}

private extension TokenActivity {
    /// What the running turn of a source's weekly quota took on this Mac, going by the figures on show alone.
    func quotaWindowCost(for source: SourcePresentation, provider: ProviderQuota, among all: [SourcePresentation], now: Date) -> QuotaWindowCost? {
        func turns(_ source: SourcePresentation) -> [QuotaCycle] {
            source.windows.first { $0.span == .weekly }.flatMap { QuotaCycle.turns(of: source, history: QuotaHistory(), now: now)[$0.id] } ?? []
        }
        let own = turns(source)
        return own.last.flatMap { usage(of: $0, source: source, cycles: own, others: all.filter { $0.id != source.id }.map { ($0, turns($0)) }, now: now)?.local }
    }
}
