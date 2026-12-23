import Foundation
import os

private let activityLog = Logger(subsystem: "com.quotaclock", category: "activity")

/// Estimated API-equivalent USD cost from local logs, paired with tokens that lacked public pricing.
public struct CostEstimate: Codable, Equatable, Sendable {
    public var usd: Double
    public var unpricedTokens: Int64

    public init(usd: Double = 0, unpricedTokens: Int64 = 0) {
        self.usd = usd.isFinite && usd >= 0 ? usd : 0
        self.unpricedTokens = max(0, unpricedTokens)
    }

    public var hasValue: Bool { usd > 0 || unpricedTokens > 0 }
    public var isIncomplete: Bool { unpricedTokens > 0 }

    private enum CodingKeys: String, CodingKey { case usd, unpricedTokens }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawUSD = try c.decodeIfPresent(Double.self, forKey: .usd) ?? 0
        let rawUnpriced = try c.decodeIfPresent(Int64.self, forKey: .unpricedTokens) ?? 0
        self.init(usd: rawUSD, unpricedTokens: rawUnpriced)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(usd, forKey: .usd)
        if unpricedTokens > 0 { try c.encode(unpricedTokens, forKey: .unpricedTokens) }
    }

    public static func + (lhs: Self, rhs: Self) -> Self {
        CostEstimate(usd: lhs.usd + rhs.usd, unpricedTokens: TokenActivity.sum([lhs.unpricedTokens, rhs.unpricedTokens]))
    }
    public static func sum<S: Sequence>(_ estimates: S) -> CostEstimate? where S.Element == CostEstimate {
        var total = CostEstimate(), any = false
        for item in estimates where item.hasValue {
            total = total + item
            any = true
        }
        return any ? total : nil
    }
}

/// One hour of local usage and estimated API-equivalent USD cost.
public struct HourlyUsage: Codable, Equatable, Sendable {
    public var hour: Date
    public var tokens: Int64
    public var costUSD: Double
    public var unpricedTokens: Int64

    public init(hour: Date, tokens: Int64, costUSD: Double, unpricedTokens: Int64 = 0) {
        self.hour = hour
        self.tokens = max(0, tokens)
        self.costUSD = costUSD.isFinite && costUSD >= 0 ? costUSD : 0
        self.unpricedTokens = max(0, unpricedTokens)
    }
}

/// Local Codex usage grouped by weekly rate-limit reset fingerprint (`planType` + `secondaryResetAt`).
public struct CodexWindowUsage: Codable, Equatable, Sendable {
    public var planType: String?
    public var secondaryResetAt: Int64
    public var tokens: Int64
    public var costUSD: Double
    public var unpricedTokens: Int64

    public init(planType: String?, secondaryResetAt: Int64, tokens: Int64, costUSD: Double, unpricedTokens: Int64 = 0) {
        self.planType = planType?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().nilIfEmpty
        self.secondaryResetAt = secondaryResetAt
        self.tokens = max(0, tokens)
        self.costUSD = costUSD.isFinite && costUSD >= 0 ? costUSD : 0
        self.unpricedTokens = max(0, unpricedTokens)
    }
}

/// API-equivalent USD cost attributed to a source's active weekly quota window.
public struct QuotaWindowCost: Equatable, Sendable {
    public let tokens: Int64
    public let cost: CostEstimate
    public let start: Date
    public let end: Date
    public let isLocalOnly: Bool
    public let isAmbiguous: Bool
    /// Put together from whole days, of which the first and the last count in part.
    public let isEstimated: Bool

    public init(tokens: Int64, cost: CostEstimate, start: Date, end: Date, isLocalOnly: Bool, isAmbiguous: Bool = false, isEstimated: Bool = false) {
        self.tokens = tokens; self.cost = cost; self.start = start; self.end = end
        self.isLocalOnly = isLocalOnly; self.isAmbiguous = isAmbiguous; self.isEstimated = isEstimated
    }
}

/// What went through one turn of a source's quota.
public struct CycleUsage: Equatable, Sendable {
    /// From the logs on this Mac. Nil when they know nothing of this turn.
    public let local: QuotaWindowCost?
    /// What the account used on other devices, where a service reports whole accounts. Nil when that is as good as nothing.
    public let other: Int64?
    /// Some day was shared with another turn and got divided by time.
    public let otherIsEstimated: Bool
    public init(local: QuotaWindowCost?, other: Int64? = nil, otherIsEstimated: Bool = false) {
        self.local = local; self.other = other; self.otherIsEstimated = otherIsEstimated
    }
}

/// Parsed output of one local engine `cost` scan.
public struct TokenLogScan: Equatable, Sendable {
    public var days: [String: [String: Int64]]
    public var costs: [String: [String: CostEstimate]]
    public var hourly: [HourlyUsage]
    public var codexWindows: [CodexWindowUsage]
    /// Day → tokens that came from a cache, part of that day's tokens.
    public var cacheReads: [String: Int64]

