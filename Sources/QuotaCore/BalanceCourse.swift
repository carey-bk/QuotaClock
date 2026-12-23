import Foundation

/// How a balance moved: what went out of it on each day and what was paid in.
/// Services tell what is left and not where it went, so this comes from the recorded readings alone.
public struct BalanceCourse: Equatable, Sendable {
    public struct Day: Equatable, Identifiable, Sendable {
        public let date: Date
        /// Nil where nothing was recorded, which is not the same as nothing spent.
        public let spent: Double?
        /// Part of it went out between two readings on different days and was divided by time.
        public let isEstimated: Bool
        public var id: Date { date }
    }
    public struct TopUp: Equatable, Identifiable, Sendable {
        public let at: Date, amount: Double, balance: Double
        public var id: Date { at }
    }
    /// As many days as readings are kept, ending with today.
    public let days: [Day]
    /// Latest first.
    public let topUps: [TopUp]
    public let recordedSince: Date?
    /// When the balance last went down.
    public let lastSpent: Date?
    private let now: Date

    public static let keptDays = Int(QuotaHistory.retention / 86_400)
    /// A smaller rise is a correction of what was charged before and no payment.
    static let smallestTopUp = 0.1
    private static let cent = 0.005

    public init(history: QuotaHistory, meterID: String, value: Double, readAt: Date, now: Date, calendar: Calendar = .current) {
        self.now = now
        // Readings are kept with two decimals, so the latest one is compared as such.
        let readings = history.points(meterID).filter { $0.at < readAt } + (readAt <= now ? [QuotaHistoryPoint(at: readAt, value: (value * 100).rounded() / 100)] : [])
        recordedSince = readings.first?.at
        var spent: [Date: Double] = [:], estimated: Set<Date> = [], paid: [TopUp] = [], last: Date?
        var day = readings.first.flatMap { calendar.dateInterval(of: .day, for: $0.at) }
        if let day { spent[day.start] = 0 }
        for (before, after) in zip(readings, readings.dropFirst()) {
            var out = before.value - after.value
            if out <= -Self.smallestTopUp { paid.append(TopUp(at: after.at, amount: -out, balance: after.value)); out = 0 }
            if out > Self.cent { last = after.at }
            let length = after.at.timeIntervalSince(before.at), far = length > QuotaChart.longestGap
            var from = before.at
            // Mostly both readings are of one day. What happened between two days is divided among them.
            while let current = day, current.end <= after.at {
                let share = length > 0 ? out * current.end.timeIntervalSince(from) / length : 0
                spent[current.start, default: 0] += share
                if far, abs(out) > Self.cent { estimated.insert(current.start) }
                from = current.end; day = calendar.dateInterval(of: .day, for: current.end)
            }
            if let current = day {
                spent[current.start, default: 0] += length > 0 ? out * after.at.timeIntervalSince(from) / length : out
                if far, from > before.at, abs(out) > Self.cent { estimated.insert(current.start) }
            }
        }
        let today = calendar.startOfDay(for: now)
        days = (0..<Self.keptDays).reversed().compactMap { ago in
            calendar.date(byAdding: .day, value: -ago, to: today).map { date in Day(date: date, spent: spent[date].map { max(0, $0) }, isEstimated: estimated.contains(date)) }
        }
        topUps = paid.reversed(); lastSpent = last
    }

    /// What went out over the last days, today included. Nil when none of them was recorded.
    public func spent(last count: Int) -> Double? {
        let known = days.suffix(count).compactMap(\.spent)
        return known.isEmpty ? nil : known.reduce(0, +)
    }
    /// The mean for each day of that time, or of what was recorded of it. Nil for less than two days, which say little.
    public func mean(last count: Int) -> Double? {
        guard let spent = spent(last: count), let start = days.suffix(count).first?.date, let recordedSince else { return nil }
        let length = now.timeIntervalSince(max(start, recordedSince)) / 86_400
        return length >= 2 ? spent / length : nil
    }
    /// For how many days a balance lasts when it goes on as during the last seven. Nil when nothing was spent then.
    public func lasts(_ value: Double) -> Double? { mean(last: 7).flatMap { $0 * 7 > Self.cent ? max(0, value) / $0 : nil } }
    public func topUps(last count: Int) -> [TopUp] { days.suffix(count).first.map { first in topUps.filter { $0.at >= first.date } } ?? [] }
}
