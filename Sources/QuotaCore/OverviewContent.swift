import Foundation

/// Tokens and optional estimated API cost of one service over the last days, all its accounts added up.
public struct ServiceTokens: Identifiable, Equatable, Sendable {
    public struct Day: Equatable, Sendable {
        public let date: Date, tokens: Int64, cost: CostEstimate?
        /// The part of the tokens that logs on this Mac account for. The cost covers no more than these.
        public let localTokens: Int64
        public init(date: Date, tokens: Int64, cost: CostEstimate? = nil, localTokens: Int64? = nil) {
            self.date = date; self.tokens = tokens; self.cost = cost; self.localTokens = min(tokens, localTokens ?? tokens)
        }
    }
    public let id: String
    public let title: String
    public let days: [Day]
    public var total: Int64 { days.reduce(0) { $0 + $1.tokens } }
    public var cost: CostEstimate? { CostEstimate.sum(days.compactMap(\.cost)) }

    /// How much of the tokens a cost covers, in percent, or nil when it is practically all of them.
    /// Accounts report the use of every device, while prices come from the logs on this Mac.
    public static func costCoverage<S: Sequence>(_ days: S) -> Int? where S.Element == Day {
        var tokens = 0.0, local = 0.0
        for day in days { tokens += Double(day.tokens); local += Double(day.localTokens) }
        guard tokens > 0, local / tokens < 0.95 else { return nil }
        return Int((local / tokens * 100).rounded())
    }

    /// Keeps the largest services and adds up the rest, so a chart never needs more shades than it can tell apart.
    public static func folded(_ services: [ServiceTokens], limit: Int, title: String) -> [ServiceTokens] {
        guard services.count > limit, limit > 1 else { return services }
        let rest = services.dropFirst(limit - 1)
        let days = services[0].days.indices.map { index in
            Day(date: services[0].days[index].date,
                tokens: rest.reduce(0) { $0 + $1.days[index].tokens },
                cost: CostEstimate.sum(rest.compactMap { $0.days[index].cost }),
                localTokens: rest.reduce(0) { $0 + $1.days[index].localTokens })
        }
        return services.prefix(limit - 1) + [ServiceTokens(id: "other", title: title, days: days)]
    }
}

/// What the charts of the overview count and sort by.
public enum UsageUnit: String, CaseIterable, Sendable {
    case tokens, cost
    public func value(_ tokens: Int64, _ cost: CostEstimate?) -> Double { self == .tokens ? Double(tokens) : cost?.usd ?? 0 }
}
public extension ServiceTokens.Day { func value(_ unit: UsageUnit) -> Double { unit.value(tokens, cost) } }
public extension ModelTokens { func value(_ unit: UsageUnit) -> Double { unit.value(tokens, cost) } }
public extension ServiceTokens {
    func value(_ unit: UsageUnit) -> Double { unit.value(total, cost) }
    /// Several days as one.
    static func sum(_ days: [Day]) -> Day? {
        days.last.map { Day(date: $0.date, tokens: TokenActivity.sum(days.map(\.tokens)), cost: CostEstimate.sum(days.compactMap(\.cost)), localTokens: TokenActivity.sum(days.map(\.localTokens))) }
    }
}
public extension Sequence {
    /// Largest first in the chosen unit. Equal ones keep their order.
    func ranked(by unit: UsageUnit, _ value: (Element, UsageUnit) -> Double) -> [Element] {
        enumerated().sorted { a, b in
            let (x, y) = (value(a.element, unit), value(b.element, unit))
            return x == y ? a.offset < b.offset : x > y
        }.map(\.element)
    }
}

/// How far back the first card of the overview goes.
public enum UsageRange: Int, CaseIterable, Sendable {
    case today = 1, week = 7, month = 30
    /// The days to read: the range itself and what it is compared with. Today stands at the end of two weeks.
    public var reach: Int { self == .today ? 14 : 2 * rawValue }

    /// `days` end with today. Today against the mean of the seven days before it, a longer range against as many days before it.
    /// Nil when the records do not go back that far.
    public func share(_ days: [ServiceTokens.Day], _ unit: UsageUnit, since first: Date?) -> Double? {
        let before = days.dropLast(rawValue).suffix(self == .today ? 7 : rawValue)
        guard let start = before.first?.date, before.count == (self == .today ? 7 : rawValue), self == .today || first.map({ $0 <= start }) ?? false else { return nil }
        let base = before.reduce(0) { $0 + $1.value(unit) } / (self == .today ? 7 : 1)
        return base > 0 ? days.suffix(rawValue).reduce(0) { $0 + $1.value(unit) } / base : nil
    }
    /// What an average day came to, from the first record on.
    public static func mean(_ days: [ServiceTokens.Day], since first: Date?) -> ServiceTokens.Day? {
        let known = days.filter { day in first.map { day.date >= $0 } ?? true }
        guard let sum = ServiceTokens.sum(known) else { return nil }
        let count = Double(known.count)
        return .init(date: sum.date, tokens: Int64((Double(sum.tokens) / count).rounded()),
                     cost: sum.cost.map { CostEstimate(usd: $0.usd / count, unpricedTokens: Int64((Double($0.unpricedTokens) / count).rounded())) })
    }
}

