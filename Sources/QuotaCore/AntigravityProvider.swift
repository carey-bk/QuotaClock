import Foundation

/// Antigravity model quotas from the Antigravity app signed in on this Mac.
///
/// The bundled engine reads the running Antigravity language server first (local, no
/// network credentials leave the Mac) and falls back to the app's own stored login.
/// QuotaClock never stores Antigravity credentials, and only shortened account names reach snapshots.
public struct AntigravityProvider: ProductAdapter {
    public static let productID = "antigravity.local"
    public static let engineID = "antigravity"
    /// Days of local token logs that are read. Totals cover only these.
    static let costDays = 14
    public var descriptor: ProductDescriptor { ProviderCatalog.product(Self.productID) }
    /// Every read starts the Antigravity helper with all its plugins and MCP servers: a second of CPU time,
    /// 190 MB of memory and 10 MB of disk writes. Model quotas move in five-hour windows.
    public var minimumRefreshInterval: TimeInterval { 300 }
    private let transport: any ProviderEngineTransport
    private let cacheLocalTokens: Bool
    public init(transport: any ProviderEngineTransport = BundledProviderEngine()) {
        self.transport = transport
        self.cacheLocalTokens = transport is BundledProviderEngine
    }

    public func fetchProduct(at date: Date) async throws -> ProductQuota {
        // The engine names the signed-in account (from agy's log). Without it the reading keeps to the login read before.
        var product = try Self.parse(await transport.usage(provider: Self.engineID), at: date)
        if cacheLocalTokens {
            product.usage = await AntigravityLocalTokenCache.shared.usage(at: date, transport: transport)
        } else if let costData = try? await transport.cost(provider: Self.engineID, days: Self.costDays) {
            product.usage = try? Self.parseCost(costData, at: date)
        }
        return product
    }

