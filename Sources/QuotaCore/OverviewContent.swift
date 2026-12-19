import Foundation

/// One line of the overview's "needs attention" list.
public struct SourceNotice: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case signIn
        /// Every low window of the source, lowest first.
        case low([QuotaWindowPresentation])
        /// The window runs dry well before it resets.
        case runsOutEarly(QuotaWindowPresentation, at: Date)
    }
    public let source: SourcePresentation
    public let kind: Kind
    public var id: String { source.id }
    /// Highest-urgency notices (sign-in broken or at least one window completely exhausted).
    public var isUrgent: Bool {
        switch kind {
        case .signIn: true
        case .low(let windows): windows.contains { $0.remaining < 0.5 }
        case .runsOutEarly: false
        }
    }

    /// Share of a window that must remain after the projected end before it is worth a line.
    public static let earlyShare = 0.1

    /// At most one line per source: a missing sign-in first, then low quotas from the lowest up, then early run-outs.
    public static func all(_ sources: [SourcePresentation]) -> [SourceNotice] {
        let found = sources.enumerated().compactMap { index, source -> (rank: Double, index: Int, notice: SourceNotice)? in
            if case .signInRequired = source.status { return (-1, index, .init(source: source, kind: .signIn)) }
            let low = source.windows.filter { $0.tone >= .caution }.sorted { $0.remaining < $1.remaining }
            if let first = low.first { return (first.remaining, index, .init(source: source, kind: .low(low))) }
            let early = source.windows.compactMap { window -> (QuotaWindowPresentation, Date)? in
                guard case .runsOut(let date) = window.pace, let reset = window.resetAt, let length = window.duration,
                      reset.timeIntervalSince(date) > length * earlyShare else { return nil }
                return (window, date)
            }.min { $0.1 < $1.1 }
            return early.map { (100 + $0.0.remaining, index, .init(source: source, kind: .runsOutEarly($0.0, at: $0.1))) }
        }
        return found.sorted { $0.rank == $1.rank ? $0.index < $1.index : $0.rank < $1.rank }.map(\.notice)
    }
}

/// A moment on the shared reset axis.
public struct ResetMarker: Equatable, Sendable {
    public enum Kind: CaseIterable, Sendable { case long, short, credit }
    public let kind: Kind
    public let date: Date
    /// Windows that reset together share one mark; the longer one gives it its shape.
    public static func all(_ provider: ProviderQuota, source: SourcePresentation, from start: Date, to end: Date) -> [ResetMarker] {
        var result: [ResetMarker] = []
        for window in source.windows.sorted(by: { ($0.duration ?? .infinity) > ($1.duration ?? .infinity) }) {
            guard let reset = window.resetAt, !result.contains(where: { abs($0.date.timeIntervalSince(reset)) < 3_600 }) else { continue }
            result.append(.init(kind: window.span == .fiveHour ? .short : .long, date: reset))
        }
        if (provider.bankResetCount ?? 0) > 0, let date = provider.bankResetExpiresAt { result.append(.init(kind: .credit, date: date)) }
        return result.filter { $0.date > start && $0.date < end }
    }
}

/// Tokens of one service over the last completed days, all its accounts added up.
public struct ServiceTokens: Identifiable, Equatable, Sendable {
    public struct Day: Equatable, Sendable { public let date: Date, tokens: Int64 }
    public let id: String
    public let title: String
    public let days: [Day]
    public var total: Int64 { days.reduce(0) { $0 + $1.tokens } }

