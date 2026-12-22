import XCTest
@testable import QuotaCore

/// Turns of a quota window, put together from readings like those that real accounts gave.
final class QuotaCycleTests: XCTestCase {
    private let week: TimeInterval = 604_800
    private let now = Date(timeIntervalSince1970: 1_797_768_000) // 2026-12-20 12:00 UTC
    private func at(_ hours: Double) -> Date { now.addingTimeInterval((hours * 3_600).rounded()) }
    /// Hour of the reading, percent left, hour of the reported reset. All counted from now.
    private func turns(_ readings: [(Double, Double, Double?)]) -> [QuotaCycle] {
        QuotaCycle.all(readings.map { QuotaHistoryPoint(at: at($0.0), value: $0.1, resetAt: $0.2.map(at)) }, duration: week, now: now)
    }

    func testAnEarlyResetEndsTheTurnAndTheNextBeginsWithItsFirstUse() {
        let found = turns([(-100, 100, 68), (-90, 80, 68), (-60, 40, 68),
                           (-50, 100, 118), (-49.75, 100, 118.25), (-45, 100, 122.95), // untouched: the reset moves along
                           (-40, 99, 128), (-30, 90, 128.1), (0, 84, 128.1)])
        XCTAssertEqual(found.map(\.ending), [.early, .running])
        XCTAssertEqual(found.map(\.start), [at(-100), at(-39.9)])
        XCTAssertEqual(found.map(\.end), [at(-50), at(128.1)])
        XCTAssertEqual(found.map(\.remaining), [40, 84])
        XCTAssertEqual(found.map(\.beginsFull), [true, true])
        XCTAssertEqual(found[1].points.first?.at, at(-39.9), "a reading from before the settled start still counts")
        XCTAssertEqual(found[1].resets, at(128)...at(128.1))
    }
    /// As on 2026-12-19 and 20: first one account alone came back, hours later all of them did.
    func testWhyATurnEndedEarlyIsToldByTheOtherAccounts() {
        let one = turns([(-40, 41, 98), (-25, 24, 98), (-24.9, 100, 143.1), (-24.8, 97, 143.1), (-6.4, 56, 143.1), (-6, 100, 162), (-2, 99, 166), (0, 84, 166)])
        let two = turns([(-40, 37, 64), (-25, 18, 64), (-6.4, 0, 64), (-6, 100, 162), (-4, 98, 164), (0, 78, 164)])
        let three = turns([(-40, 67, 84), (-6.4, 23, 84), (-5.9, 100, 162.1), (-4, 96, 164.1), (0, 80, 164.1)])
        XCTAssertEqual(one.map(\.ending), [.early, .early, .running])
        XCTAssertEqual(one.map { $0.cause(among: [two, three]) }, [.alone, .everyone, nil])
        XCTAssertEqual(two.map { $0.cause(among: [one, three]) }, [.everyone, nil])
        XCTAssertEqual(one.map { $0.cause(among: []) }, [nil, nil, nil], "a single account has nothing to compare with")
        XCTAssertEqual(one.map { $0.cause(among: [[]]) }, [nil, nil, nil])
        var told = one[0]; told.usedReset = true
        XCTAssertEqual(told.cause(among: [two, three]), .reset)
    }
    func testAResetThatWentMissingAtThatMomentWasUsed() throws {
        func product(_ left: Decimal, _ reset: Double, resets: Int?) -> ProductQuota {
            let meter = Meter(id: "week", displayName: "Weekly", kind: .percentageQuota, value: left, unit: "%", resetAt: at(reset), updatedAt: now, reliability: .officialLocalState)
            var product = ProductQuota(id: "x.subscription", providerID: "x", displayName: "X", meters: [meter], at: now)
            product.bankResetCount = resets
            return product
        }
        func history(_ readings: [(Double, Decimal, Double, Int?)]) -> QuotaHistory {
            var history = QuotaHistory()
            for reading in readings { _ = history.record(product(reading.1, reading.2, resets: reading.3), at: at(reading.0)) }
            return history
        }
        let window = source([("week", "Weekly", 84, 166, week)])
        func used(_ history: QuotaHistory) -> [Bool] { QuotaCycle.turns(of: window, history: history, now: now)["week"]?.map(\.usedReset) ?? [] }
        let recorded = history([(-40, 41, 98, 2), (-30, 30, 98, 2), (-25, 24, 98, 2), (-24.9, 100, 143.1, 1), (-24.5, 97, 143.1, 1), (-6.4, 56, 143.1, 1), (-6, 100, 162, 1), (-2, 99, 166, 1)])
        XCTAssertEqual(recorded.resetCounts?.map(\.count), [2, 1], "kept only when the number changes")
        XCTAssertEqual(used(recorded), [true, false, false], "the later reset cost none")
        XCTAssertEqual(used(history([(-40, 41, 98, nil), (-25, 24, 98, nil), (-24.9, 100, 143.1, nil), (-24.5, 97, 143.1, nil)])), [false, false, false])
        // An unused reset that merely passed its date is gone as well, but nothing came back with it.
        XCTAssertEqual(used(history([(-40, 41, 98, 1), (-30, 30, 98, 0), (-25, 24, 98, 0), (-24.9, 100, 143.1, 0), (-24.5, 97, 143.1, 0)])), [false, false, false])
        let saved = try JSONEncoder().encode(recorded)
        XCTAssertEqual(try JSONDecoder().decode(QuotaHistory.self, from: saved).resetCounts, recorded.resetCounts)
        let old = try JSONDecoder().decode(QuotaHistory.self, from: Data(#"{"version":1,"series":{}}"#.utf8))
        XCTAssertNil(old.resetCounts); XCTAssertEqual(old.resetsGone, [])
    }
    func testAnUntouchedWindowIsNoTurn() {
        XCTAssertEqual(turns((0..<20).map { (Double($0) - 19, 100, Double($0) - 19 + 168) }), [])
        // One answer was five minutes old when it came and looks as if the window had begun.
        XCTAssertEqual(turns([(-3, 100, 165), (-2, 100, 165.9), (0, 100, 168)]), [])
        XCTAssertEqual(turns([(-30, 40, -2), (-1, 100, nil), (0, 100, nil)]).map(\.ending), [.reset], "some services name no reset then")
        XCTAssertEqual(turns([(-30, 40, 10), (-1, 100, nil)]).map(\.ending), [.early])
        XCTAssertEqual(QuotaCycle.all([], duration: week, now: now), [])
    }
    func testAnotherLoginCutsTheTurnWithoutCallingItAReset() {
        // Both accounts reset within the same hour, as happened on this very Mac.
        let found = turns([(-45, 20, -9), (-34.1, 0, -9), (-34, 90, -8.3), (-20, 58, -8.3), (-19, 58.7, -8.3), (-8.2, 100, 159.8), (0, 97, 159.8)])
        XCTAssertEqual(found.map(\.ending), [.cut, .reset, .running])
        XCTAssertEqual(found.map(\.start), [at(-177), at(-34), at(-8.2)])
        XCTAssertEqual(found.map(\.end), [at(-34), at(-8.3), at(159.8)])
        XCTAssertEqual(found.map(\.beginsFull), [true, false, true])
        XCTAssertEqual(found.map(\.began), [at(-177), at(-176.3), at(-8.2)], "the second account's own turn had begun long before")
        XCTAssertEqual(found[1].points.first?.remaining, 90)
    }
    func testAGapInTheReadingsHidesNoEarlyReset() {
        XCTAssertEqual(turns([(-100, 50, -20), (-10, 90, 100)]).map(\.ending), [.early, .running])
        XCTAssertEqual(turns([(-100, 50, -20), (-10, 90, 100)])[0].end, at(-68), "the new window began before the old one was over")
        XCTAssertEqual(turns([(-100, 50, -20), (-10, 95, 150)]).map(\.ending), [.reset, .running])
        XCTAssertEqual(turns([(-100, 50, -20)]).map(\.ending), [.reset], "nothing was read since")
    }
    func testOnlyWhatWasReadIsKnown() {
        let turn = turns([(-60, 80, 50), (-40, 60, 50), (0, 20, 50)])[0]
        XCTAssertEqual(turn.start, at(-118))
        XCTAssertNil(turn.remaining(at: at(-70)), "before the first reading")
        XCTAssertEqual(turn.remaining(at: at(-50)) ?? 0, 70, accuracy: 0.001)
        XCTAssertEqual(turn.remaining(at: at(10)), 20)
        XCTAssertNil(turn.remaining(at: at(51)))
        // Read within the first hour, the beginning is as good as known.
        XCTAssertEqual(turns([(-9.5, 90, 158), (0, 80, 158)])[0].remaining(at: at(-9.75)) ?? 0, 95, accuracy: 0.001)
    }
    func testUsedSinceMidnightAddsUpEveryTurn() {
        let found = turns([(-60, 70, 100), (-14, 50, 100), (-10, 46, 100), (-6, 30, 100), (-5, 100, 163), (-4, 100, 164), (-3, 95, 165), (0, 90, 165)])
        XCTAssertEqual(QuotaCycle.used(found, since: at(-12)), 48 - 30 + 10, accuracy: 0.001)
        XCTAssertEqual(QuotaCycle.used(found, since: at(1)), 0)
        XCTAssertEqual(QuotaCycle.used([], since: at(-12)), 0)
        // Joined under way: what was gone before is not of today.
        let joined = turns([(-30, 10, 20), (-5, 60, 21), (0, 55, 21)])
        XCTAssertEqual(QuotaCycle.used(joined, since: at(-12)), 5, accuracy: 0.001)
    }

    // MARK: The course of one turn

    func testThePastTurnIsDrawnOverItsWholeLength() {
        let found = turns([(-160, 90, 0.5), (-159, 88, 0.5), (-100, 60, 0.5), (-60, 40, 0.5), (-59.5, 38, 0.5), (-50, 100, 118), (-49, 97, 118), (0, 80, 118)])
        XCTAssertEqual(found.map(\.ending), [.early, .running])
        let window = QuotaWindowPresentation(LimitWindow(id: "w", displayName: "Weekly", remainingPercentage: 80, resetAt: at(118), windowDuration: week), stale: false, now: now)
        let past = QuotaChart(found[0], of: window, now: now)
        XCTAssertEqual(past.domain, found[0].began...found[0].resetAt, "a turn that ended early leaves the rest of its time empty")
        XCTAssertNil(past.projection, "what is over is not foretold")
        XCTAssertEqual(past.points.first?.value, 90); XCTAssertEqual(past.points.last?.value, 38)
        XCTAssertEqual(past.bridges.map(\.to.value), found[0].beginsFull ? [90, 60, 40] : [60, 40], "long pauses are bridged, not drawn as if they had been watched")
        let running = QuotaChart(found[1], of: window, now: now)
        XCTAssertNotNil(running.projection)
        XCTAssertEqual(running.domain.upperBound, at(118))
    }
    func testShortWindowsHaveTurnsOnlyWhereAsked() {
        let shown = source([("5h", "5-hour", 60, 2, 18_000), ("w", "Weekly", 40, 100, week)])
        XCTAssertEqual(Set(QuotaCycle.turns(of: shown, history: QuotaHistory(), now: now).keys), ["w"])
        let all = QuotaCycle.turns(of: shown, history: QuotaHistory(), now: now, withShort: true)
        XCTAssertEqual(Set(all.keys), ["5h", "w"]); XCTAssertEqual(all["5h"]?.map(\.ending), [.running])
    }

    // MARK: Lanes

    private func source(_ limits: [(String, String, Double, Double, TimeInterval)]) -> SourcePresentation {
        SourcePresentation(ProviderQuota(id: "x", displayName: "X", planName: nil, limits: limits.map {
            LimitWindow(id: $0.0, displayName: $0.1, remainingPercentage: $0.2, resetAt: at($0.3), windowDuration: $0.4)
        }, lastUpdated: now), now: now)
    }
    func testEveryQuotaInUseHasItsOwnLane() {
        func lanes(_ source: SourcePresentation) -> [CycleLane] { CycleLane.lanes(of: source, turns: QuotaCycle.turns(of: source, history: QuotaHistory(), now: now)) }
        let plain = lanes(source([("5h", "5-hour", 60, 2, 18_000), ("w", "Weekly", 40, 100, week), ("f", "Fable Weekly", 70, 90, week), ("o", "Opus Weekly", 100, 90, week)]))
        XCTAssertEqual(plain.map(\.window?.id), ["w", "f"], "an unused extra quota takes no room")
        XCTAssertEqual(plain.map(\.name), [nil, "Fable Weekly"]); XCTAssertEqual(plain.map(\.leads), [true, false])
        XCTAssertEqual(plain.map(\.fiveHour?.id), ["5h", nil])
        XCTAssertEqual(plain[0].turns.map(\.ending), [.running], "the figures on show are enough for a first turn")
        XCTAssertEqual(Set(plain.map(\.id)).count, 2)
        let families = lanes(source([("a5", "Gemini 5h", 100, 5, 18_000), ("aw", "Gemini Weekly", 90, 90, week), ("b5", "Claude/GPT 5h", 100, 5, 18_000), ("bw", "Claude/GPT Weekly", 50, 80, week)]))
        XCTAssertEqual(families.map(\.window?.id), ["aw", "bw"]); XCTAssertEqual(families.map(\.fiveHour?.id), ["a5", "b5"])
        let monthly = lanes(source([("m", "Monthly", 30, 400, 30 * 86_400)]))
        XCTAssertEqual(monthly.map(\.name), ["Monthly"], "another period must not pass for a week"); XCTAssertEqual(monthly[0].turns.count, 1)
        let balance = lanes(source([]))
        XCTAssertEqual(balance.count, 1); XCTAssertNil(balance[0].window); XCTAssertEqual(balance[0].turns, [])
    }
    func testMarksThatWouldTouchShareOne() {
        func card(_ hours: Double?) -> ResetCard { ResetCard(expiresAt: hours.map(at)) }
        let marks = UnusedResets(count: 5, cards: [card(50), card(50), card(52), card(90), card(nil)], now: now)?.marks(within: 3 * 3_600) ?? []
        XCTAssertEqual(marks.map(\.at), [at(50), at(90)]); XCTAssertEqual(marks.map(\.count), [3, 1])
    }

    // MARK: What a turn took

    private func account(_ name: String, plan: String) -> SourcePresentation {
        let account = AccountPresentation(id: UUID(), signature: name)
        var quota = ProviderQuota(id: DisplaySourceID.make(provider: "codex", account: account.id), displayName: "Codex", planName: plan, limits: [], lastUpdated: now)
        quota.account = account
        return SourcePresentation(quota, now: now)
    }
    private func reset(_ hours: Double) -> Int64 { Int64(at(hours).timeIntervalSince1970) }
    private func day(_ offset: Int, _ tokens: Int64) -> UsageDay { UsageDay(date: at(-12 + Double(offset) * 24), tokens: tokens) }

    func testEveryTurnOfAnAccountFindsItsOwnLogs() {
        let a = account("a", plan: "Team"), b = account("b", plan: "Team"), c = account("c", plan: "Plus")
        let past = turns([(-100, 90, 68), (-60, 40, 68), (-50, 100, 118), (-40, 99, 128), (0, 84, 128.1)])
        var activity = TokenActivity()
        activity.recordLogScan("codex", TokenLogScan(codexWindows: [
            CodexWindowUsage(planType: "team", secondaryResetAt: reset(68), tokens: 40, costUSD: 4),
            CodexWindowUsage(planType: "team", secondaryResetAt: reset(128), tokens: 5, costUSD: 1),
            CodexWindowUsage(planType: "team", secondaryResetAt: reset(128.1), tokens: 6, costUSD: 2),
            CodexWindowUsage(planType: "plus", secondaryResetAt: reset(68), tokens: 900, costUSD: 90)]))
        func usage(_ turn: QuotaCycle, _ others: [(source: SourcePresentation, cycles: [QuotaCycle])]) -> CycleUsage? {
            activity.usage(of: turn, source: a, cycles: past, others: [(a, past)] + others, now: now)
        }
        XCTAssertEqual(usage(past[0], [(b, []), (c, past)])?.local?.tokens, 40, "another plan is no match, whenever it resets")
        XCTAssertEqual(usage(past[1], [(b, [])])?.local?.tokens, 11, "both reset times that the turn reported")
        XCTAssertEqual(usage(past[1], [(b, [])])?.local?.cost.usd ?? 0, 3, accuracy: 0.001)
        XCTAssertEqual(usage(past[0], [(b, past)])?.local?.isAmbiguous, true, "two teams with the same reset cannot be told apart")
        XCTAssertNil(activity.usage(of: past[0], source: b, cycles: past, others: [(c, [])], now: now.addingTimeInterval(1))?.other)
    }
    func testOtherDevicesAreWhatTheAccountReportedBeyondThisMac() {
        let a = account("a", plan: "Team"), b = account("b", plan: "Plus")
        // The first turn ended on 12-18 at 06:00 UTC, the next began at noon, with nothing in between.
        let found = turns([(-120, 90, 60), (-60, 40, 60), (-54, 100, 114), (-48, 99, 120), (0, 84, 120)])
        XCTAssertEqual(found.map(\.end), [at(-54), at(120)])
        var activity = TokenActivity()
        activity.recordLogScan("codex", TokenLogScan(codexWindows: [CodexWindowUsage(planType: "team", secondaryResetAt: reset(120), tokens: 100, costUSD: 1)]))
        activity.recordReport("codex", source: a.id, [day(-3, 500), day(-2, 900), day(-1, 300), day(0, 200)])
        func usage(_ turn: Int) -> CycleUsage? { activity.usage(of: found[turn], source: a, cycles: found, others: [(b, [])], now: now) }
        XCTAssertEqual(usage(0)?.other, 500 + 300, "six of the eighteen hours that were in use"); XCTAssertEqual(usage(0)?.otherIsEstimated, true)
        XCTAssertNil(usage(0)?.local, "this Mac has no logs of it")
        XCTAssertEqual(usage(1)?.other, 600 + 300 + 200 - 100); XCTAssertEqual(usage(1)?.local?.tokens, 100)
        activity.recordReport("codex", source: a.id, [day(-2, 0), day(-1, 0), day(0, 101)])
        let alone = turns([(-11, 99, 157), (0, 84, 157)])
        XCTAssertNil(activity.usage(of: alone[0], source: a, cycles: alone, others: [], now: now)?.local?.isAmbiguous == true ? 1 : nil)
        XCTAssertNil(activity.usage(of: alone[0], source: b, cycles: alone, others: [(a, [])], now: now), "nothing is known of an account without reports and logs")
    }
    func testOldTurnsFallBackOnDays() {
        let claude = SourcePresentation(ProviderQuota(id: "claude-code", displayName: "Claude", planName: "Pro", limits: [], lastUpdated: now), now: now)
        let found = turns([(-480, 90, -332), (-340, 20, -332), (-100, 90, 60), (0, 50, 60)])
        var activity = TokenActivity()
        activity.recordLogScan("claude-code", TokenLogScan(
            days: ["2026-11-29": ["opus": 240], "2026-11-30": ["opus": 100], "2026-12-06": ["opus": 48], "2026-12-18": ["opus": 7]],
            costs: ["2026-11-29": ["opus": CostEstimate(usd: 24)], "2026-11-30": ["opus": CostEstimate(usd: 10)], "2026-12-06": ["opus": CostEstimate(usd: 4.8)]],
            hourly: [HourlyUsage(hour: at(-50), tokens: 7, costUSD: 0.7), HourlyUsage(hour: at(-480), tokens: 999, costUSD: 99)]))
        func local(_ turn: Int) -> QuotaWindowCost? { activity.usage(of: found[turn], source: claude, cycles: found, others: [], now: now, calendar: TokenActivity.utc)?.local }
        // From 11-29 16:00 to 12-06 16:00: a third of the first day, all of the next, two thirds of the last.
        XCTAssertEqual(local(0)?.tokens, 80 + 100 + 32); XCTAssertEqual(local(0)?.isEstimated, true)
        XCTAssertEqual(local(0)?.cost.usd ?? 0, 8 + 10 + 3.2, accuracy: 0.001)
        XCTAssertEqual(local(1)?.tokens, 7); XCTAssertEqual(local(1)?.isEstimated, false)
    }
    func testAccountWindowsOutliveTheHoursAndCacheReadsFollowTheirDay() throws {
        var activity = TokenActivity()
        let scan = try TokenLogs.parseScan(Data(#"[{"provider":"codex","daily":[{"date":"2026-12-19","totalTokens":80,"cacheReadTokens":60},{"date":"2026-12-20","totalTokens":10,"cacheReadTokens":99},{"date":"2026-04-11","totalTokens":4}]}]"#.utf8), engineID: "codex")
        XCTAssertEqual(scan.cacheReads, ["2026-12-19": 60, "2026-12-20": 10], "never more than all tokens")
        activity.recordLogScan("codex", scan)
        activity.recordLogScan("claude-code", TokenLogScan(days: ["2026-12-19": ["opus": 20]]))
        activity.recordLogScan("codex", TokenLogScan(codexWindows: [CodexWindowUsage(planType: "plus", secondaryResetAt: reset(-24 * 90), tokens: 1, costUSD: 1),
                                                                    CodexWindowUsage(planType: "plus", secondaryResetAt: reset(-24 * 110), tokens: 1, costUSD: 1)]))
        activity.trim(now: now, calendar: TokenActivity.utc)
        XCTAssertEqual(activity.codexWindows?.map(\.secondaryResetAt), [reset(-24 * 90)])
        let services = ["codex", "claude-code"]
        XCTAssertEqual(activity.cacheShare(of: services, now: at(-24), calendar: TokenActivity.utc) ?? 0, 75, accuracy: 0.001, "a service that does not tell is left out")
        XCTAssertNil(activity.cacheShare(of: services, now: at(-72), calendar: TokenActivity.utc))
        XCTAssertEqual(activity.firstDay(of: services, calendar: TokenActivity.utc), ISO8601DateFormatter().date(from: "2026-04-11T00:00:00Z"))
        activity.recordReport("codex", source: "a", [UsageDay(date: ISO8601DateFormatter().date(from: "2026-03-02T00:00:00Z")!, tokens: 1)])
        XCTAssertEqual(activity.firstDay(of: services, calendar: TokenActivity.utc), ISO8601DateFormatter().date(from: "2026-03-02T00:00:00Z"))
        XCTAssertNil(activity.firstDay(of: ["kimi"]))
        activity.remove(source: "a", service: "codex", isLast: true)
        XCTAssertNil(activity.cacheShare(of: services, now: at(-24), calendar: TokenActivity.utc))
    }
}
