import Foundation

/// What the user hears about: that a quota filled up again, and whatever else is switched on.
public struct QuotaAlertSettings: Codable, Equatable, Sendable {
    /// Of every service.
    public var reset = true
    public var low = false
    public var lowThreshold = 20.0
    public var runsOutEarly = false
    public var lowBalance = false
    /// In the balance's own currency.
    public var balanceThreshold = 5.0
    public var mutedSources: Set<String> = []
    public init() {}
    public var anyEnabled: Bool { low || runsOutEarly || reset || lowBalance }
    /// "reset" was off by default and left out Codex. What it was set to then does not count for this one.
    private enum CodingKeys: String, CodingKey { case reset = "resets", low, lowThreshold, runsOutEarly, lowBalance, balanceThreshold, mutedSources }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), d = Self()
        low = try c.decodeIfPresent(Bool.self, forKey: .low) ?? d.low
        lowThreshold = min(90, max(1, try c.decodeIfPresent(Double.self, forKey: .lowThreshold) ?? d.lowThreshold))
        runsOutEarly = try c.decodeIfPresent(Bool.self, forKey: .runsOutEarly) ?? d.runsOutEarly
        reset = try c.decodeIfPresent(Bool.self, forKey: .reset) ?? d.reset
        lowBalance = try c.decodeIfPresent(Bool.self, forKey: .lowBalance) ?? d.lowBalance
        balanceThreshold = max(0, try c.decodeIfPresent(Double.self, forKey: .balanceThreshold) ?? d.balanceThreshold)
        mutedSources = try c.decodeIfPresent(Set<String>.self, forKey: .mutedSources) ?? []
    }
}

/// Turns successive healthy snapshots into one-time alerts.
/// Each window raises each kind at most once per cycle. The first reading of a window only sets
/// a baseline, and switched-off kinds are tracked silently, so enabling one never replays the past.
public struct QuotaAlertDetector: Codable, Sendable {
    public enum Kind: String, Codable, Sendable { case low, runsOutEarly, reset, lowBalance }
    public struct Event: Equatable, Sendable {
        public let kind: Kind
        public let sourceID: String
        public let meterID: String
        /// Localization key for the window, such as "Weekly".
        public let windowName: String
        /// Remaining percentage, or the balance itself.
        public let value: Double
        /// Projected exhaustion for `runsOutEarly`; next reset otherwise.
        public let date: Date?
        public let observedAt: Date
        public var identifier: String { "quota-\(kind.rawValue).\(sourceID).\(meterID).\(Int(observedAt.timeIntervalSince1970))" }
    }
    private struct Observation: Codable, Sendable {
        var updated: Date
        var value: Double
        var resetAt: Date?
        var raised: Set<Kind> = []
    }
    private var observations: [String: Observation] = [:]
    private static let retention: TimeInterval = 8 * 86_400
    /// A window must climb this far back above the threshold before it can alert again mid-cycle.
    private static let rearmMargin = 5.0
    public init() {}

    /// Whether the state has to be written again. The time of a reading changes with every refresh and may be a day behind.
    public func differs(from saved: Self) -> Bool {
        observations.count != saved.observations.count || observations.contains { key, new in
            guard let old = saved.observations[key] else { return true }
            return new.value != old.value || new.raised != old.raised || Date.moved(old.resetAt, new.resetAt) || new.updated.timeIntervalSince(old.updated) >= 86_400
        }
    }
    public mutating func consume(_ snapshot: QuotaSnapshot, settings: QuotaAlertSettings, now: Date = .now) -> [Event] {
        observations = observations.filter { now.timeIntervalSince($0.value.updated) <= Self.retention }
        var events: [Event] = []
        for provider in snapshot.providers {
            guard provider.health?.state == .healthy, !provider.isQuotaStale(at: now),
                  let updated = provider.successfulQuotaUpdate, updated <= now.addingTimeInterval(60) else { continue }
            let muted = settings.mutedSources.contains(provider.id)
            var found: [Event] = []
            for limit in provider.limits { found += observe(limit, of: provider, updated: updated, settings: settings, now: now) }
            if let balances = provider.balances {
                for balance in balances {
                    found += observe(balance, of: provider, updated: updated, settings: settings)
                }
            }
            if !muted { events += found.filter { settings.enables($0.kind) } }
        }
        return events
    }

