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
