import Foundation

public enum RefreshPreference: String, Codable, CaseIterable, Sendable {
    case thirtySeconds, automaticOneMinute, twoMinutes, fiveMinutes
    /// The shortest time between two reads.
    public var interval: TimeInterval {
        switch self { case .thirtySeconds: 30; case .automaticOneMinute: 60; case .twoMinutes: 120; case .fiveMinutes: 300 }
    }
    public var title: String {
        switch self { case .thirtySeconds: "30 seconds"; case .automaticOneMinute: "Automatic"; case .twoMinutes: "2 minutes"; case .fiveMinutes: "5 minutes" }
    }
    /// The longest time between two reads while the displays are on. Figures count as old after 15 minutes.
    public func longestInterval(minimum: TimeInterval) -> TimeInterval {
        self == .automaticOneMinute ? max(300, minimum * 2) : max(interval, minimum)
    }
    /// When a source is read again.
    ///
    /// "Automatic" reads often only while the figures move. It then waits a fifth of the time they have stood still,
    /// because an account that was idle for half an hour hardly changes within the next minute, but it never waits out
    /// a reset. The other choices keep their pace. Nobody sees any figures while the displays sleep.
    public func nextRefresh(after attempt: Date?, minimum: TimeInterval, retryAfter: Date?, unchangedSince changed: Date? = nil,
                            nextReset: Date? = nil, displaysAsleep: Bool = false) -> Date {
        let earliest = retryAfter ?? .distantPast, shortest = max(interval, minimum)
        guard let attempt else { return earliest }
        var wait = shortest
        if self == .automaticOneMinute, let changed {
            wait = min(longestInterval(minimum: minimum), max(shortest, attempt.timeIntervalSince(changed) / 5))
            if let nextReset, nextReset > attempt { wait = min(wait, max(shortest, nextReset.timeIntervalSince(attempt) + 5)) }
        }
        if displaysAsleep { wait = max(wait, 840) }
        return max(attempt.addingTimeInterval(wait), earliest)
    }
}