/// One line of the overview's chart: a quota of a source with the turns it took.
public struct CycleLane: Identifiable, Equatable, Sendable {
    public let source: SourcePresentation
    /// Tells the quotas of one source apart, a localization key. Nil where the headings already say it.
    public let name: String?
    public let fiveHour: QuotaWindowPresentation?
    /// The window whose turns are drawn: the weekly one, or whatever else lasts longer than five hours.
    public let window: QuotaWindowPresentation?
    public let turns: [QuotaCycle]
    /// Stands for the source as a whole. Logs do not tell the quotas of one source apart, so only here turns have a cost.
    public let leads: Bool
    public var id: String { source.id + "|" + (leads ? "" : window?.id ?? name ?? "-") }

    /// A source that is not read for now: its name stays, its figures do not.
    public static func paused(_ source: SourcePresentation) -> CycleLane { CycleLane(source: source, name: nil, fiveHour: nil, window: nil, turns: [], leads: true) }
    /// `turns` by window, as `QuotaCycle.turns` finds them.
    public static func lanes(of source: SourcePresentation, turns: [String: [QuotaCycle]]) -> [CycleLane] {
        var lanes: [CycleLane] = []
        for pool in source.pools {
            let main = pool.weekly ?? pool.others.first
            func lane(_ window: QuotaWindowPresentation?, fiveHour: QuotaWindowPresentation?, name: String?) -> CycleLane {
                CycleLane(source: source, name: name, fiveHour: fiveHour, window: window, turns: window.flatMap { turns[$0.id] } ?? [], leads: lanes.isEmpty)
            }
            lanes.append(lane(main, fiveHour: pool.fiveHour, name: main.map { $0.span == .weekly } ?? true ? (lanes.isEmpty ? nil : pool.name) : main?.name))
            for other in pool.others where other.id != main?.id { lanes.append(lane(other, fiveHour: nil, name: other.name)) }
        }
        return lanes.isEmpty ? [CycleLane(source: source, name: nil, fiveHour: nil, window: nil, turns: [], leads: true)] : lanes
    }
}
public extension QuotaCycle {
    /// The turns of every window of a source that lasts longer than five hours, or of all of them. The figures on show are the latest reading.
    static func turns(of source: SourcePresentation, history: QuotaHistory, now: Date, withShort: Bool = false) -> [String: [QuotaCycle]] {
        var found: [String: [QuotaCycle]] = [:]
        for window in source.windows where withShort || window.span != .fiveHour {
            guard let duration = window.duration, duration > (withShort ? 0 : 18_000) else { continue }
            var readings = history.points(window.id)
            if let at = source.updatedAt, at > readings.last?.at ?? .distantPast { readings.append(QuotaHistoryPoint(at: at, value: window.remaining, resetAt: window.resetAt)) }
            var turns = all(readings, duration: duration, now: now)
            for index in turns.indices where turns[index].ending == .early {
                turns[index].usedReset = history.resetsGone.contains { abs($0.timeIntervalSince(turns[index].end)) <= sameMoment }
            }
            if !turns.isEmpty { found[window.id] = turns }
        }
        return found
    }
}
public extension UnusedResets {
    /// For a time axis. Resets that end so close together that their marks would touch share one.
    func marks(within distance: TimeInterval) -> [(at: Date, count: Int)] {
        cards.compactMap(\.expiresAt).reduce(into: []) { marks, date in
            if let last = marks.last, date.timeIntervalSince(last.at) <= distance { marks[marks.count - 1].count += 1 } else { marks.append((date, 1)) }
        }
    }
}

/// Sidebar rows from top to bottom: room above every service but the first, a heading for services with several accounts, then each source.
public enum SourceRow: Hashable, Sendable {
    case gap(String), heading(String), source(String)

    public static func rows(_ groups: [SourceGroup]) -> [SourceRow] {
        groups.enumerated().flatMap { index, group in
            (index > 0 ? [.gap(group.id)] : []) + (group.sources.count > 1 ? [.heading(group.id)] : []) + group.sources.map { .source($0.id) }
        }
    }
    /// The new source order after rows were dragged. A service moves as one block and its accounts stay
    /// together: an account dropped elsewhere only changes its place among its own service's accounts.
    public static func order(_ groups: [SourceGroup], moving offsets: IndexSet, to destination: Int) -> [String] {
        let rows = rows(groups)
        let moved = offsets.filter(rows.indices.contains).map { rows[$0] }
        var next = rows.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
        let target = destination - offsets.filter { $0 < destination }.count
        next.insert(contentsOf: moved, at: min(max(0, target), next.count))
        func position(_ row: SourceRow) -> Int { next.firstIndex(of: row) ?? .max }
        func anchor(_ group: SourceGroup) -> Int { position(group.sources.count > 1 ? .heading(group.id) : .source(group.sources[0].id)) }
        return groups.filter { !$0.sources.isEmpty }.sorted { anchor($0) < anchor($1) }
            .flatMap { group in group.sources.map(\.id).sorted { position(.source($0)) < position(.source($1)) } }
    }
}
