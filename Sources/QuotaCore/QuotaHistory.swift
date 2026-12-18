import Foundation

/// One recorded reading. Only time, value and reset time are ever stored.
public struct QuotaHistoryPoint: Codable, Equatable, Sendable {
    public var at: Date
    public var value: Double
    public var resetAt: Date?
    public init(at: Date, value: Double, resetAt: Date? = nil) { self.at = at; self.value = value; self.resetAt = resetAt }
    private enum CodingKeys: String, CodingKey { case at = "t", value = "v", resetAt = "r" }
    // Whole seconds and two decimals keep months of samples small.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        at = Date(timeIntervalSince1970: try c.decode(Double.self, forKey: .at))
        value = try c.decode(Double.self, forKey: .value)
        resetAt = try c.decodeIfPresent(Double.self, forKey: .resetAt).map(Date.init(timeIntervalSince1970:))
        guard value.isFinite, at.timeIntervalSince1970.isFinite else { throw SnapshotError.invalidData }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Int(at.timeIntervalSince1970.rounded()), forKey: .at)
        try c.encode((value * 100).rounded() / 100, forKey: .value)
        try c.encodeIfPresent(resetAt.map { Int($0.timeIntervalSince1970.rounded()) }, forKey: .resetAt)
    }
}

/// A short, evenly spaced series for sparklines on display surfaces.
public struct QuotaTrend: Codable, Equatable, Sendable {
    public static let maximumPoints = 32
    public var meterID: String
    public var start: Date
    public var end: Date
    public var values: [Double]
    public init(meterID: String, start: Date, end: Date, values: [Double]) {
        self.meterID = meterID; self.start = start; self.end = end; self.values = values
    }
    var isValid: Bool { values.count <= Self.maximumPoints && values.allSatisfy(\.isFinite) && end > start }
}

/// All recorded windows of one product, keyed by meter ID.
public struct QuotaHistory: Codable, Equatable, Sendable {
    public static let rawRetention: TimeInterval = 8 * 86_400
    public static let retention: TimeInterval = 90 * 86_400
    /// Quiet periods still get a point, so a flat line means "unchanged", not "not running".
    public static let heartbeat: TimeInterval = 15 * 60
    public static let minimumChange = 0.5

    public var version = 1
    public private(set) var series: [String: [QuotaHistoryPoint]] = [:]
    public init() {}
    public var firstRecorded: Date? { series.values.compactMap(\.first?.at).min() }
    public func points(_ meterID: String, since start: Date = .distantPast) -> [QuotaHistoryPoint] {
        (series[meterID] ?? []).filter { $0.at >= start }
    }

    /// Returns whether anything was recorded.
    public mutating func record(_ product: ProductQuota, at now: Date) -> Bool {
        var changed = false
        for meter in product.meters where [.percentageQuota, .balance, .credits].contains(meter.kind) {
            let point = QuotaHistoryPoint(at: now, value: NSDecimalNumber(decimal: meter.value).doubleValue, resetAt: meter.resetAt)
            guard point.value.isFinite else { continue }
            // A clock that was briefly set ahead must not block every later sample.
            var points = (series[meter.id] ?? []).filter { $0.at <= now.addingTimeInterval(60) }
            guard Self.isWorthRecording(point, after: points.last, percentage: meter.kind == .percentageQuota) else { continue }
            points.append(point)
            series[meter.id] = Self.compacted(points, now: now)
            changed = true
        }
        return changed
    }
    static func isWorthRecording(_ point: QuotaHistoryPoint, after last: QuotaHistoryPoint?, percentage: Bool) -> Bool {
        guard let last else { return true }
        if point.at.timeIntervalSince(last.at) >= heartbeat { return true }
        if percentage ? abs(point.value - last.value) >= minimumChange : point.value != last.value { return true }
        // Several services restate the same reset a second or two apart on every poll.
        switch (last.resetAt, point.resetAt) {
        case (nil, nil): return false
        case let (a?, b?): return abs(a.timeIntervalSince(b)) >= 60
        default: return true
        }
    }
    static func compacted(_ points: [QuotaHistoryPoint], now: Date) -> [QuotaHistoryPoint] {
        let rawStart = now.addingTimeInterval(-rawRetention), oldest = now.addingTimeInterval(-retention)
        guard let first = points.first, first.at < rawStart else { return points }
        var result: [QuotaHistoryPoint] = []
        var lastHour: Int?
        for point in points where point.at >= oldest {
            guard point.at < rawStart else { result.append(point); continue }
            let hour = Int(point.at.timeIntervalSince1970 / 3600)
            // The last reading of each hour stands for it.
            if hour == lastHour { result[result.count - 1] = point } else { result.append(point) }
            lastHour = hour
        }
        return result
    }