    /// Parses local token totals emitted by `QuotaClockProviderEngine cost --provider antigravity --format json`.
    /// Daily history covers the last seven completed local calendar days through yesterday, matching Claude/Codex charts.
    public static func parseCost(_ data: Data, at now: Date = .now, calendar: Calendar = .current) throws -> UsageStatistics? {
        guard data.count <= 2_097_152,
              let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]], rows.count == 1,
              let row = rows.first, row["provider"] as? String == engineID else {
            throw ProviderFetchError.invalidResponse
        }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!

        func int64(_ raw: Any?) -> Int64? {
            guard let n = raw as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
                  n.doubleValue.isFinite, n.doubleValue >= 0, n.doubleValue <= Double(Int64.max) else { return nil }
            return n.int64Value
        }

        var dailyByKey: [String: Int64] = [:]
        var peak: Int64 = 0
        var sumDaily: Int64 = 0
        if let dailyRows = row["daily"] as? [[String: Any]] {
            for item in dailyRows {
                guard let key = item["date"] as? String,
                      let tokens = int64(item["totalTokens"]) else { continue }
                dailyByKey[key, default: 0] += tokens
                peak = max(peak, dailyByKey[key] ?? 0)
                let (next, overflow) = sumDaily.addingReportingOverflow(tokens)
                sumDaily = overflow ? Int64.max : next
            }
        }
        let totals = row["totals"] as? [String: Any]
        let total = int64(totals?["totalTokens"]) ?? int64(row["last30DaysTokens"]) ?? sumDaily
        guard total > 0 || !dailyByKey.isEmpty else { return nil }

        let today = gregorian.startOfDay(for: now)
        let history: [UsageDay] = (1...7).reversed().compactMap { offset in
            guard let rawDay = gregorian.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let day = gregorian.startOfDay(for: rawDay)
            let parts = gregorian.dateComponents([.year, .month, .day], from: day)
            guard let y = parts.year, let m = parts.month, let d = parts.day,
                  let utcDay = utc.date(from: DateComponents(year: y, month: m, day: d)) else { return nil }
            let key = String(format: "%04d-%02d-%02d", y, m, d)
            return UsageDay(date: utcDay, tokens: dailyByKey[key] ?? 0)
        }
        let hasHistory = history.contains { $0.tokens > 0 }
        let lastDay = history.last?.tokens
        return UsageStatistics(
            totalTokens: total,
            totalDays: costDays,
            peakDailyTokens: peak > 0 ? peak : nil,
            lastDailyTokens: hasHistory ? lastDay : nil,
            dailyHistory: hasHistory ? history : nil
        )
    }

    public static func parse(_ data: Data, at date: Date) throws -> ProductQuota {
        // Without a reachable language server the engine reports offline conversation
        // counts. Those are not quota; surface the provider as unavailable instead.
        if let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]], rows.count == 1,
           rows[0]["error"] == nil, rows[0]["source"] as? String == "offline" { throw ProviderFetchError.unavailable }
        var product = try ProviderEngineAdapter.parse(data, engineID: engineID, productID: productID,
                                                      providerID: "antigravity", displayName: "Antigravity", at: date)
        let summary = product.meters.filter { $0.id.hasPrefix(summaryPrefix) }
        if !summary.isEmpty {
            // Current engines repeat two of the four quota-summary windows as primary and
            // secondary. Keep each window once, and let the engine's primary choose the hero.
            let pooled = Set(["primary", "secondary"])
            let enginePrimary = product.meters.first { $0.id == "primary" }
            let others = product.meters.filter { !pooled.contains($0.id) && !$0.id.hasPrefix(summaryPrefix) }
            product.meters = summary.sorted { order($0.id) < order($1.id) } + others
            product.defaultMeterID = enginePrimary.flatMap { primary in
                summary.first { $0.value == primary.value && $0.windowDuration == primary.windowDuration && $0.resetAt == primary.resetAt }
            }?.id
        }
        product.meters = product.meters.map { meter in
            var meter = meter
            meter.displayName = displayName(meter.displayName, id: meter.id)
            meter.reliability = .communityVerified
            return meter
        }
        if let plan = product.planName { product.planName = planName(plan) }
        return try product.validated()
    }

    static let summaryPrefix = "extra.antigravity-quota-summary-"
    private static func order(_ id: String) -> Int {
        ["gemini-5h", "gemini-weekly", "3p-5h", "3p-weekly"].firstIndex { id == summaryPrefix + $0 } ?? 99
    }

    /// The engine titles its windows verbosely; cards need short, stable names.
    static func displayName(_ raw: String, id: String = "") -> String {
        switch id.replacingOccurrences(of: summaryPrefix, with: "") {
        case "gemini-5h": return "Gemini 5h"
        case "gemini-weekly": return "Gemini Weekly"
        case "3p-5h": return "Claude/GPT 5h"
        case "3p-weekly": return "Claude/GPT Weekly"
        default: break
        }
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "Gemini Models", "Gemini", "Primary": return "Gemini"
        case "Claude and GPT models", "Claude and GPT", "Claude / GPT", "Secondary": return "Claude/GPT"
        default: return raw
        }
    }

    /// Plan names arrive as tier identifiers on some builds ("g1-pro-tier"); keep readable names as-is.
    static func planName(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !value.contains("@") else { return nil }
        let lower = value.lowercased()
        if lower.contains("ultra") { return "Ultra" }
        if lower.contains("pro") { return "Pro" }
        if lower.contains("free") || lower.contains("standard") { return "Free" }
        return value.count <= 24 ? value : nil
    }
}

private actor AntigravityLocalTokenCache {
    static let shared = AntigravityLocalTokenCache()
    private var cached: UsageStatistics?
    private var cachedAt: Date?
    /// Only completed days and totals come from here. The days up to now are counted by `TokenActivityStore`.
    private let ttl: TimeInterval = 3_600

    func usage(at date: Date, transport: any ProviderEngineTransport) async -> UsageStatistics? {
        if let cachedAt, date.timeIntervalSince(cachedAt) >= 0, date.timeIntervalSince(cachedAt) < ttl,
           Calendar.current.isDate(date, inSameDayAs: cachedAt) {
            return cached
        }
        do {
            if let data = try await transport.cost(provider: AntigravityProvider.engineID, days: AntigravityProvider.costDays) {
                let parsed = try AntigravityProvider.parseCost(data, at: date)
                cached = parsed
                cachedAt = date
                return parsed
            }
        } catch {
            // Token stats are optional enrichment; keep last known value and never block quota reads.
            // Counting costs up to 15 seconds, so a failure is not repeated with every read either.
            cachedAt = date.addingTimeInterval(900 - ttl)
        }
        return cached
    }
}
