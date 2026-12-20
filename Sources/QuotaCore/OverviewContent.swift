import Foundation

/// A quota that fills up again, or a reset credit that ends.
public struct UpcomingReset: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable { case fiveHour, longer, credit }
    public let id: String
    public let source: SourcePresentation
    public let kind: Kind
    /// The window's own name, a localization key. Nil for credits.
    public let windowName: String?
    public let date: Date
    public var creditCount: Int?

    /// Everything within the next seven days, soonest first.
    public static func all(_ sources: [SourcePresentation], quotas: [String: ProviderQuota], now: Date) -> [UpcomingReset] {
        let end = now.addingTimeInterval(7 * 86_400)
        var resets: [UpcomingReset] = []
        for source in sources {
            var dates: [Date] = []
            for window in source.windows.sorted(by: { ($0.duration ?? .infinity) > ($1.duration ?? .infinity) }) {
                // Windows that reset together share one line, named after the longer one.
                guard let reset = window.resetAt, !window.notStarted, reset > now, reset <= end, !dates.contains(where: { abs($0.timeIntervalSince(reset)) < 3_600 }) else { continue }
                dates.append(reset)
                resets.append(UpcomingReset(id: "\(source.id)|\(window.id)", source: source, kind: window.span == .fiveHour ? .fiveHour : .longer, windowName: window.name, date: reset))
            }
            if let provider = quotas[source.id], let count = provider.bankResetCount, count > 0, let expires = provider.bankResetExpiresAt, expires > now, expires <= end {
                resets.append(UpcomingReset(id: "\(source.id)|credit", source: source, kind: .credit, windowName: nil, date: expires, creditCount: count))
            }
        }
        return resets.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
    }
    /// The soonest ones in order of time. Many 5-hour resets must not push the weekly ones and the credits out.
    public static func listed(_ resets: [UpcomingReset], limit: Int) -> [UpcomingReset] {
        let short = resets.filter { $0.kind == .fiveHour }, long = resets.filter { $0.kind != .fiveHour }
        let kept = long.prefix(max(limit / 2, limit - short.count))
        let ids = Set((kept + short.prefix(limit - kept.count)).map(\.id))
        return resets.filter { ids.contains($0.id) }
    }
}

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

/// Sidebar rows from top to bottom: a heading for services with several accounts, then each source.
public enum SourceRow: Hashable, Sendable {
    case heading(String), source(String)

    public static func rows(_ groups: [SourceGroup]) -> [SourceRow] {
        groups.flatMap { group in (group.sources.count > 1 ? [.heading(group.id)] : []) + group.sources.map { .source($0.id) } }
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