    public init(days: [String: [String: Int64]] = [:],
                costs: [String: [String: CostEstimate]] = [:],
                hourly: [HourlyUsage] = [],
                codexWindows: [CodexWindowUsage] = [],
                cacheReads: [String: Int64] = [:]) {
        self.days = days; self.costs = costs; self.hourly = hourly; self.codexWindows = codexWindows; self.cacheReads = cacheReads
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

/// Tokens used per calendar day, by service and model. Days are written "2026-12-19".
///
/// Two kinds of figures meet here. Logs on this Mac name the model and reach up to now. Some services also
/// report daily totals for a whole account, other devices included. A day counts the larger of the two.
public struct TokenActivity: Codable, Equatable, Sendable {
    public private(set) var version = 1
    /// Day → service → model → tokens, from the logs on this Mac. "" holds tokens without a named model.
    public private(set) var logs: [String: [String: [String: Int64]]] = [:]
    /// Service → source → day → tokens, as reported for an account.
    public private(set) var reports: [String: [String: [String: Int64]]] = [:]
    /// Day → service → model → estimated USD cost & unpriced tokens, from local logs.
    public private(set) var costs: [String: [String: [String: CostEstimate]]]?
    /// Service → recent local hourly buckets (up to 15 days), for aligning with weekly quota reset times.
    public private(set) var hourly: [String: [HourlyUsage]]?
    /// Local Codex usage grouped by weekly reset fingerprint, for per-account attribution. Kept as long as the quota history.
    public private(set) var codexWindows: [CodexWindowUsage]?
    /// Day → service → tokens that came from a cache, part of those in `logs`.
    public private(set) var cacheReads: [String: [String: Int64]]?
    /// Service → the day when its logs were last counted a whole year back.
    private var yearCounted: [String: String]?
    /// Service → how much that count took over. An app that wants to know more counts the year once again.
    private var yearDetail: [String: Int]?
    /// 1 had the tokens, then the costs of a month. 2 has the costs of the whole year and what came from a cache.
    static let detail = 2
    static let keptDays = 400
    static let keptRecentSeconds: TimeInterval = 15 * 86_400
    static let keptWindowSeconds: TimeInterval = 100 * 86_400

    public init() {}

    // MARK: Recording

    /// Logs get cleaned up, and long ones are read in several passes. A day therefore only ever becomes more complete.
    public mutating func recordLogs(_ service: String, _ days: [String: [String: Int64]]) {
        for (day, models) in days where Self.isDay(day) {
            let total = Self.sum(models.values)
            if total > 0, total >= Self.sum(logs[day]?[service]?.values) { logs[day, default: [:]][service] = models }
        }
    }

    /// Records tokens, per-model API-equivalent USD estimates, recent hourly buckets, and Codex reset windows.
    public mutating func recordLogScan(_ service: String, _ scan: TokenLogScan) {
        var nextCosts = costs ?? [:]
        var touchedCosts = false
        for (day, models) in scan.days where Self.isDay(day) {
            let total = Self.sum(models.values)
            let previousTotal = Self.sum(logs[day]?[service]?.values)
            guard total > 0, total >= previousTotal else { continue }
            logs[day, default: [:]][service] = models
            if let reads = scan.cacheReads[day] { cacheReads = (cacheReads ?? [:]).merging([day: [service: reads]]) { $0.merging($1) { $1 } } }
            if let dayCosts = scan.costs[day], !dayCosts.isEmpty {
                let existing = nextCosts[day]?[service]
                let oldUnpriced = existing.map { Self.sum($0.values.map(\.unpricedTokens)) } ?? Int64.max
                let newUnpriced = Self.sum(dayCosts.values.map(\.unpricedTokens))
                if existing == nil || total > previousTotal || newUnpriced <= oldUnpriced {
                    nextCosts[day, default: [:]][service] = dayCosts
                    touchedCosts = true
                }
            }
        }
        if touchedCosts || costs != nil { costs = nextCosts }

        if !scan.hourly.isEmpty {
            var map = Dictionary(uniqueKeysWithValues: (hourly?[service] ?? []).map { (Int64($0.hour.timeIntervalSince1970.rounded()), $0) })
            for item in scan.hourly where item.tokens > 0 || item.costUSD > 0 {
                let key = Int64(item.hour.timeIntervalSince1970.rounded())
                if let old = map[key] {
                    if item.tokens > old.tokens || (item.tokens == old.tokens && (item.unpricedTokens <= old.unpricedTokens || item.costUSD != old.costUSD)) {
                        map[key] = item
                    }
                } else {
                    map[key] = item
                }
            }
            var nextHourly = hourly ?? [:]
            nextHourly[service] = map.values.sorted { $0.hour < $1.hour }
            hourly = nextHourly
        }

        if service == "codex", !scan.codexWindows.isEmpty {
            var merged = codexWindows ?? []
            for item in scan.codexWindows where item.tokens > 0 || item.costUSD > 0 {
                if let idx = merged.firstIndex(where: { $0.planType == item.planType && abs($0.secondaryResetAt - item.secondaryResetAt) <= 120 }) {
                    let old = merged[idx]
                    if item.tokens > old.tokens || (item.tokens == old.tokens && (item.unpricedTokens <= old.unpricedTokens || item.costUSD != old.costUSD)) {
                        merged[idx] = item
                    }
                } else {
                    merged.append(item)
                }
            }
            codexWindows = merged.sorted { $0.secondaryResetAt > $1.secondaryResetAt }
        }
    }

    /// Going back a year takes seconds, so it happens once a week and not at every start of the app.
    func needsYear(_ service: String, now: Date, calendar: Calendar) -> Bool {
        guard let last = yearCounted?[service], (yearDetail?[service] ?? 1) >= Self.detail else { return true }
        return !Self.days(7, now: now, calendar: calendar).contains { $0.key == last }
    }
    mutating func countedYear(_ service: String, now: Date, calendar: Calendar) {
        yearCounted = (yearCounted ?? [:]).merging([service: Self.key(now, calendar)]) { $1 }
        yearDetail = (yearDetail ?? [:]).merging([service: Self.detail]) { $1 }
    }
    public mutating func recordReport(_ service: String, source: String, _ days: [UsageDay]) {
        for day in days where day.tokens > 0 { reports[service, default: [:]][source, default: [:]][Self.key(day.date, Self.utc)] = day.tokens }
    }
    /// Forgets a removed account, and the logs of a service that has no account left.
    public mutating func remove(source: String, service: String, isLast: Bool) {
        reports[service]?[source] = nil
        guard isLast else { return }
        reports[service] = nil; yearCounted?[service] = nil; yearDetail?[service] = nil
        for day in logs.keys { logs[day]?[service] = nil }
        logs = logs.filter { !$0.value.isEmpty }
        if var nextCosts = costs {
            for day in nextCosts.keys { nextCosts[day]?[service] = nil }
            nextCosts = nextCosts.filter { !$0.value.isEmpty }
            costs = nextCosts.isEmpty ? nil : nextCosts
        }
        if var nextHourly = hourly {
            nextHourly[service] = nil
            hourly = nextHourly.isEmpty ? nil : nextHourly
        }
        if service == "codex" { codexWindows = nil }
        cacheReads = cacheReads.map { $0.mapValues { $0.filter { $0.key != service } }.filter { !$0.value.isEmpty } }
    }
    mutating func trim(now: Date, calendar: Calendar) {
        guard let first = calendar.date(byAdding: .day, value: -Self.keptDays, to: now).map({ Self.key($0, calendar) }) else { return }
        logs = logs.filter { $0.key >= first }
        reports = reports.mapValues { $0.mapValues { $0.filter { $0.key >= first } } }
        if let currentCosts = costs {
            let trimmed = currentCosts.filter { $0.key >= first }
            costs = trimmed.isEmpty ? nil : trimmed
        }
        cacheReads = cacheReads?.filter { $0.key >= first }
        let recentCutoff = now.addingTimeInterval(-Self.keptRecentSeconds)
        if let currentHourly = hourly {
            let trimmed = currentHourly.mapValues { $0.filter { $0.hour >= recentCutoff } }.filter { !$0.value.isEmpty }
            hourly = trimmed.isEmpty ? nil : trimmed
        }
        if let currentWindows = codexWindows {
            let cutoffEpoch = Int64(now.addingTimeInterval(-Self.keptWindowSeconds).timeIntervalSince1970)
            let trimmed = currentWindows.filter { $0.secondaryResetAt >= cutoffEpoch }
            codexWindows = trimmed.isEmpty ? nil : trimmed
        }
    }

    // MARK: Reading

    public func tokens(_ service: String, on day: String) -> Int64 {
        let reported = (reports[service] ?? [:]).values.compactMap { $0[day] }
        return max(Self.sum(logs[day]?[service]?.values), Self.countsPerAccount(service) ? Self.sum(reported) : reported.max() ?? 0)
    }
    /// Codex counts every account on its own, with all its devices. Any other service reads the logs of this Mac, which name no account:
    /// each of its logins then reports the very same tokens.
    public static func countsPerAccount(_ service: String) -> Bool { service == "codex" }
    private func localTokens(_ service: String, on day: String) -> Int64 { Self.sum(logs[day]?[service]?.values) }
    /// Estimated API-equivalent USD cost of one service on one local day, from local logs.
    public func cost(_ service: String, on day: String) -> CostEstimate? {
        guard let models = costs?[day]?[service] else { return nil }
        return CostEstimate.sum(models.values)
    }
    /// Whether there is any price to show at all.
    public var knowsCosts: Bool { costs?.values.contains { $0.values.contains { $0.values.contains { $0.usd > 0 } } } ?? false }
    /// How much of the tokens on this Mac came from a cache over the last days, in percent. Services and days that do not tell are left out.
    public func cacheShare(of services: [String], last count: Int = 1, now: Date, calendar: Calendar = .current) -> Double? {
        var all = 0.0, read = 0.0
        for day in Self.days(count, now: now, calendar: calendar).map(\.key) {
            for service in services { if let cached = cacheReads?[day]?[service] { all += Double(localTokens(service, on: day)); read += Double(cached) } }
        }
        return all > 0 ? min(100, read / all * 100) : nil
    }
    /// The first day with a record of any of these services. Nothing is known of the days before it, which is not the same as no use.
    public func firstDay(of services: [String], calendar: Calendar = .current) -> Date? {
        let wanted = Set(services)
        let logged = logs.filter { $0.value.contains { wanted.contains($0.key) && $0.value.contains { $0.value > 0 } } }.keys.min()
        let reported = reports.filter { wanted.contains($0.key) }.flatMap { $0.value.values.flatMap(\.keys) }.min()
        guard let first = [logged, reported].compactMap({ $0 }).min() else { return nil }
        let parts = first.split(separator: "-").compactMap { Int($0) }
        var gregorian = Calendar(identifier: .gregorian); gregorian.timeZone = calendar.timeZone
        return parts.count == 3 ? gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) : nil
    }
    /// The last days up to and including today. Services by total, largest first, all covering the same days.
    public func services(last count: Int, of services: [(id: String, title: String)], now: Date, calendar: Calendar = .current) -> [ServiceTokens] {
        let days = Self.days(count, now: now, calendar: calendar)
        return services.map { service in
            ServiceTokens(id: service.id, title: service.title, days: days.map {
                .init(date: $0.date, tokens: tokens(service.id, on: $0.key), cost: cost(service.id, on: $0.key),
                      localTokens: localTokens(service.id, on: $0.key))
            })
        }.filter { $0.total > 0 }.sorted { $0.total == $1.total ? $0.id < $1.id : $0.total > $1.total }
    }
    /// One source's own days. Logs do not tell accounts apart, so a source that shares its service counts only its own report.
    public func days(last count: Int, of source: String, in service: String, shared: Bool, now: Date, calendar: Calendar = .current) -> [ServiceTokens.Day] {
        Self.days(count, now: now, calendar: calendar).map { day in
            .init(date: day.date,
                  tokens: shared ? reports[service]?[source]?[day.key] ?? 0 : tokens(service, on: day.key),
                  cost: shared ? nil : cost(service, on: day.key),
                  localTokens: shared ? nil : localTokens(service, on: day.key))
        }
    }
    public func totals(last count: Int, of services: [String], now: Date, calendar: Calendar = .current) -> [ServiceTokens.Day] {
        Self.days(count, now: now, calendar: calendar).map { day in
            .init(date: day.date,
                  tokens: Self.sum(services.map { tokens($0, on: day.key) }),
                  cost: CostEstimate.sum(services.compactMap { cost($0, on: day.key) }),
                  localTokens: Self.sum(services.map { localTokens($0, on: day.key) }))
        }
    }
    /// The days of this month with today as the last one. Empty on the first of a month, when they are today alone.
    public func month(of services: [String], now: Date, calendar: Calendar = .current) -> [ServiceTokens.Day] {
        let day = calendar.component(.day, from: now)
        return day > 1 ? totals(last: day, of: services, now: now, calendar: calendar) : []
    }
    /// Models by tokens on this Mac, largest first. One model counts once, whichever app or effort level used it.
    public func models(last count: Int, of services: [String], now: Date, calendar: Calendar = .current) -> [ModelTokens] {
        var found: [String: Int64] = [:]
        var foundCosts: [String: CostEstimate] = [:]
        for day in Self.days(count, now: now, calendar: calendar) {
            for service in services {
                let dayCosts = costs?[day.key]?[service]
                for (name, tokens) in logs[day.key]?[service] ?? [:] where !name.isEmpty && tokens > 0 {
                    let canonical = ModelTokens.name(name)
                    found[canonical, default: 0] = Self.sum([found[canonical] ?? 0, tokens])
                    if let estimate = dayCosts?[name], estimate.hasValue {
                        foundCosts[canonical] = (foundCosts[canonical] ?? CostEstimate()) + estimate
                    }
                }
            }
        }
        return found.map { ModelTokens(name: $0.key, tokens: $0.value, cost: foundCosts[$0.key]) }
            .sorted { $0.tokens == $1.tokens ? $0.name < $1.name : $0.tokens > $1.tokens }
    }

    /// What one turn of a source's quota took, on this Mac and elsewhere. `cycles` are all known turns of the source, `others` those of every other source.
    public func usage(of cycle: QuotaCycle, source: SourcePresentation, cycles: [QuotaCycle],
                      others: [(source: SourcePresentation, cycles: [QuotaCycle])], now: Date, calendar: Calendar = .current) -> CycleUsage? {
        let service = DisplaySourceID.provider(of: source.familyID)
        let rivals = others.filter { DisplaySourceID.provider(of: $0.source.familyID) == service && $0.source.id != source.id }
            .map { Rival(plan: $0.source.plan, resets: $0.cycles.map(\.resets)) }
        let local = windowCost(service, plan: source.plan, resets: cycle.resets, start: cycle.start, end: cycle.end, rivals: rivals, now: now, calendar: calendar)
        guard service == "codex", let reported = reported(source.id, service: service, in: cycle, of: cycles, now: now) else { return local.map { CycleUsage(local: $0) } }
        let rest = reported.tokens - (local.map { $0.isAmbiguous ? 0 : $0.tokens } ?? 0)
        // Both counts are taken at different moments, so a small rest tells nothing.
        let other = rest > 0 && Double(rest) >= 0.02 * Double(reported.tokens) ? rest : nil
        return local == nil && other == nil ? nil : CycleUsage(local: local, other: other, otherIsEstimated: reported.isEstimated)
    }

    /// Another account of the same service. Logs name no account, only its plan and the reset time of its quota.
    private struct Rival { let plan: String?, resets: [ClosedRange<Date>] }
    private static let sameWindow: TimeInterval = 180

    private func windowCost(_ service: String, plan: String?, resets: ClosedRange<Date>, start: Date, end: Date, rivals: [Rival],
                            now: Date, calendar: Calendar = .current) -> QuotaWindowCost? {
        func near(_ range: ClosedRange<Date>) -> Bool {
            range.lowerBound <= resets.upperBound.addingTimeInterval(Self.sameWindow) && range.upperBound >= resets.lowerBound.addingTimeInterval(-Self.sameWindow)
        }
        if service == "codex" {
            let own = Self.normalizedCodexPlan(plan)
            let ambiguous = rivals.contains { rival in
                let other = Self.normalizedCodexPlan(rival.plan)
                return (own == nil || other == nil || own == other) && rival.resets.contains(where: near)
            }
            if ambiguous { return QuotaWindowCost(tokens: 0, cost: CostEstimate(), start: start, end: end, isLocalOnly: true, isAmbiguous: true) }
            let matched = (codexWindows ?? []).filter { window in
                let reset = Date(timeIntervalSince1970: Double(window.secondaryResetAt))
                return (window.planType == nil || own == nil || window.planType == own) && near(reset...reset)
            }
            if !matched.isEmpty {
                let cost = CostEstimate(usd: matched.reduce(0.0) { $0 + $1.costUSD }, unpricedTokens: Self.sum(matched.map(\.unpricedTokens)))
                return QuotaWindowCost(tokens: Self.sum(matched.map(\.tokens)), cost: cost, start: start, end: end, isLocalOnly: true)
            }
            // A single Codex account with no parsed reset-fingerprint rows yet can still fall back to hourly slices.
            guard rivals.isEmpty else { return nil }
        }
        // Hours are only kept for a while. Before that the days have to do.
        guard start >= now.addingTimeInterval(-Self.keptRecentSeconds) else { return daily(service, from: start, to: min(end, now), calendar: calendar) }
        guard let buckets = hourly?[service], !buckets.isEmpty else { return nil }
        // Round boundary to nearest hour to absorb 1-2s reset-timestamp jitter (e.g. 21:59:59 -> 22:00:00).
        let alignedStart = Date(timeIntervalSince1970: (start.timeIntervalSince1970 / 3600).rounded() * 3600)
        let alignedEnd = Date(timeIntervalSince1970: (end.timeIntervalSince1970 / 3600).rounded() * 3600)
        let slice = buckets.filter { $0.hour >= alignedStart && $0.hour < alignedEnd }
        let tokens = Self.sum(slice.map(\.tokens))
        let estimate = CostEstimate(usd: slice.reduce(0.0) { $0 + $1.costUSD }, unpricedTokens: Self.sum(slice.map(\.unpricedTokens)))
        guard tokens > 0 || estimate.hasValue else { return nil }
        return QuotaWindowCost(tokens: tokens, cost: estimate, start: start, end: end, isLocalOnly: true)
    }
    private func daily(_ service: String, from start: Date, to end: Date, calendar: Calendar) -> QuotaWindowCost? {
        var day = calendar.startOfDay(for: start), tokens = 0.0, usd = 0.0, unpriced = 0.0
        while day < end, let next = calendar.date(byAdding: .day, value: 1, to: day) {
            let share = min(end, next).timeIntervalSince(max(start, day)) / next.timeIntervalSince(day), key = Self.key(day, calendar)
            tokens += share * Double(localTokens(service, on: key))
            if let cost = cost(service, on: key) { usd += share * cost.usd; unpriced += share * Double(cost.unpricedTokens) }
            day = next
        }
        guard tokens > 0 || usd > 0 else { return nil }
        return QuotaWindowCost(tokens: Int64(tokens.rounded()), cost: CostEstimate(usd: usd, unpricedTokens: Int64(unpriced.rounded())), start: start, end: end, isLocalOnly: true, isEstimated: true)
    }
    /// What an account reported for one of its turns, every device included. Reports come per UTC day, so a day that two turns share is divided by time.
    func reported(_ source: String, service: String, in cycle: QuotaCycle, of cycles: [QuotaCycle], now: Date) -> (tokens: Int64, isEstimated: Bool)? {
        guard let days = reports[service]?[source], !days.isEmpty else { return nil }
        var day = Self.utc.startOfDay(for: cycle.start), tokens = 0.0, estimated = false
        while day < min(cycle.end, now) {
            let next = day.addingTimeInterval(86_400)
            func within(_ from: Date, _ to: Date) -> TimeInterval { max(0, min(to, next, now).timeIntervalSince(max(from, day))) }
            if let amount = days[Self.key(day, Self.utc)], amount > 0 {
                // Between two known turns nothing was used. Before the first one there may have been another.
                let known = cycles.reduce(0) { $0 + within($1.start, $1.end) }, before = cycles.first.map { within(.distantPast, $0.start) } ?? 0
                let share = known + before > 0 ? min(1, within(cycle.start, cycle.end) / (known + before)) : 0
                if share > 0, share < 0.999 { estimated = true }
                tokens += Double(amount) * share
            }
            day = next
        }
        return (Int64(tokens.rounded()), estimated)
    }

    static func normalizedCodexPlan(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().replacingOccurrences(of: "_", with: "").replacingOccurrences(of: " ", with: "")
        switch cleaned {
        case "": return nil
        case "pro5x", "prolite": return "prolite"
        case "pro20x", "pro": return "pro"
        case "plus": return "plus"
        case "team": return "team"
        case "free": return "free"
        case "business": return "business"
        case "enterprise": return "enterprise"
        default: return cleaned
        }
    }

    /// The last days of every source and service, small enough to travel with the snapshot.
    public func recent(_ count: Int = 14, sources: [(id: String, service: String)], now: Date, calendar: Calendar = .current) -> TokenDays {
        let keys = Self.days(count, now: now, calendar: calendar).map(\.key), shared = Dictionary(grouping: sources, by: \.service).filter { $0.value.count > 1 }
        var result = TokenDays(end: keys.last ?? "")
        for source in sources {
            if result.services[source.service] == nil { result.services[source.service] = keys.map { tokens(source.service, on: $0) } }
            if shared[source.service] != nil { result.sources[source.id] = keys.map { reports[source.service]?[source.id]?[$0] ?? 0 } }
        }
        return result
    }

    // MARK: Days

    static let utc: Calendar = { var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!; return calendar }()
    static func key(_ date: Date, _ calendar: Calendar) -> String {
        var gregorian = Calendar(identifier: .gregorian); gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
    private static func isDay(_ key: String) -> Bool { key.count == 10 && key.split(separator: "-").map(\.count) == [4, 2, 2] && key.allSatisfy { $0 == "-" || $0.isASCII && $0.isNumber } }
    static func days(_ count: Int, now: Date, calendar: Calendar) -> [(date: Date, key: String)] {
        let today = calendar.startOfDay(for: now)
        return (0..<max(1, count)).reversed().compactMap { offset in calendar.date(byAdding: .day, value: -offset, to: today).map { ($0, key($0, calendar)) } }
    }
    static func sum<S: Sequence>(_ values: S?) -> Int64 where S.Element == Int64 {
        (values.map(Array.init) ?? []).reduce(0) { let (sum, overflow) = $0.addingReportingOverflow($1); return overflow ? .max : sum }
    }
}

/// Tokens of the last days for the widgets and the screen saver, which cannot read the record itself.
public struct TokenDays: Codable, Equatable, Sendable {
    /// The day of every last value, such as "2026-12-19".
    public var end: String
    public var services: [String: [Int64]] = [:]
    /// Only accounts that share a service. Any other source has its service's figures.
    public var sources: [String: [Int64]] = [:]

    public init(end: String, services: [String: [Int64]] = [:], sources: [String: [Int64]] = [:]) { self.end = end; self.services = services; self.sources = sources }
    var isValid: Bool { [services, sources].flatMap(\.values).allSatisfy { $0.count <= 31 && $0.allSatisfy { $0 >= 0 } } }

    public func days(of provider: ProviderQuota, last count: Int = 14, now: Date, calendar: Calendar = .current) -> [ServiceTokens.Day] {
        // A remembered login has no tokens of its own here: the logs are those of whoever is signed in.
        let shared = provider.account == nil || (sources.isEmpty && provider.account?.signature.isEmpty == false)
        return dated(sources[provider.id] ?? (shared ? services[provider.baseProviderID] : nil) ?? [], last: count, now: now, calendar: calendar)
    }
    /// Services by total, largest first, all covering the same days.
    public func services(_ shown: [(id: String, title: String)], last count: Int = 7, now: Date, calendar: Calendar = .current) -> [ServiceTokens] {
        shown.map { ServiceTokens(id: $0.id, title: $0.title, days: dated(services[$0.id] ?? [], last: count, now: now, calendar: calendar)) }
            .filter { $0.total > 0 }.sorted { $0.total == $1.total ? $0.id < $1.id : $0.total > $1.total }
    }
    /// Days up to today, even when midnight passed since the figures were written.
    private func dated(_ values: [Int64], last count: Int, now: Date, calendar: Calendar) -> [ServiceTokens.Day] {
        guard !values.isEmpty else { return [] }
        let days = TokenActivity.days(count, now: now, calendar: calendar), today = calendar.startOfDay(for: now)
        // Counted from the written day, not found by it: it may lie before the first day shown. Mostly it is today.
        let written = (0..<62).first { offset in calendar.date(byAdding: .day, value: -offset, to: today).map { TokenActivity.key($0, calendar) } == end }
        return days.enumerated().map { index, day in
            let place = written.map { values.count - 1 - (days.count - 1 - index) + $0 } ?? -1
            return .init(date: day.date, tokens: values.indices.contains(place) ? values[place] : 0)
        }
    }
}

public struct ModelTokens: Identifiable, Equatable, Sendable {
    public let name: String
    public let tokens: Int64
    public let cost: CostEstimate?
    public var id: String { name }

    public init(name: String, tokens: Int64, cost: CostEstimate? = nil) {
        self.name = name; self.tokens = tokens; self.cost = cost
    }

    /// Drops what does not change the model: a path in front, a release date and the effort level behind.
    static func name(_ raw: String) -> String {
        var name = raw.split(separator: "/").last.map(String.init)?.lowercased() ?? raw
        while let end = name.lastIndex(of: "-") {
            let suffix = name[name.index(after: end)...]
            guard ["minimal", "low", "medium", "high", "xhigh", "tiered", "trial", "thinking"].contains(suffix)
                || (suffix == "h" && name[..<end].contains("-"))
                || suffix.count == 8 && suffix.hasPrefix("20") && suffix.allSatisfy(\.isNumber) else { break }
            name = String(name[..<end])
        }
        return name
    }
    /// Catalog id of the service whose mark stands for the model's maker.
    public var makerID: String? {
        let makers = [("claude", "claude-code"), ("gpt", "codex"), ("codex", "codex"), ("o1", "codex"), ("o3", "codex"), ("o4", "codex"),
                      ("deepseek", "deepseek"), ("kimi", "kimi"), ("glm", "glm"), ("qwen", "bailian"), ("gemini", "gemini")]
        return makers.first { name.hasPrefix($0.0) }?.1
    }
}

/// How far back the squares of the overview go.
public enum ActivityRange: Int, CaseIterable, Sendable {
    case sixty = 60, half = 182, year = 365
    public var days: Int { rawValue }
}
/// Squares that fill one area however many days they stand for. Another range changes their size and nothing else.
public struct ActivityFit: Equatable, Sendable {
    public static let gap = 0.16
    public let rows: Int, columns: Int
    /// From one square to the next.
    public let stepX: Double, stepY: Double
    /// How far the squares are from being square, 0 when they are.
    var skew: Double { abs(log(stepX / stepY)) }

    /// As many rows as make the shapes squarest.
    public init(_ days: Int, width: Double, height: Double) {
        func fit(_ rows: Int) -> (rows: Int, columns: Int, x: Double, y: Double) {
            let columns = Int((Double(max(1, days)) / Double(rows)).rounded(.up))
            return (rows, columns, max(1, width) / (Double(columns) - Self.gap), max(1, height) / (Double(rows) - Self.gap))
        }
        let best = (1...24).map(fit).min { abs(log($0.x / $0.y)) < abs(log($1.x / $1.y)) }!
        rows = best.rows; columns = best.columns; stepX = best.x; stepY = best.y
    }
    /// The one height, for a width, at which every range comes out in good squares.
    public static func height(width: Double, within heights: ClosedRange<Double>) -> Double {
        stride(from: heights.lowerBound, through: heights.upperBound, by: 1).min { a, b in worst(width, a) < worst(width, b) } ?? heights.lowerBound
    }
    private static func worst(_ width: Double, _ height: Double) -> Double { ActivityRange.allCases.map { ActivityFit($0.days, width: width, height: height).skew }.max() ?? 0 }
}
/// Daily use as squares: from top to bottom, then from left to right, so that the last one is today.
public struct ActivityGrid: Equatable, Sendable {
    public struct Cell: Equatable, Sendable {
        public let day: ServiceTokens.Day
        /// 0 without use, then 1 to 4 by the amount, compared with the busiest days.
        public let level: Int
        /// False before the first record. Nothing is known of such a day, which is not the same as no use.
        public let isRecorded: Bool
        public var date: Date { day.date }
    }
    public struct Month: Equatable, Sendable { public let column: Int, date: Date }
    /// Nil where the first column starts later than the others.
    public let columns: [[Cell?]]
    /// Where a month's name fits without touching the next one.
    public let months: [Month]
    public var rows: Int { columns.first?.count ?? 0 }
    public var cells: [Cell] { columns.flatMap { $0.compactMap { $0 } } }

    /// `days` end with today and have no gaps. `first` is the first day of any record. A month's name takes `label` columns.
    public init(_ days: [ServiceTokens.Day], rows: Int, unit: UsageUnit = .tokens, since first: Date? = nil, label: Int = 3, calendar: Calendar = .current) {
        guard !days.isEmpty, rows > 0 else { columns = []; months = []; return }
        let used = days.map { $0.value(unit) }.filter { $0 > 0 }.sorted()
        // A few extraordinary days must not make all others look idle.
        let busy = used.isEmpty ? 1 : used[Int(0.95 * Double(used.count - 1))]
        let cells: [Cell?] = Array(repeating: nil, count: (rows - days.count % rows) % rows) + days.map { day in
            let value = day.value(unit)
            return Cell(day: day, level: value > 0 ? 1 + [0.12, 0.35, 0.68].filter { value / busy >= $0 }.count : 0, isRecorded: first.map { day.date >= $0 } ?? true)
        }
        columns = stride(from: 0, to: cells.count, by: rows).map { Array(cells[$0..<$0 + rows]) }
        // The rest of a month at the very left is named only when the first whole one leaves room for it.
        var starts = columns.enumerated().compactMap { index, column in
            column.compactMap { $0 }.first { calendar.component(.day, from: $0.date) == 1 }.map { Month(column: index, date: $0.date) }
        }
        if let start = days.first?.date, starts.first.map({ $0.column >= label }) ?? true { starts.insert(Month(column: 0, date: start), at: 0) }
        while let last = starts.last, starts.count > 1, columns.count - last.column < label - 1 { starts.removeLast() }
        // Where names would touch, every second one goes, or two of three: the rest stay evenly apart.
        let steps = (1...12).first { step in
            let kept = starts.indices.filter { (starts.count - 1 - $0) % step == 0 }
            return zip(kept, kept.dropFirst()).allSatisfy { starts[$1].column - starts[$0].column >= label }
        } ?? 12
        months = starts.indices.filter { (starts.count - 1 - $0) % steps == 0 }.map { starts[$0] }
    }

    /// Days with any use, the most of them in a row, and the busiest one.
    public func summary(_ unit: UsageUnit) -> (active: Int, streak: Int, busiest: ServiceTokens.Day?) {
        var active = 0, streak = 0, run = 0, busiest: ServiceTokens.Day?
        for day in cells.map(\.day).sorted(by: { $0.date < $1.date }) {
            if day.tokens > 0 { active += 1; run += 1; streak = max(streak, run) } else { run = 0 }
            if day.value(unit) > (busiest?.value(unit) ?? 0) { busiest = day }
        }
        return (active, streak, busiest)
    }
}

/// Reads the daily token totals, API-equivalent USD estimates, and recent hourly/window breakdowns from local logs.
public enum TokenLogs {
    /// Services with logs on this Mac and the names the engine knows them by.
    public static let engineIDs = ["claude-code": "claude", "codex": "codex", "antigravity": "antigravity"]

    /// Day → model → tokens.
    static func parse(_ data: Data, engineID: String) throws -> [String: [String: Int64]] {
        try parseScan(data, engineID: engineID).days
    }

    /// Parses tokens, per-model USD cost estimates, recent hourly buckets, and Codex weekly reset windows.
    static func parseScan(_ data: Data, engineID: String) throws -> TokenLogScan {
        guard let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]], rows.count == 1,
              rows[0]["provider"] as? String == engineID, let daily = rows[0]["daily"] as? [[String: Any]] else { throw ProviderFetchError.invalidResponse }
        func count(_ raw: Any?) -> Int64? {
            guard let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite,
                  number.doubleValue >= 0, number.doubleValue < Double(Int64.max) else { return nil }
            return number.int64Value
        }
        func amount(_ raw: Any?) -> Double? {
            guard let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite,
                  number.doubleValue >= 0 else { return nil }
            return number.doubleValue
        }
        let currency = (rows[0]["currencyCode"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let isUSD = currency == nil || currency == "USD"
        let hasCostMetadata = isUSD && (rows[0]["last30DaysCostUSD"] != nil || rows[0]["sessionCostUSD"] != nil
            || daily.contains { $0["totalCost"] != nil || ($0["modelBreakdowns"] as? [[String: Any]] ?? []).contains { $0["cost"] != nil || $0["unpricedTokens"] != nil } })

        var days: [String: [String: Int64]] = [:]
        var costs: [String: [String: CostEstimate]] = [:]
        var cacheReads: [String: Int64] = [:]
        for row in daily {
            guard let day = row["date"] as? String, let total = count(row["totalTokens"]) else { continue }
            if let reads = count(row["cacheReadTokens"]) { cacheReads[day] = min(reads, total) }
            var models: [String: Int64] = [:]
            var modelCosts: [String: CostEstimate] = [:]
            let breakdowns = row["modelBreakdowns"] as? [[String: Any]] ?? []
            for model in breakdowns {
                guard let name = model["modelName"] as? String, name.count <= 120, let tokens = count(model["totalTokens"]) else { continue }
                models[name] = TokenActivity.sum([models[name] ?? 0, tokens])
                if hasCostMetadata {
                    let usd = amount(model["cost"])
                    let explicitUnpriced = count(model["unpricedTokens"]) ?? 0
                    let unpriced = explicitUnpriced > 0 ? explicitUnpriced : (usd == nil && tokens > 0 ? tokens : 0)
                    let estimate = CostEstimate(usd: usd ?? 0, unpricedTokens: unpriced)
                    if estimate.hasValue {
                        modelCosts[name] = (modelCosts[name] ?? CostEstimate()) + estimate
                    }
                }
            }
            let rest = total - TokenActivity.sum(models.values)
            if rest > 0 {
                models["", default: 0] += rest
                if hasCostMetadata {
                    let attributedUSD = modelCosts.values.reduce(0.0) { $0 + $1.usd }
                    let rowUSD = amount(row["totalCost"])
                    let extraUSD = rowUSD.map { max(0, $0 - attributedUSD) } ?? 0
                    let unpriced = extraUSD == 0 && rowUSD == nil ? rest : 0
                    let estimate = CostEstimate(usd: extraUSD, unpricedTokens: unpriced)
                    if estimate.hasValue { modelCosts[""] = (modelCosts[""] ?? CostEstimate()) + estimate }
                }
            } else if hasCostMetadata, modelCosts.isEmpty, total > 0 {
                let rowUSD = amount(row["totalCost"])
                let estimate = CostEstimate(usd: rowUSD ?? 0, unpricedTokens: rowUSD == nil ? total : 0)
                if estimate.hasValue { modelCosts[""] = estimate }
            }
            days[day] = models
            if !modelCosts.isEmpty { costs[day] = modelCosts }
        }

        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoPlain = ISO8601DateFormatter()
        func parseDate(_ raw: Any?) -> Date? {
            if let s = raw as? String { return isoFractional.date(from: s) ?? isoPlain.date(from: s) }
            if let n = amount(raw), n > 0 { return Date(timeIntervalSince1970: n) }
            return nil
        }

        var hourly: [HourlyUsage] = []
        if isUSD, let rawHourly = rows[0]["hourly"] as? [[String: Any]] {
            for item in rawHourly {
                guard let hour = parseDate(item["hour"]) else { continue }
                let tokens = count(item["totalTokens"]) ?? 0
                let usd = amount(item["totalCost"])
                let explicitUnpriced = count(item["unpricedTokens"]) ?? 0
                let unpriced = explicitUnpriced > 0 ? explicitUnpriced : (usd == nil && tokens > 0 ? tokens : 0)
                guard tokens > 0 || (usd ?? 0) > 0 else { continue }
                hourly.append(HourlyUsage(hour: hour, tokens: tokens, costUSD: usd ?? 0, unpricedTokens: unpriced))
            }
        }

        var codexWindows: [CodexWindowUsage] = []
        if isUSD, engineID == "codex", let rawWindows = rows[0]["codexWindows"] as? [[String: Any]] {
            for item in rawWindows {
                guard let resetAt = count(item["secondaryResetAt"]), resetAt > 0 else { continue }
                let tokens = count(item["totalTokens"]) ?? 0
                let usd = amount(item["totalCost"]) ?? 0
                let unpriced = count(item["unpricedTokens"]) ?? 0
                guard tokens > 0 || usd > 0 else { continue }
                codexWindows.append(CodexWindowUsage(
                    planType: item["planType"] as? String,
                    secondaryResetAt: resetAt,
                    tokens: tokens,
                    costUSD: usd,
                    unpricedTokens: unpriced))
            }
        }

        return TokenLogScan(days: days, costs: costs, hourly: hourly, codexWindows: codexWindows, cacheReads: cacheReads)
    }
}

/// Keeps the record on disk, so history outlives the logs it came from.
public actor TokenActivityStore {
    public static var defaultURL: URL {
        PrivateUsageFiles.directory.deletingLastPathComponent().appendingPathComponent("Activity/tokens.json")
    }
    private let url: URL
    private let transport: any ProviderEngineTransport
    private let calendar: Calendar
    private var value: TokenActivity?
    private var readAt: [String: Date] = [:]
    private var reading: Set<String> = []
    /// Counting failed, for instance because the logs take longer than the engine has. Trying again at every refresh would keep the Mac busy.
    private var failedAt: [String: Date] = [:]
    private static let pauseAfterFailure: TimeInterval = 900
    /// DeepSeek Harness counts by itself, day by day, in one small file.
    private let ledger: URL

    public init(url: URL = TokenActivityStore.defaultURL, transport: any ProviderEngineTransport = BundledProviderEngine(), calendar: Calendar = .current, ledger: URL = DeepSeekLocalUsage.ledgerURL) {
        self.url = url; self.transport = transport; self.calendar = calendar; self.ledger = ledger
    }
    public func current() -> TokenActivity {
        if let value { return value }
        var loaded = TokenActivity()
        if let data = try? Data(contentsOf: url) {
            if data.count <= 16_777_216, let stored = try? JSONDecoder().decode(TokenActivity.self, from: data), stored.version == 1 { loaded = stored }
            else {
                try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("corrupt.\(Int(Date().timeIntervalSince1970))"))
                activityLog.error("Token record unreadable, backed up and starting over")
            }
        }
        value = loaded
        return loaded
    }
    /// Takes over the daily totals that came with the quotas.
    public func record(_ providers: [ProviderQuota], now: Date = .now) -> TokenActivity {
        change(now) { activity in
            for provider in providers {
                let service = provider.baseProviderID
                activity.recordReport(service, source: provider.id, provider.usage?.reportedDays ?? provider.usage?.dailyHistory ?? [])
                // DeepSeek Harness only tells today's count, which becomes a history day by day.
                for meter in provider.products?.flatMap(\.meters) ?? [] where meter.id == "local.today.tokens" && (meter.resetAt ?? .distantPast) > now {
                    let today = calendar.dateComponents([.year, .month, .day], from: now)
                    if let day = TokenActivity.utc.date(from: today) { activity.recordReport(service, source: provider.id, [UsageDay(date: day, tokens: NSDecimalNumber(decimal: meter.value).int64Value)]) }
                }
            }
        }
    }
    /// Counts the logs of the last week again unless that happened within `age`, and those of a year once a week.
    public func readLogs(of services: Set<String>, olderThan age: TimeInterval, now: Date = .now) async -> TokenActivity {
        if services.contains("deepseek"), now.timeIntervalSince(readAt["deepseek"] ?? .distantPast) >= age {
            readAt["deepseek"] = now
            if let scan = DeepSeekLocalUsage.ledger(ledger).flatMap({ try? DeepSeekLocalUsage.scan($0) }) { _ = change(now) { $0.recordLogScan("deepseek", scan) } }
        }
        for service in services.sorted() {
            guard let engineID = TokenLogs.engineIDs[service], !reading.contains(service), now.timeIntervalSince(readAt[service] ?? .distantPast) >= age,
                  now.timeIntervalSince(failedAt[service] ?? .distantPast) >= Self.pauseAfterFailure else { continue }
            reading.insert(service)
            do {
                let state = current()
                let year = state.needsYear(service, now: now, calendar: calendar)
                if let data = try await transport.cost(provider: engineID, days: year ? 365 : 8) {
                    let scan = try TokenLogs.parseScan(data, engineID: engineID)
                    _ = change(now) {
                        $0.recordLogScan(service, scan)
                        if year { $0.countedYear(service, now: now, calendar: calendar) }
                    }
                    readAt[service] = now; failedAt[service] = nil
                }
            } catch {
                failedAt[service] = now
                activityLog.error("\(service, privacy: .public) token logs not read: \(String(describing: type(of: error)), privacy: .public)")
            }
            reading.remove(service)
        }
        return current()
    }
    public func remove(source: String, service: String, isLast: Bool) -> TokenActivity {
        if isLast { readAt[service] = nil }
        return change(.now) { $0.remove(source: source, service: service, isLast: isLast) }
    }
    private func change(_ now: Date, _ edit: (inout TokenActivity) -> Void) -> TokenActivity {
        let before = current()
        var next = before
        edit(&next); next.trim(now: now, calendar: calendar)
        guard next != before else { return before }
        value = next
        do { try PrivateUsageFiles.write(next, to: url, maximumBytes: 16_777_216) }
        catch { activityLog.error("Token record not saved: \(String(describing: type(of: error)), privacy: .public)") }
        return next
    }
}