    private mutating func observe(_ limit: LimitWindow, of provider: ProviderQuota, updated: Date,
                                  settings: QuotaAlertSettings, now: Date) -> [Event] {
        let key = provider.id + "|" + limit.id, old = observations[key]
        guard old == nil || updated > old!.updated else { return [] }
        let value = limit.remainingPercentage
        func event(_ kind: Kind, _ date: Date?) -> Event {
            Event(kind: kind, sourceID: provider.id, meterID: limit.id, windowName: limit.displayName, value: value, date: date, observedAt: updated)
        }
        var raised = old?.raised ?? [], events: [Event] = []
        // Services may restate an expired window once more; wait for evidence of a new one.
        // Also recognize early resets (e.g. Reset Credit or slight clock skew) when resetAt advances
        // and remaining quota jumps upward.
        let expired = old?.resetAt.map { updated >= $0 } ?? false
        let advanced = limit.resetAt.map { next in next > updated && next.timeIntervalSince(old?.resetAt ?? next) >= 600 } ?? false
        let earlyReset = !expired && advanced && value > (old?.value ?? 100)
        let renewed = earlyReset || (expired && (advanced || (limit.resetAt == nil && value > (old?.value ?? 100))))
        if renewed {
            raised = []
            // An untouched window that rolls over is not news, and neither is a reset long past
            // that only surfaces because the app was closed.
            let grace = max(3_600, (QuotaPace.window(for: limit) ?? 0) * 0.2)
            let withinGrace = earlyReset || updated.timeIntervalSince(old?.resetAt ?? updated) <= grace
            if let old, old.value < 100, withinGrace { events.append(event(.reset, limit.resetAt)) }
        } else if value >= settings.lowThreshold + Self.rearmMargin { raised.remove(.low) }

        if value < settings.lowThreshold, raised.insert(.low).inserted { events.append(event(.low, limit.resetAt)) }
        let window = QuotaPace.window(for: limit)
        if case .runsOut(let date) = QuotaPace.project(remaining: value, resetAt: limit.resetAt, window: window, at: updated),
           let reset = limit.resetAt, let window, value <= 80, reset.timeIntervalSince(date) >= window * 0.1 {
            // Running low already says as much.
            if raised.insert(.runsOutEarly).inserted, value >= settings.lowThreshold || !settings.low { events.append(event(.runsOutEarly, date)) }
        }
        // Keep the last real reset time while a service reports an expired or missing one.
        let keepsOld = !renewed && (limit.resetAt.map { $0 <= updated } ?? true)
        observations[key] = Observation(updated: updated, value: value, resetAt: keepsOld ? old?.resetAt : limit.resetAt, raised: raised)
        return old == nil ? [] : events
    }

    private mutating func observe(_ balance: BalanceAmount, of provider: ProviderQuota, updated: Date, settings: QuotaAlertSettings) -> [Event] {
        let meterID = "balance." + balance.currency, key = provider.id + "|" + meterID, old = observations[key]
        guard old == nil || updated > old!.updated else { return [] }
        let value = NSDecimalNumber(decimal: balance.total).doubleValue
        var raised = old?.raised ?? [], events: [Event] = []
        if value >= settings.balanceThreshold * 1.2 { raised.remove(.lowBalance) }
        if value < settings.balanceThreshold, raised.insert(.lowBalance).inserted {
            events.append(Event(kind: .lowBalance, sourceID: provider.id, meterID: meterID, windowName: "Balance", value: value, date: nil, observedAt: updated))
        }
        observations[key] = Observation(updated: updated, value: value, resetAt: nil, raised: raised)
        return old == nil ? [] : events
    }
}
extension Date {
    /// Services work out a reset anew with every answer, so it wavers by seconds.
    static func moved(_ old: Date?, _ new: Date?) -> Bool {
        guard let old, let new else { return (old == nil) != (new == nil) }
        return abs(new.timeIntervalSince(old)) >= 60
    }
}
private extension QuotaAlertSettings {
    func enables(_ kind: QuotaAlertDetector.Kind) -> Bool {
        switch kind {
        case .low: low
        case .runsOutEarly: runsOutEarly
        case .reset: reset
        case .lowBalance: lowBalance
        }
    }
}