    /// Short windows show a day so several cycles are visible; everything else shows a week.
    public func trend(_ meterID: String, window: TimeInterval?, at now: Date) -> QuotaTrend? {
        let span: TimeInterval = (window ?? .infinity) <= 86_400 ? 86_400 : 7 * 86_400
        let start = now.addingTimeInterval(-span), points = series[meterID] ?? []
        guard points.count >= 2 else { return nil }
        let step = span / Double(QuotaTrend.maximumPoints)
        var index = 0, current: Double?, values: [Double] = []
        for bucket in 1...QuotaTrend.maximumPoints {
            let edge = start.addingTimeInterval(step * Double(bucket))
            while index < points.count, points[index].at <= edge { current = points[index].value; index += 1 }
            if let current { values.append(current) }
        }
        guard values.count >= 2 else { return nil }
        return QuotaTrend(meterID: meterID, start: now.addingTimeInterval(-step * Double(values.count)), end: now, values: values)
    }
}

/// One private file per product and login. Owned by the refresh coordinator, which serializes access.
public struct QuotaHistoryStore: Sendable {
    public let directory: URL
    private var cache: [String: QuotaHistory] = [:]
    public init(directory: URL = Self.defaultDirectory) { self.directory = directory }
    public static var defaultDirectory: URL {
        PrivateUsageFiles.directory.deletingLastPathComponent().appendingPathComponent("History", isDirectory: true)
    }
    /// `scope` separates logins that share one product, so two accounts never join into one line.
    static func fileName(_ productID: String, scope: String?) -> String {
        safe(productID) + (scope.map { "@" + safe($0) } ?? "") + ".json"
    }
    private static func safe(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")) ?? "invalid"
    }
    public mutating func history(_ productID: String, scope: String? = nil) -> QuotaHistory {
        let name = Self.fileName(productID, scope: scope)
        if let cached = cache[name] { return cached }
        var value = QuotaHistory()
        let url = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) {
            do { value = try JSONDecoder().decode(QuotaHistory.self, from: Data(contentsOf: url)) }
            catch { refreshLog.error("\(name, privacy: .public) history unreadable, starting over: \(String(describing: error), privacy: .public)") }
        }
        cache[name] = value
        return value
    }
    public mutating func record(_ product: ProductQuota, scope: String? = nil, at now: Date) {
        var value = history(product.id, scope: scope)
        guard value.record(product, at: now) else { return }
        let name = Self.fileName(product.id, scope: scope)
        cache[name] = value
        do { try PrivateUsageFiles.write(value, to: directory.appendingPathComponent(name)) }
        catch { refreshLog.error("\(name, privacy: .public) history not saved: \(String(describing: error), privacy: .public)") }
    }
    /// Removes every login's history for the product.
    public mutating func remove(_ productID: String) {
        let base = Self.safe(productID)
        func matches(_ name: String) -> Bool { name == base + ".json" || (name.hasPrefix(base + "@") && name.hasSuffix(".json")) }
        cache = cache.filter { !matches($0.key) }
        for url in (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] where matches(url.lastPathComponent) {
            do { try FileManager.default.removeItem(at: url) }
            catch { refreshLog.error("\(url.lastPathComponent, privacy: .public) history not removed: \(String(describing: error), privacy: .public)") }
        }
    }
}
