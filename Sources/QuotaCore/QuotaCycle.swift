import Foundation

/// One turn of a quota window: from its start, over what was left along the way, to its reset.
public struct QuotaCycle: Equatable, Identifiable, Sendable {
    public struct Point: Equatable, Sendable {
        public let at: Date, remaining: Double
        public init(at: Date, remaining: Double) { self.at = at; self.remaining = remaining }
    }
    public enum Ending: Equatable, Sendable {
        case running
        /// At its own time.
        case reset
        /// Before its time, because the service filled the quota up again.
        case early
        /// The readings went on with another window that had been under way, as after signing in to another account.
        case cut
    }
    public let start: Date
    /// When its window really began. Earlier than `start` where the readings only joined it, as after signing in to another account.
    public let began: Date
    /// When it was to reset, as reported last.
    public let resetAt: Date
    /// When it ended, or when it is going to.
    public let end: Date
    public let ending: Ending
    public let points: [Point]
    /// Whether it was full at `start`. It was not when the readings only joined a window under way.
    public let beginsFull: Bool
    /// A reset was gone at the moment this turn ended early.
    public internal(set) var usedReset = false
    /// The first and the last reset time reported. They move by minutes until a service settles on one.
    let resets: ClosedRange<Date>

    public var id: Date { start }
    public var isRunning: Bool { ending == .running }
    public var remaining: Double { points.last?.remaining ?? 100 }
    /// What is known of `date`: nil before the first reading and outside of this turn.
    public func remaining(at date: Date) -> Double? {
        guard date >= start, date <= end, let first = points.first, date >= first.at else { return nil }
        guard let next = points.firstIndex(where: { $0.at > date }) else { return points.last?.remaining }
        let before = points[next - 1], after = points[next]
        return before.remaining + (after.remaining - before.remaining) * date.timeIntervalSince(before.at) / after.at.timeIntervalSince(before.at)
    }

    /// Reset times this far apart belong to one turn. Before the first use a service moves them along with the clock.
    static let sameReset: TimeInterval = 3_600
    /// Services round their times, and readings come minutes apart.
    static let slack: TimeInterval = 600

    private struct Run {
        var resets: ClosedRange<Date>, resetAt: Date, points: [Point]
        /// The first reading after this run that does not belong to it, and when the window it tells of began. Nil for an untouched one.
        var follower: (at: Date, start: Date?)?
        var isUsed: Bool { points.contains { $0.remaining < 99.5 } }
    }

    /// The turns told by the readings of one window, oldest first. An untouched window is no turn: it only begins with its first use.
    public static func all(_ readings: [QuotaHistoryPoint], duration: TimeInterval, now: Date) -> [QuotaCycle] {
        guard duration > 0 else { return [] }
        var runs: [Run] = []
        for reading in readings where reading.at <= now.addingTimeInterval(60) {
            let point = Point(at: reading.at, remaining: min(100, max(0, reading.value)))
            guard let reset = reading.resetAt else {
                // Some services name no reset for an untouched window.
                if point.remaining < 99.5 { if runs.last?.follower == nil, !runs.isEmpty { runs[runs.count - 1].points.append(point) } }
                else if !runs.isEmpty, runs[runs.count - 1].follower == nil { runs[runs.count - 1].follower = (reading.at, nil) }
                continue
            }
            // Two accounts may happen to reset within the hour. What is left never rises within one turn, so a rise tells them apart.
            if let last = runs.last, case let moved = abs(reset.timeIntervalSince(last.resetAt)), moved <= sameReset,
               moved <= 300 || point.remaining <= (last.points.last?.remaining ?? 100) + 5 {
                runs[runs.count - 1].points.append(point); runs[runs.count - 1].resetAt = reset; runs[runs.count - 1].follower = nil
                runs[runs.count - 1].resets = min(last.resets.lowerBound, reset)...max(last.resets.upperBound, reset)
                continue
            }
            let idle = point.remaining >= 99.5 && reset.timeIntervalSince(reading.at) > duration - 120
            if !runs.isEmpty, runs[runs.count - 1].follower == nil { runs[runs.count - 1].follower = (reading.at, idle ? nil : reset.addingTimeInterval(-duration)) }
            if !idle { runs.append(Run(resets: reset...reset, resetAt: reset, points: [point])) }
        }
        // A reading that was minutes old when it arrived makes an untouched window look as if it had begun.
        runs = runs.enumerated().filter { $0.element.isUsed || ($0.offset == runs.count - 1 && $0.element.follower == nil) }.map(\.element)

        var cycles: [QuotaCycle] = []
        for run in runs {
            let nominal = run.resetAt.addingTimeInterval(-duration), before = cycles.last?.end
            let start = max(nominal, before ?? nominal), last = run.points.last?.at ?? start
            var end = run.resetAt, ending: Ending = run.resetAt > now ? .running : .reset
            if let follower = run.follower {
                let next = follower.start ?? follower.at
                ending = .reset
                if next >= last.addingTimeInterval(-slack) {
                    if min(next, follower.at) < run.resetAt.addingTimeInterval(-slack) { end = max(last, min(next, follower.at)); ending = .early }
                } else if follower.at < run.resetAt.addingTimeInterval(-slack) { end = follower.at; ending = .cut }
            }
            let beginsFull = before.map { nominal >= $0.addingTimeInterval(-slack) } ?? true
            // The start moves along with the reset time, at times past the first reading.
            var points = run.points.filter { $0.at >= start.addingTimeInterval(-sameReset) && $0.at <= end.addingTimeInterval(slack) }
                .map { Point(at: max(start, min(end, $0.at)), remaining: $0.remaining) }
            if points.isEmpty, let last = run.points.last { points = [Point(at: max(start, min(end, last.at)), remaining: last.remaining)] }
            // Readings that began within the first hour leave nothing open about the beginning.
            if beginsFull, let first = points.first, first.at > start, first.at.timeIntervalSince(start) <= 3_600 { points.insert(Point(at: start, remaining: 100), at: 0) }
            guard end > start else { continue }
            cycles.append(QuotaCycle(start: start, began: min(start, nominal), resetAt: run.resetAt, end: end, ending: ending, points: points, beginsFull: beginsFull, resets: run.resets))
        }
        return cycles
    }

    /// Why a turn ended before its time.
    public enum Cause: Equatable, Sendable {
        /// One of the account's resets was used.
        case reset
        /// Other accounts of the service were reset at the same moment.
        case everyone
        /// The other accounts went on as before.
        case alone
    }
    /// What can be told about it from the turns of the other accounts of the same service. Nil where nothing can.
    public func cause(among others: [[QuotaCycle]]) -> Cause? {
        guard ending == .early else { return nil }
        if usedReset { return .reset }
        // Accounts are read one after another, and at night only now and then.
        if others.contains(where: { $0.contains { $0.ending == .early && abs($0.end.timeIntervalSince(end)) <= Self.sameMoment } }) { return .everyone }
        return others.contains { $0.contains { $0.start < end.addingTimeInterval(-Self.sameMoment) && $0.end > end.addingTimeInterval(Self.sameMoment) } } ? .alone : nil
    }
    static let sameMoment: TimeInterval = 1_800

    /// Percentage points that went since `date`, over every turn that reaches into that time.
    public static func used(_ cycles: [QuotaCycle], since date: Date) -> Double {
        cycles.filter { $0.end > date }.reduce(0) { sum, cycle in
            let first = cycle.points.first?.remaining ?? 100
            let before = cycle.start >= date ? (cycle.beginsFull ? 100 : first) : cycle.remaining(at: date) ?? first
            return sum + max(0, before - cycle.remaining)
        }
    }
}
