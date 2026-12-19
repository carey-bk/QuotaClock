import Foundation

public enum LocalTokenScope: String, Codable, Sendable {
    case claudeCLI, claudeDesktop
}
public enum LocalTokenStatus: String, Codable, Sendable {
    case available, noRecords, incomplete
}

/// Claude Code JSONL accounting, following CodexBar's cache-inclusive token and
/// message/request deduplication semantics. Only numeric usage metadata is retained.
/// This is machine-local Code history, never subscription-wide or ordinary chat usage.
public actor ClaudeLocalUsage {
    public static let shared = ClaudeLocalUsage()
    struct Row: Sendable {
        var key: String
        var session: String
        var date: Date
        var tokens: Int64
        var incomplete: Bool
        var sidechain: Bool
        var desktop: Bool
        var subagent: Bool
        var path: String
    }
    /// Logs are append-only JSONL. A file that only grew is read from the last complete line,
    /// guarded by the bytes just before that point, so multi-gigabyte histories stay cheap.
    private struct CachedFile {
        var size: Int
        var modified: Date
        var rows: [Row]
        var consumed: Int
        var lines: Int
        var fingerprint: Data
        var tailRows: [Row]
        var allRows: [Row] { rows + tailRows }
    }
    struct LineScan {
        var rows: [Row] = []
        var consumed = 0
        var lines = 0
        var tailRows: [Row] = []
    }
    private var files: [String: CachedFile] = [:]
    private var memo: [LocalTokenScope: UsageStatistics] = [:]
    private var memoDate: Date?
    private var memoHome: URL?
    private var memoZone: String?
    private enum ScanError: Error { case limit, malformed, unreadable }
    private static let skipped: Set<String> = ["node_modules", ".git", ".build", "build", "DerivedData", "outputs", "target", "worktrees"]

    public init() {}

    public func statistics(scope: LocalTokenScope, at date: Date, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                           calendar: Calendar = .current, force: Bool = false) -> UsageStatistics {
        if !force, memoHome == home, memoZone == calendar.timeZone.identifier, let previous = memoDate,
           date.timeIntervalSince(previous) >= 0, date.timeIntervalSince(previous) < 60,
           calendar.isDate(date, inSameDayAs: previous), let cached = memo[scope] { return cached }
        do {
            let rows = try scan(home: home)
            for source in [LocalTokenScope.claudeCLI, .claudeDesktop] {
                memo[source] = try Self.aggregate(rows: rows, scope: source, at: date, calendar: calendar)
            }
        } catch {
            // A bounded/failed scan must not masquerade as a complete zero or partial total.
            for source in [LocalTokenScope.claudeCLI, .claudeDesktop] {
                memo[source] = UsageStatistics(localScope: source, localStatus: .incomplete)
            }
        }
        memoDate = date; memoHome = home; memoZone = calendar.timeZone.identifier
        return memo[scope]!
    }

    private func scan(home: URL) throws -> [Row] {
        let fm = FileManager.default
        let start = ProcessInfo.processInfo.systemUptime
        var visited = 0
        func children(_ directory: URL) throws -> [URL] {
            guard fm.fileExists(atPath: directory.path) else { return [] }
            let values = try directory.resourceValues(forKeys: [.isSymbolicLinkKey])
            guard values.isSymbolicLink != true else { return [] }
            let entries = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey])
            visited += entries.count
            guard visited <= 20_000, ProcessInfo.processInfo.systemUptime - start < 8 else { throw ScanError.limit }
            return entries.sorted { $0.path < $1.path }
        }
        var roots: [(URL, Bool)] = [
            (home.appendingPathComponent(".claude/projects"), false),
            (home.appendingPathComponent(".config/claude/projects"), false)
        ]
        let desktop = home.appendingPathComponent("Library/Application Support/Claude")
        var queue = ["claude-code-sessions", "local-agent-mode-sessions"].map { (desktop.appendingPathComponent($0), 0) }
        var sessionIDs = Set<String>()
        var metadataBytes = 0
        func linkedSessions(_ object: Any, depth: Int = 0) {
            guard depth < 8 else { return }
            if let dict = object as? [String: Any] {
                if let id = dict["cliSessionId"] as? String, !id.isEmpty { sessionIDs.insert(id) }
                for value in dict.values { linkedSessions(value, depth: depth + 1) }
            } else if let array = object as? [Any] {
                for value in array { linkedSessions(value, depth: depth + 1) }
            }
        }
        while !queue.isEmpty {
            let (dir, depth) = queue.removeFirst()
            let embedded = dir.appendingPathComponent(".claude/projects")
            if fm.fileExists(atPath: embedded.path) { roots.append((embedded, true)) }
            for item in try children(dir) {
                let info = try item.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey])
                guard info.isSymbolicLink != true, !Self.skipped.contains(item.lastPathComponent) else { continue }
                if info.isDirectory == true {
                    if depth < 4, !item.lastPathComponent.hasPrefix(".") { queue.append((item, depth + 1)) }
                } else if item.pathExtension == "json" {
                    guard let size = info.fileSize, size <= 2_000_000 else { throw ScanError.limit }
                    metadataBytes += size
                    guard metadataBytes <= 16_000_000 else { throw ScanError.limit }
                    let data = try Data(contentsOf: item)
                    if let object = try? JSONSerialization.jsonObject(with: data) { linkedSessions(object) }
                    else { throw ScanError.malformed }
                }
            }
        }
        var pending = roots.map { ($0.0, $0.1, 0) }
        var found: [(URL, Bool)] = []
        var seen = Set<String>()
        while !pending.isEmpty {
            let (dir, isDesktop, depth) = pending.removeFirst()
            guard seen.insert(dir.standardizedFileURL.path).inserted else { continue }
            for item in try children(dir) {
                let info = try item.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                guard info.isSymbolicLink != true else { continue }
                if info.isDirectory == true {
                    guard !Self.skipped.contains(item.lastPathComponent) else { continue }
                    guard depth < 6 else { throw ScanError.limit }
                    pending.append((item, isDesktop, depth + 1))
                } else if item.pathExtension == "jsonl" { found.append((item, isDesktop)) }
            }
        }
        var output: [Row] = [], active = Set<String>()
        for (url, isDesktop) in found.sorted(by: { $0.0.path < $1.0.path }) {
            let info = try url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            guard let size = info.fileSize, let modified = info.contentModificationDate else { throw ScanError.limit }
            active.insert(url.path)
            let rows: [Row]
            if let cached = files[url.path], cached.size == size, cached.modified == modified { rows = cached.allRows }
            else {
                // Parsed files stay cached, so a scan cut short by the time budget resumes on the next refresh.
                let file = open(url.path, O_RDONLY | O_CLOEXEC)
                guard file >= 0 else { throw ScanError.unreadable }
                defer { close(file) }
                var log = LineScan()
                if let cached = files[url.path], size > cached.size, cached.consumed <= size,
                   Self.bytes(file, before: cached.consumed) == cached.fingerprint {
                    log = LineScan(rows: cached.rows, consumed: cached.consumed, lines: cached.lines)
                }
                try Self.read(file, into: &log, path: url.path, desktop: isDesktop, until: start + 12)
                let cached = CachedFile(size: size, modified: modified, rows: log.rows, consumed: log.consumed, lines: log.lines,
                                        fingerprint: Self.bytes(file, before: log.consumed), tailRows: log.tailRows)
                files[url.path] = cached
                rows = cached.allRows
            }
            let linked = isDesktop || sessionIDs.contains(url.deletingPathExtension().lastPathComponent) || url.pathComponents.contains(where: sessionIDs.contains)
            for var row in rows {
                row.desktop = linked || sessionIDs.contains(row.session)
                output.append(row)
            }
            guard output.count <= 1_000_000 else { throw ScanError.limit }
        }
        files = files.filter { active.contains($0.key) }
        return output
    }

    static func parse(_ data: Data, path: String, desktop: Bool) throws -> [Row] {
        var scan = LineScan()
        try data.withUnsafeBytes { bytes in
            try scanLines(bytes, into: &scan, path: path, desktop: desktop)
            scanTail(UnsafeRawBufferPointer(rebasing: bytes[scan.consumed...]), into: &scan, path: path, desktop: desktop)
        }
        return scan.rows + scan.tailRows
    }
    /// Reads on from `scan.consumed` to the end, one piece at a time: logs add up to gigabytes, and memory must not grow with them.
    static func read(_ file: Int32, into scan: inout LineScan, path: String, desktop: Bool, until deadline: TimeInterval, pieceSize: Int = 1 << 20) throws {
        var buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: pieceSize, alignment: 16)
        defer { buffer.deallocate() }
        var filled = 0
        while true {
            guard ProcessInfo.processInfo.systemUptime < deadline else { throw ScanError.limit }
            if filled == buffer.count {
                // A single line is longer than the piece.
                guard buffer.count < 1 << 28 else { throw ScanError.limit }
                let larger = UnsafeMutableRawBufferPointer.allocate(byteCount: buffer.count * 2, alignment: 16)
                larger.copyMemory(from: UnsafeRawBufferPointer(buffer))
                buffer.deallocate(); buffer = larger
            }
            let count = pread(file, buffer.baseAddress! + filled, buffer.count - filled, off_t(scan.consumed + filled))
            if count < 0 && errno == EINTR { continue }
            guard count >= 0 else { throw ScanError.unreadable }
            if count == 0 { break }
            filled += count
            let before = scan.consumed
            try scanLines(UnsafeRawBufferPointer(rebasing: buffer[0..<filled]), into: &scan, path: path, desktop: desktop)
            // The last line of a piece is usually cut. It moves to the front and is completed by the next piece.
            let done = scan.consumed - before
            filled -= done
            if done > 0, filled > 0 { memmove(buffer.baseAddress!, buffer.baseAddress! + done, filled) }
        }
        scanTail(UnsafeRawBufferPointer(rebasing: buffer[0..<filled]), into: &scan, path: path, desktop: desktop)
    }
    /// The last bytes before a position. They tell whether a longer file is still the same log.
    private static func bytes(_ file: Int32, before end: Int) -> Data {
        var found = Data(count: min(64, end))
        let count = found.withUnsafeMutableBytes { pread(file, $0.baseAddress, $0.count, off_t(end - $0.count)) }
        return count == found.count ? found : Data()
    }
    // ISO8601DateFormatter is thread-safe; building one per line dominated large scans.
    nonisolated(unsafe) private static let fractionalDates: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return formatter
    }()
    nonisolated(unsafe) private static let plainDates = ISO8601DateFormatter()
    private static let assistantMarker = Array(#""assistant""#.utf8)
    private static let usageMarker = Array(#""usage""#.utf8)
    private static func contains(_ line: UnsafeRawBufferPointer, _ marker: [UInt8]) -> Bool {
        marker.withUnsafeBytes { needle in
            memmem(line.baseAddress, line.count, needle.baseAddress, needle.count) != nil
        }
    }
    /// Reads the lines that end in `bytes`, which start at `scan.consumed`. Only lines that mention both an assistant
    /// turn and usage are decoded; tool output and prompts, most of a log's bytes, are skipped unparsed.
    private static func scanLines(_ bytes: UnsafeRawBufferPointer, into scan: inout LineScan, path: String, desktop: Bool) throws {
        var rest = bytes
        while let start = rest.baseAddress, let newline = memchr(start, 10, rest.count) {
            let length = UnsafeRawPointer(newline) - start
            if length > 0, var row = try row(UnsafeRawBufferPointer(rebasing: rest[0..<length]), index: scan.lines, path: path, desktop: desktop) {
                // Neighbours mostly belong to one session, whose name is then kept once.
                if let last = scan.rows.last, last.session == row.session { row.session = last.session }
                scan.rows.append(row)
            }
            scan.lines += 1; scan.consumed += length + 1
            rest = UnsafeRawBufferPointer(rebasing: rest[(length + 1)...])
        }
    }
    /// A trailing line without a newline is an in-flight append: its row is kept apart and read again later.
    private static func scanTail(_ line: UnsafeRawBufferPointer, into scan: inout LineScan, path: String, desktop: Bool) {
        scan.tailRows = line.isEmpty ? [] : [try? row(line, index: scan.lines, path: path, desktop: desktop)].compactMap { $0 }
    }
    private static func row(_ line: UnsafeRawBufferPointer, index: Int, path: String, desktop: Bool) throws -> Row? {
        guard line.first == UInt8(ascii: "{") else { throw ScanError.malformed }
        guard contains(line, assistantMarker), contains(line, usageMarker) else { return nil }
        // Decoding leaves temporary objects behind, several times the size of the line.
        return try autoreleasepool {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else {
                throw ScanError.malformed
            }
            guard object["type"] as? String == "assistant", let message = object["message"] as? [String: Any],
                  let usage = message["usage"] as? [String: Any],
                  let text = object["timestamp"] as? String, let date = fractionalDates.date(from: text) ?? plainDates.date(from: text) else { return nil }
            var total: Int64 = 0
            for key in ["input_tokens", "output_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"] {
                guard let value = usage[key] else { continue }
                guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite,
                      n.doubleValue >= 0, n.doubleValue.rounded() == n.doubleValue, n.doubleValue < Double(Int64.max) else { throw ScanError.malformed }
                let (sum, overflow) = total.addingReportingOverflow(n.int64Value)
                guard !overflow else { throw ScanError.limit }; total = sum
            }
            guard total > 0 else { return nil }
            let session = object["sessionId"] as? String ?? object["session_id"] as? String ?? URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
            let messageID = message["id"] as? String
            let requestID = object["requestId"] as? String
            let key: String
            if let messageID, !messageID.isEmpty { key = "m:\(messageID)|r:\(requestID ?? "session:" + session)" }
            else { key = "file:\(path):\(index)" }
            let incomplete = message["stop_reason"] is NSNull && (usage["input_tokens"] as? NSNumber)?.int64Value ?? 0 > 0 && (usage["output_tokens"] as? NSNumber)?.int64Value ?? 0 == 0 && usage["cache_read_input_tokens"] == nil && usage["cache_creation_input_tokens"] == nil
            return Row(key: key, session: session, date: date, tokens: total, incomplete: incomplete,
                       sidechain: object["isSidechain"] as? Bool ?? false, desktop: desktop,
                       subagent: path.contains("/subagents/"), path: path)
        }
    }

    static func aggregate(rows: [Row], scope: LocalTokenScope, at now: Date, calendar: Calendar) throws -> UsageStatistics {
        var winners: [String: Row] = [:]
        for row in rows where row.date <= now {
            if let old = winners[row.key] {
                // Prefer complete, parent copies; within one file use the final cumulative chunk.
                let replace: Bool
                if old.incomplete != row.incomplete { replace = !row.incomplete }
                else if old.sidechain != row.sidechain { replace = !row.sidechain }
                else if old.subagent != row.subagent { replace = !row.subagent }
                else { replace = old.path == row.path || row.path < old.path }
                var winner = replace ? row : old
                winner.desktop = old.desktop || row.desktop
                winners[row.key] = winner
            } else { winners[row.key] = row }
        }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        var daily: [Date: Int64] = [:], total: Int64 = 0
        for row in winners.values where !row.incomplete && row.desktop == (scope == .claudeDesktop) {
            let day = gregorian.startOfDay(for: row.date)
            let (sum, overflow) = total.addingReportingOverflow(row.tokens)
            let (daySum, dayOverflow) = (daily[day] ?? 0).addingReportingOverflow(row.tokens)
            guard !overflow, !dayOverflow else { throw ScanError.limit }
            total = sum; daily[day] = daySum
        }
        guard !daily.isEmpty else { return UsageStatistics(localScope: scope, localStatus: .noRecords) }
        let today = gregorian.startOfDay(for: now)
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
        // Last seven completed local calendar days, matching LAST DAY = yesterday.
        let history = (1...7).reversed().map { offset -> UsageDay in
            let rawDay = gregorian.date(byAdding: .day, value: -offset, to: today)!
            let day = gregorian.startOfDay(for: rawDay)
            let parts = gregorian.dateComponents([.year, .month, .day], from: day)
            return UsageDay(date: utc.date(from: parts)!, tokens: daily[day] ?? 0)
        }
        return UsageStatistics(totalTokens: total, peakDailyTokens: daily.values.max(), lastDailyTokens: history.last?.tokens,
                               dailyHistory: history, localScope: scope, localStatus: .available)
    }
}