    /// Services by total, largest first. Every service covers the same days, so stacks line up.
    public static func lastDays(_ count: Int = 7, _ providers: [ProviderQuota], now: Date, calendar: Calendar = .current) -> [ServiceTokens] {
        // Sources report calendar days as midnight UTC, whatever the time zone here.
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.startOfDay(for: now)
        let dates = (1...count).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        var order: [String] = [], titles: [String: String] = [:], tokens: [String: [Date: Int64]] = [:]
        for provider in providers {
            let family = provider.baseProviderID
            for day in provider.usage?.dailyHistory ?? [] {
                guard let local = calendar.date(from: utc.dateComponents([.year, .month, .day], from: day.date)), dates.contains(local) else { continue }
                if titles[family] == nil { titles[family] = SourcePresentation.title(provider); order.append(family) }
                tokens[family, default: [:]][local, default: 0] += day.tokens
            }
        }
        return order.map { family in
            ServiceTokens(id: family, title: titles[family]!, days: dates.map { Day(date: $0, tokens: tokens[family]?[$0] ?? 0) })
        }.filter { $0.total > 0 }.sorted { $0.total > $1.total }
    }
    /// Keeps the largest services and adds up the rest, so a chart never needs more shades than it can tell apart.
    public static func folded(_ services: [ServiceTokens], limit: Int, title: String) -> [ServiceTokens] {
        guard services.count > limit, limit > 1 else { return services }
        let rest = services.dropFirst(limit - 1)
        let days = services[0].days.indices.map { index in Day(date: services[0].days[index].date, tokens: rest.reduce(0) { $0 + $1.days[index].tokens }) }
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

/// Pure view-model projection for the redesigned Overview dashboard.
/// Aggregates KPIs, separates heterogeneous source types, recommends the healthiest spare Codex account,
/// and builds a chronological 7-day upcoming reset schedule.
public struct OverviewDashboard: Equatable, Sendable {
    public enum Filter: String, CaseIterable, Equatable, Sendable {
        case all, attention, codex
    }
    public struct UpcomingReset: Identifiable, Equatable, Sendable {
        public let id: String
        public let source: SourcePresentation
        public let windowName: String?
        public let kind: ResetMarker.Kind
        public let date: Date
        public let creditCount: Int?
    }
    public struct BalanceEntry: Identifiable, Equatable, Sendable {
        public let id: String
        public let title: String
        public let headline: String
    }
    public struct Summary: Equatable, Sendable {
        public let totalActive: Int
        public let healthyCount: Int
        public let attentionCount: Int
        public let criticalCount: Int
        public let cautionCount: Int
        /// Not low yet, but gone well before the reset at the current pace.
        public let earlyCount: Int
        public let nextReset: UpcomingReset?
        public let activeCodex: SourcePresentation?
        public let recommendedCodex: SourcePresentation?
        public let totalTokens7d: Int64
        public let balances: [BalanceEntry]
        public let lastUpdated: Date?
    }
    public struct SectionedSources: Equatable, Sendable {
        public let subscriptionSources: [SourcePresentation]
        public let codexPool: [SourcePresentation]
        public let balanceSources: [SourcePresentation]
        public var isEmpty: Bool { subscriptionSources.isEmpty && codexPool.isEmpty && balanceSources.isEmpty }
    }

    public let notices: [SourceNotice]
    public let urgentNotices: [SourceNotice]
    public let secondaryNotices: [SourceNotice]
    public let summary: Summary
    public let upcomingResets: [UpcomingReset]
    public let tokens: [ServiceTokens]
    public let allSources: [SourcePresentation]
    public let hasCodexPool: Bool

    private let noticeIDs: Set<String>

    public init(sources: [SourcePresentation], quotas: [String: ProviderQuota], enabled: Set<String>,
                switchableCodexIDs: Set<String> = [], now: Date, calendar: Calendar = .current) {
        self.allSources = sources
        let active = sources.filter { enabled.contains($0.id) }
        let notices = SourceNotice.all(active)
        self.notices = notices
        self.urgentNotices = notices.filter(\.isUrgent)
        self.secondaryNotices = notices.filter { !$0.isUrgent }
        self.noticeIDs = Set(notices.map(\.id))

        let activeProviders = active.compactMap { quotas[$0.id] }
        let tokens = ServiceTokens.lastDays(7, activeProviders, now: now, calendar: calendar)
        self.tokens = tokens

        let codexSources = sources.filter { $0.familyID == "codex" }
        self.hasCodexPool = codexSources.count >= 2

        let activeCodex = codexSources.first { $0.isCurrentLogin == true } ?? codexSources.first
        let recommendedCodex = Self.pickRecommendedCodex(in: codexSources, enabled: enabled, switchable: switchableCodexIDs)

        let weekEnd = now.addingTimeInterval(7 * 86_400)
        var resets: [UpcomingReset] = []
        for source in active {
            let provider = quotas[source.id]
            let sortedWindows = source.windows.sorted { ($0.duration ?? .infinity) > ($1.duration ?? .infinity) }
            var addedDates: [Date] = []
            for window in sortedWindows {
                guard let reset = window.resetAt, !window.notStarted, reset > now, reset <= weekEnd else { continue }
                if addedDates.contains(where: { abs($0.timeIntervalSince(reset)) < 3_600 }) { continue }
                addedDates.append(reset)
                let kind: ResetMarker.Kind = window.span == .fiveHour ? .short : .long
                resets.append(UpcomingReset(
                    id: "\(source.id)|\(window.id)",
                    source: source,
                    windowName: window.name,
                    kind: kind,
                    date: reset,
                    creditCount: nil
                ))
            }
            if let provider, let count = provider.bankResetCount, count > 0,
               let expires = provider.bankResetExpiresAt, expires > now, expires <= weekEnd {
                resets.append(UpcomingReset(
                    id: "\(source.id)|credit",
                    source: source,
                    windowName: nil,
                    kind: .credit,
                    date: expires,
                    creditCount: count
                ))
            }
        }
        resets.sort { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
        self.upcomingResets = resets

        var criticalCount = 0
        var cautionCount = 0
        var earlyCount = 0
        var healthyCount = 0
        for source in active {
            if case .signInRequired = source.status {
                criticalCount += 1
            } else if source.tone == .critical {
                criticalCount += 1
            } else if source.tone == .caution {
                cautionCount += 1
            } else if noticeIDs.contains(source.id) {
                earlyCount += 1
            } else {
                healthyCount += 1
            }
        }
        let balances: [BalanceEntry] = active.compactMap { source in
            guard source.windows.isEmpty, let headline = source.headline else { return nil }
            let name = [source.title, source.nickname].compactMap { $0 }.joined(separator: " ")
            return BalanceEntry(id: source.id, title: name, headline: headline)
        }
        let lastUpdated = active.compactMap(\.updatedAt).max()
        self.summary = Summary(
            totalActive: active.count,
            healthyCount: healthyCount,
            attentionCount: notices.count,
            criticalCount: criticalCount,
            cautionCount: cautionCount,
            earlyCount: earlyCount,
            nextReset: resets.first { $0.kind != .credit } ?? resets.first,
            activeCodex: activeCodex,
            recommendedCodex: recommendedCodex,
            totalTokens7d: tokens.reduce(0) { $0 + $1.total },
            balances: balances,
            lastUpdated: lastUpdated
        )
    }

    /// The soonest resets in order of time. Many 5-hour resets must not push the weekly ones and the credits out.
    public static func listed(_ resets: [UpcomingReset], limit: Int) -> [UpcomingReset] {
        let short = resets.filter { $0.kind == .short }, long = resets.filter { $0.kind != .short }
        let kept = long.prefix(max(limit / 2, limit - short.count))
        let ids = Set((kept + short.prefix(limit - kept.count)).map(\.id))
        return resets.filter { ids.contains($0.id) }
    }

    public func sections(for filter: Filter) -> SectionedSources {
        let scoped: [SourcePresentation]
        switch filter {
        case .all:
            scoped = allSources
        case .attention:
            scoped = allSources.filter { noticeIDs.contains($0.id) }
        case .codex:
            scoped = allSources.filter { $0.familyID == "codex" }
        }
        let codexInScope = scoped.filter { $0.familyID == "codex" }
        let usePool = hasCodexPool && !codexInScope.isEmpty
        var subscriptions: [SourcePresentation] = []
        var balances: [SourcePresentation] = []
        for source in scoped {
            if usePool && source.familyID == "codex" { continue }
            if source.windows.isEmpty {
                balances.append(source)
            } else {
                subscriptions.append(source)
            }
        }
        // Keep current login first in the Codex pool so the active account anchors the comparison table.
        let orderedPool = usePool ? codexInScope.sorted { a, b in
            if (a.isCurrentLogin == true) != (b.isCurrentLogin == true) { return a.isCurrentLogin == true }
            return false
        } : []
        return SectionedSources(subscriptionSources: subscriptions, codexPool: orderedPool, balanceSources: balances)
    }

    private static func pickRecommendedCodex(in sources: [SourcePresentation], enabled: Set<String>, switchable: Set<String>) -> SourcePresentation? {
        guard sources.count >= 2 else { return nil }
        let candidates = sources.filter { source in
            guard enabled.contains(source.id), source.isCurrentLogin != true else { return false }
            if case .signInRequired = source.status { return false }
            if !switchable.isEmpty && !switchable.contains(source.id) { return false }
            guard !source.windows.isEmpty else { return false }
            // Never recommend an account where any active window is already exhausted.
            return !source.windows.contains { $0.remaining < 0.5 }
        }
        return candidates.max { a, b in
            let minA = a.windows.map(\.remaining).min() ?? 0
            let minB = b.windows.map(\.remaining).min() ?? 0
            if abs(minA - minB) > 0.5 { return minA < minB }
            let weekA = a.windows.first { $0.span == .weekly }?.remaining ?? minA
            let weekB = b.windows.first { $0.span == .weekly }?.remaining ?? minB
            return weekA < weekB
        }
    }
}
