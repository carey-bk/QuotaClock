import Foundation
import os

private let activityLog = Logger(subsystem: "com.quotaclock", category: "activity")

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
    /// Service → the day when its logs were last counted a whole year back.
    private var yearCounted: [String: String]?
    static let keptDays = 400

    public init() {}

    // MARK: Recording

    /// Logs get cleaned up, and long ones are read in several passes. A day therefore only ever becomes more complete.
    public mutating func recordLogs(_ service: String, _ days: [String: [String: Int64]]) {
        for (day, models) in days where Self.isDay(day) {
            let total = Self.sum(models.values)
            if total > 0, total >= Self.sum(logs[day]?[service]?.values) { logs[day, default: [:]][service] = models }
        }
    }
    /// Going back a year takes seconds, so it happens once a week and not at every start of the app.
    func needsYear(_ service: String, now: Date, calendar: Calendar) -> Bool {
        guard let last = yearCounted?[service] else { return true }
        return !Self.days(7, now: now, calendar: calendar).contains { $0.key == last }
    }
    mutating func countedYear(_ service: String, now: Date, calendar: Calendar) {
        yearCounted = (yearCounted ?? [:]).merging([service: Self.key(now, calendar)]) { $1 }
    }
    public mutating func recordReport(_ service: String, source: String, _ days: [UsageDay]) {
        for day in days where day.tokens > 0 { reports[service, default: [:]][source, default: [:]][Self.key(day.date, Self.utc)] = day.tokens }
    }
    /// Forgets a removed account, and the logs of a service that has no account left.
    public mutating func remove(source: String, service: String, isLast: Bool) {
        reports[service]?[source] = nil
        guard isLast else { return }
        reports[service] = nil; yearCounted?[service] = nil
        for day in logs.keys { logs[day]?[service] = nil }
        logs = logs.filter { !$0.value.isEmpty }
    }
    mutating func trim(now: Date, calendar: Calendar) {
        guard let first = calendar.date(byAdding: .day, value: -Self.keptDays, to: now).map({ Self.key($0, calendar) }) else { return }
        logs = logs.filter { $0.key >= first }
        reports = reports.mapValues { $0.mapValues { $0.filter { $0.key >= first } } }
    }

    // MARK: Reading

    public func tokens(_ service: String, on day: String) -> Int64 {
        max(Self.sum(logs[day]?[service]?.values), Self.sum((reports[service] ?? [:]).values.compactMap { $0[day] }))
    }
    /// The last days up to and including today. Services by total, largest first, all covering the same days.
    public func services(last count: Int, of services: [(id: String, title: String)], now: Date, calendar: Calendar = .current) -> [ServiceTokens] {
        let days = Self.days(count, now: now, calendar: calendar)
        return services.map { service in
            ServiceTokens(id: service.id, title: service.title, days: days.map { .init(date: $0.date, tokens: tokens(service.id, on: $0.key)) })
        }.filter { $0.total > 0 }.sorted { $0.total == $1.total ? $0.id < $1.id : $0.total > $1.total }
    }
    /// One source's own days. Logs do not tell accounts apart, so a source that shares its service counts only its own report.
    public func days(last count: Int, of source: String, in service: String, shared: Bool, now: Date, calendar: Calendar = .current) -> [ServiceTokens.Day] {
        Self.days(count, now: now, calendar: calendar).map { day in
            .init(date: day.date, tokens: shared ? reports[service]?[source]?[day.key] ?? 0 : tokens(service, on: day.key))
        }
    }
    public func totals(last count: Int, of services: [String], now: Date, calendar: Calendar = .current) -> [ServiceTokens.Day] {
        Self.days(count, now: now, calendar: calendar).map { day in .init(date: day.date, tokens: Self.sum(services.map { tokens($0, on: day.key) })) }
    }
    /// Models by tokens on this Mac, largest first. One model counts once, whichever app or effort level used it.
    public func models(last count: Int, of services: [String], now: Date, calendar: Calendar = .current) -> [ModelTokens] {
        var found: [String: Int64] = [:]
        for day in Self.days(count, now: now, calendar: calendar) {
            for service in services {
                for (name, tokens) in logs[day.key]?[service] ?? [:] where !name.isEmpty && tokens > 0 {
                    found[ModelTokens.name(name), default: 0] = Self.sum([found[ModelTokens.name(name)] ?? 0, tokens])
                }
            }
        }
        return found.map { ModelTokens(name: $0.key, tokens: $0.value) }.sorted { $0.tokens == $1.tokens ? $0.name < $1.name : $0.tokens > $1.tokens }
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
        dated(sources[provider.id] ?? (provider.account == nil || sources.isEmpty ? services[provider.baseProviderID] : nil) ?? [], last: count, now: now, calendar: calendar)
    }
    /// Services by total, largest first, all covering the same days.
    public func services(_ shown: [(id: String, title: String)], last count: Int = 7, now: Date, calendar: Calendar = .current) -> [ServiceTokens] {
        shown.map { ServiceTokens(id: $0.id, title: $0.title, days: dated(services[$0.id] ?? [], last: count, now: now, calendar: calendar)) }
            .filter { $0.total > 0 }.sorted { $0.total == $1.total ? $0.id < $1.id : $0.total > $1.total }
    }
    /// Days up to today, even when midnight passed since the figures were written.
    private func dated(_ values: [Int64], last count: Int, now: Date, calendar: Calendar) -> [ServiceTokens.Day] {
        let days = TokenActivity.days(count, now: now, calendar: calendar)
        guard !values.isEmpty else { return [] }
        // Counted from the written day, not found by it: it may lie before the first day shown.
        let written = TokenActivity.days(62, now: now, calendar: calendar).map(\.key).lastIndex(of: end).map { 61 - $0 }
        return days.enumerated().map { index, day in
            let place = written.map { values.count - 1 - (days.count - 1 - index) + $0 } ?? -1
            return .init(date: day.date, tokens: values.indices.contains(place) ? values[place] : 0)
        }
    }
}

