import Foundation

/// Recorded readings of one quota window or balance, ready to plot.
public struct QuotaChart: Equatable, Sendable {
    public enum Range: CaseIterable, Sendable {
        case window, day, week, month
        public var span: TimeInterval? {
            switch self { case .window: nil; case .day: 86_400; case .week: 7 * 86_400; case .month: 30 * 86_400 }
        }
    }
    public struct Point: Equatable, Identifiable, Sendable {
        public let at: Date
        public let value: Double
        /// Points of one segment belong to one line. A reset or a stretch without records starts another.
        public let segment: Int
        public var id: Double { at.timeIntervalSince1970 }
        public init(at: Date, value: Double, segment: Int) { self.at = at; self.value = value; self.segment = segment }
    }
    public struct Projection: Equatable, Sendable {
        public let date: Date
        public let value: Double
        public let runsOut: Bool
    }
    /// Leads over a stretch without records, where nothing but time passed.
    public struct Bridge: Equatable, Sendable { public let from: Point, to: Point }
    public let domain: ClosedRange<Date>
    public let points: [Point]
    public let bridges: [Bridge]
    public let projection: Projection?
    public let recordedSince: Date?

    /// A rise of this many points within one series means a new window.
    static let resetJump = 5.0
    /// Readings arrive at least every 15 minutes while QuotaClock runs, and hourly ones are kept after 8 days.
    static let longestGap: TimeInterval = 2 * 3_600
    static let maximumPoints = 360

    public init(history: QuotaHistory, window: QuotaWindowPresentation, range: Range, readAt: Date, now: Date) {
        let start: Date, end: Date
        if let span = range.span { start = now.addingTimeInterval(-span); end = now }
        else {
            end = max(now, window.resetAt ?? now)
            start = end.addingTimeInterval(-(window.duration ?? 18_000))
        }
        self.init(history: history, meterID: window.id, current: window.remaining, readAt: readAt, domain: start...end, resets: true,
                  projection: range == .window ? Self.projection(window, now: now) : nil)
    }
    /// Balances have no window, so there is nothing to project and a rise is simply a top-up.
    public init(history: QuotaHistory, balance meterID: String, value: Double, range: Range, readAt: Date, now: Date) {
        self.init(history: history, meterID: meterID, current: value, readAt: readAt,
                  domain: now.addingTimeInterval(-(range.span ?? 7 * 86_400))...now, resets: false, projection: nil)
    }
    /// One turn over the whole time it was to last, so that turns that ended early can be compared with others.
    public init(_ cycle: QuotaCycle, of window: QuotaWindowPresentation, now: Date) {
        domain = cycle.began...max(cycle.resetAt, cycle.began.addingTimeInterval(1))
        projection = cycle.isRunning ? Self.projection(window, now: now) : nil
        recordedSince = cycle.points.first?.at
        var segment = 0, result: [Point] = []
        for point in cycle.points {
            if let last = result.last, point.at.timeIntervalSince(last.at) > Self.longestGap { segment += 1 }
            result.append(Point(at: point.at, value: point.remaining, segment: segment))
        }
        points = Self.thinned(result, domain: domain)
        // It was full when it began, even where nobody looked.
        let opening = points.first.flatMap { first in cycle.beginsFull && first.at > cycle.start ? [Bridge(from: Point(at: cycle.start, value: 100, segment: -1), to: first)] : nil }
        bridges = (opening ?? []) + Self.bridges(points)
    }
    private static func bridges(_ points: [Point]) -> [Bridge] { zip(points, points.dropFirst()).filter { $0.segment != $1.segment }.map(Bridge.init) }
    private init(history: QuotaHistory, meterID: String, current: Double, readAt: Date, domain: ClosedRange<Date>, resets: Bool, projection: Projection?) {
        self.domain = domain; self.projection = projection
        recordedSince = history.points(meterID).first?.at
        var recorded = history.points(meterID, since: domain.lowerBound).filter { $0.at <= domain.upperBound && $0.at < readAt }
        if domain.contains(readAt) { recorded.append(QuotaHistoryPoint(at: readAt, value: current)) }
        var segment = 0, result: [Point] = []
        for point in recorded {
            if let last = result.last, (resets && point.value > last.value + Self.resetJump) || point.at.timeIntervalSince(last.at) > Self.longestGap { segment += 1 }
            result.append(Point(at: point.at, value: point.value, segment: segment))
        }
        points = Self.thinned(result, domain: domain)
        // A quota may have been reset meanwhile, a balance only moved on.
        bridges = resets ? [] : Self.bridges(points)
    }
    /// The last reading of each slice of time, plus both ends of every segment.
    private static func thinned(_ points: [Point], domain: ClosedRange<Date>) -> [Point] {
        guard points.count > maximumPoints else { return points }
        let slice = domain.upperBound.timeIntervalSince(domain.lowerBound) / Double(maximumPoints)
        func index(_ point: Point) -> Int { Int(point.at.timeIntervalSince(domain.lowerBound) / slice) }
        return points.indices.filter { i in
            let edge = i == 0 || i == points.count - 1 || points[i].segment != points[i - 1].segment || points[i].segment != points[i + 1].segment
            return edge || index(points[i]) != index(points[i + 1])
        }.map { points[$0] }
    }
    static func projection(_ window: QuotaWindowPresentation, now: Date) -> Projection? {
        guard let pace = window.pace, let reset = window.resetAt, window.remaining > 0 else { return nil }
        if case .runsOut(let date) = pace { return Projection(date: date, value: 0, runsOut: true) }
        guard let duration = window.duration else { return nil }
        let left = reset.timeIntervalSince(now), elapsed = duration - left
        guard elapsed > 0 else { return nil }
        return Projection(date: reset, value: max(0, window.remaining - (100 - window.remaining) / elapsed * left), runsOut: false)
    }
    /// The recorded point closest in time, for the pointer.
    public func nearest(to date: Date) -> Point? { points.min { abs($0.at.timeIntervalSince(date)) < abs($1.at.timeIntervalSince(date)) } }
}
