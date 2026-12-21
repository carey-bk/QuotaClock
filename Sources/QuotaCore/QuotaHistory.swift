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
        func safeSeconds(_ date: Date) -> Int64 {
            let raw = date.timeIntervalSince1970
            guard raw.isFinite else { return 0 }
            let clamped = min(max(raw.rounded(), -62_135_596_800), 253_402_300_799)
            return Int64(clamped)
        }
        try c.encode(safeSeconds(at), forKey: .at)
        try c.encode((value * 100).rounded() / 100, forKey: .value)
        try c.encodeIfPresent(resetAt.map(safeSeconds), forKey: .resetAt)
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
    /// How many resets were left to use, whenever that number changed.
    public struct ResetCount: Codable, Equatable, Sendable {
        public let at: Date, count: Int
        private enum CodingKeys: String, CodingKey { case at = "t", count = "n" }
        init(at: Date, count: Int) { self.at = at; self.count = count }
        public init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            at = Date(timeIntervalSince1970: try values.decode(Double.self, forKey: .at)); count = try values.decode(Int.self, forKey: .count)
        }
        public func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(Int(at.timeIntervalSince1970), forKey: .at); try values.encode(count, forKey: .count)
        }
    }
    private(set) var resetCounts: [ResetCount]?
    /// When there was one reset less than before: used, or past its date.
    var resetsGone: [Date] { zip(resetCounts ?? [], (resetCounts ?? []).dropFirst()).compactMap { $1.count < $0.count ? $1.at : nil } }
    public init() {}
    public var firstRecorded: Date? { series.values.compactMap(\.first?.at).min() }
    mutating func append(_ point: QuotaHistoryPoint, to meter: String) { series[meter, default: []].append(point) }
    public func points(_ meterID: String, since start: Date = .distantPast) -> [QuotaHistoryPoint] {
        (series[meterID] ?? []).filter { $0.at >= start }
    }

    /// Returns whether anything was recorded.
    public mutating func record(_ product: ProductQuota, at now: Date) -> Bool {
        var changed = false
        let cutoff = now.addingTimeInterval(60)
        for meter in product.meters where [.percentageQuota, .absoluteQuota, .balance, .credits].contains(meter.kind) {
            let point = QuotaHistoryPoint(at: now, value: NSDecimalNumber(decimal: meter.value).doubleValue, resetAt: meter.resetAt)
            guard point.value.isFinite else { continue }
            var points = series[meter.id] ?? []
            // Fast path for monotonic timestamps; trim only when clock moved backwards.
            if let last = points.last, last.at > cutoff {
                points = points.filter { $0.at <= cutoff }
            }
            guard Self.isWorthRecording(point, after: points.last, percentage: meter.kind == .percentageQuota) else { continue }
            points.append(point)
            series[meter.id] = Self.compacted(points, now: now)
            changed = true
        }
        if let count = product.bankResetCount, count != resetCounts?.last?.count {
            resetCounts = (resetCounts ?? []).suffix(200) + [ResetCount(at: now, count: count)]; changed = true
        }
        if changed {
            let oldest = now.addingTimeInterval(-Self.retention)
            for key in series.keys {
                if let last = series[key]?.last, last.at < oldest { series.removeValue(forKey: key) }
            }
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
        // Binary search the first sample inside rawRetention so already-compacted hourly prefixes
        // are not repeatedly rebuilt on every append.
        var low = 0, high = points.count
        while low < high {
            let mid = (low + high) / 2
            if points[mid].at < rawStart { low = mid + 1 } else { high = mid }
        }
        let split = low // points[0..<split] are older than rawStart
        var startIndex = 0
        if first.at < oldest {
            var lo = 0, hi = split
            while lo < hi {
                let mid = (lo + hi) / 2
                if points[mid].at < oldest { lo = mid + 1 } else { hi = mid }
            }
            startIndex = lo
        }
        // Check if the tail of the old region needs hourly merging (new samples just crossed rawStart).
        var needsMerge = startIndex > 0
        if !needsMerge, split >= 2 {
            let lastOldHour = Int(points[split - 1].at.timeIntervalSince1970 / 3600)
            let prevOldHour = Int(points[split - 2].at.timeIntervalSince1970 / 3600)
            if lastOldHour == prevOldHour { needsMerge = true }
        }
        if !needsMerge { return points }
        var result: [QuotaHistoryPoint] = []
        result.reserveCapacity(points.count - startIndex)
        var lastHour: Int?
        for index in startIndex..<split {
            let point = points[index]
            let hour = Int(point.at.timeIntervalSince1970 / 3600)
            if hour == lastHour { result[result.count - 1] = point } else { result.append(point) }
            lastHour = hour
        }
        if split < points.count { result.append(contentsOf: points[split...]) }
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
            do {
                let attrs = try url.resourceValues(forKeys: [.fileSizeKey])
                guard (attrs.fileSize ?? 0) <= 16_777_216 else { throw SnapshotError.invalidData }
                let decoded = try JSONDecoder().decode(QuotaHistory.self, from: Data(contentsOf: url))
                guard decoded.version == 1 else { throw SnapshotError.unsupportedVersion(decoded.version) }
                value = decoded
            } catch {
                let backup = directory.appendingPathComponent("\(name).corrupt.\(Int(Date().timeIntervalSince1970))")
                try? FileManager.default.moveItem(at: url, to: backup)
                refreshLog.error("\(name, privacy: .public) history unreadable, backed up and starting over")
            }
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
    public func exists(_ productID: String, scope: String?) -> Bool {
        cache[Self.fileName(productID, scope: scope)] != nil ||
            FileManager.default.fileExists(atPath: directory.appendingPathComponent(Self.fileName(productID, scope: scope)).path)
    }
    /// Writes a whole history, as when one login's readings are sorted out of another's.
    public mutating func replace(_ productID: String, scope: String?, with value: QuotaHistory) {
        let name = Self.fileName(productID, scope: scope)
        do { try PrivateUsageFiles.write(value, to: directory.appendingPathComponent(name)); cache[name] = value }
        catch { refreshLog.error("\(name, privacy: .public) history not saved: \(String(describing: error), privacy: .public)") }
    }
    /// Removes one login's history.
    public mutating func remove(_ productID: String, scope: String?) {
        let name = Self.fileName(productID, scope: scope)
        cache[name] = nil
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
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