public struct ModelTokens: Identifiable, Equatable, Sendable {
    public let name: String
    public let tokens: Int64
    public var id: String { name }

    /// Drops what does not change the model: a path in front, a release date and the effort level behind.
    static func name(_ raw: String) -> String {
        var name = raw.split(separator: "/").last.map(String.init)?.lowercased() ?? raw
        while let end = name.lastIndex(of: "-") {
            let suffix = name[name.index(after: end)...]
            guard ["minimal", "low", "medium", "high", "xhigh", "tiered"].contains(suffix) || suffix.count == 8 && suffix.hasPrefix("20") && suffix.allSatisfy(\.isNumber) else { break }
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

/// The past weeks as columns of seven days, like a wall calendar turned on its side.
public struct ActivityGrid: Equatable, Sendable {
    public struct Cell: Equatable, Sendable {
        public let date: Date
        public let tokens: Int64
        /// 0 without use, then 1 to 4 by the amount, compared with the busiest days.
        public let level: Int
    }
    public struct Month: Equatable, Sendable { public let week: Int, date: Date }
    /// Nil stands for a day still to come.
    public let weeks: [[Cell?]]
    /// Where a month's name fits without touching the next one.
    public let months: [Month]

    /// `days` end with today and have no gaps.
    public init(_ days: [ServiceTokens.Day], weeks count: Int, calendar: Calendar = .current) {
        guard let today = days.last, count > 0 else { weeks = []; months = []; return }
        let place = (calendar.component(.weekday, from: today.date) - calendar.firstWeekday + 7) % 7
        let shown = Array(days.suffix((count - 1) * 7 + place + 1))
        let used = shown.map(\.tokens).filter { $0 > 0 }.sorted()
        // A few extraordinary days must not make all others look idle.
        let busy = used.isEmpty ? 1 : Double(used[Int(0.95 * Double(used.count - 1))])
        func level(_ tokens: Int64) -> Int {
            guard tokens > 0 else { return 0 }
            return 1 + [0.12, 0.35, 0.68].filter { Double(tokens) / busy >= $0 }.count
        }
        // The first column is cut short when records are younger than the grid.
        let cells: [Cell?] = Array(repeating: nil, count: max(0, (count - 1) * 7 + place + 1 - shown.count))
            + shown.map { Cell(date: $0.date, tokens: $0.tokens, level: level($0.tokens)) } + Array(repeating: nil, count: 6 - place)
        weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        var starts: [Month] = []
        for (index, week) in weeks.enumerated() {
            guard let first = week.compactMap({ $0 }).first(where: { calendar.component(.day, from: $0.date) == 1 }) ?? (index == 0 ? week.compactMap { $0 }.first : nil) else { continue }
            if let last = starts.last, index - last.week < 3 { starts.removeLast() }
            if index <= weeks.count - 2 || starts.isEmpty { starts.append(Month(week: index, date: first.date)) }
        }
        months = starts
    }
}

/// Reads the daily token totals that the bundled engine counts from local logs.
public enum TokenLogs {
    /// Services with logs on this Mac and the names the engine knows them by.
    public static let engineIDs = ["claude-code": "claude", "codex": "codex", "antigravity": "antigravity"]

    /// Day → model → tokens.
    static func parse(_ data: Data, engineID: String) throws -> [String: [String: Int64]] {
        guard let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]], rows.count == 1,
              rows[0]["provider"] as? String == engineID, let daily = rows[0]["daily"] as? [[String: Any]] else { throw ProviderFetchError.invalidResponse }
        func count(_ raw: Any?) -> Int64? {
            guard let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite,
                  number.doubleValue >= 0, number.doubleValue < Double(Int64.max) else { return nil }
            return number.int64Value
        }
        var days: [String: [String: Int64]] = [:]
        for row in daily {
            guard let day = row["date"] as? String, let total = count(row["totalTokens"]) else { continue }
            var models: [String: Int64] = [:]
            for model in row["modelBreakdowns"] as? [[String: Any]] ?? [] {
                guard let name = model["modelName"] as? String, name.count <= 120, let tokens = count(model["totalTokens"]) else { continue }
                models[name] = TokenActivity.sum([models[name] ?? 0, tokens])
            }
            let rest = total - TokenActivity.sum(models.values)
            if rest > 0 { models["", default: 0] += rest }
            days[day] = models
        }
        return days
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

    public init(url: URL = TokenActivityStore.defaultURL, transport: any ProviderEngineTransport = BundledProviderEngine(), calendar: Calendar = .current) {
        self.url = url; self.transport = transport; self.calendar = calendar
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
        for service in services.sorted() {
            guard let engineID = TokenLogs.engineIDs[service], !reading.contains(service), now.timeIntervalSince(readAt[service] ?? .distantPast) >= age else { continue }
            reading.insert(service)
            do {
                let year = current().needsYear(service, now: now, calendar: calendar)
                if let data = try await transport.cost(provider: engineID, days: year ? 365 : 8) {
                    let days = try TokenLogs.parse(data, engineID: engineID)
                    _ = change(now) { $0.recordLogs(service, days); if year { $0.countedYear(service, now: now, calendar: calendar) } }
                    readAt[service] = now
                }
            } catch { activityLog.error("\(service, privacy: .public) token logs not read: \(String(describing: type(of: error)), privacy: .public)") }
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
