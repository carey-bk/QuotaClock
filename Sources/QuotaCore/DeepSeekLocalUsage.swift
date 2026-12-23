import Foundation
import CoreFoundation

/// DSH's local daily ledger, not account-wide billing. No prompts or credentials are read.
public enum DeepSeekLocalUsage {
    public static func meters(data: Data, at date: Date, calendar: Calendar = .current) throws -> [Meter] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              root["version"] as? Int == 1, let days = root["days"] as? [String: Any] else { throw ProviderFetchError.invalidResponse }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1)
        guard let providers = days[day] as? [String: Any],
              let models = providers["deepseek-official"] as? [String: [String: Any]], !models.isEmpty else { return [] }
        var tokens: Decimal = 0, spend: Decimal = 0
        var priced = true
        for (model, row) in models {
            func number(_ key: String) throws -> Decimal {
                guard let n = row[key] as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
                      n.doubleValue.isFinite, n.doubleValue >= 0 else { throw ProviderFetchError.invalidResponse }
                guard let value = Decimal(string: n.stringValue, locale: Locale(identifier: "en_US_POSIX")) else { throw ProviderFetchError.invalidResponse }
                return value
            }
            // DSH input excludes cache; reasoning is already included in output.
            for key in ["inputTokens", "outputTokens", "cacheReadTokens", "cacheWriteTokens"] {
                let n = try number(key)
                guard NSDecimalNumber(decimal: n).doubleValue.rounded() == NSDecimalNumber(decimal: n).doubleValue else { throw ProviderFetchError.invalidResponse }
                tokens += n
            }
            if Self.priced.contains(model) {
                spend += try number("cost")
            } else { priced = false }
        }
        guard tokens <= Decimal(Int64.max) else { throw ProviderFetchError.invalidResponse }
        let end = gregorian.date(byAdding: .day, value: 1, to: gregorian.startOfDay(for: date)) ?? date.addingTimeInterval(86_400)
        var result = [Meter(id: "local.today.tokens", displayName: "Usage Today · DSH", kind: .usage,
            value: tokens, unit: "tokens", resetAt: end, primaryEligible: false, updatedAt: date, reliability: .communityVerified)]
        if priced { result.append(Meter(id: "local.today.cny", displayName: "Estimated CNY · DSH", kind: .spend,
            value: spend, currency: "CNY", resetAt: end, primaryEligible: false, updatedAt: date, reliability: .communityVerified)) }
        return result
    }
    public static func read(at date: Date) -> [Meter] { ledger().flatMap { try? meters(data: $0, at: date) } ?? [] }
    public static let ledgerURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".dsh/dsh-usage/usage-ledger.json")
    static func ledger(_ url: URL = ledgerURL) -> Data? {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 10_000_000 else { return nil }
        return try? Data(contentsOf: url)
    }

    /// Every day of the ledger, not just the current one: tokens of each model and what came from the cache.
    /// Its amounts are yuan and stay out of the scan, whose costs are dollars. A day that cannot be read is left out.
    static func scan(_ data: Data) throws -> TokenLogScan {
        var scan = TokenLogScan()
        for (day, models) in try days(data) {
            var tokens: [String: Int64] = [:], cached: Int64 = 0
            for (model, row) in models {
                guard let counts = counts(row) else { tokens = [:]; break }
                tokens[model] = TokenActivity.sum(counts.values); cached = TokenActivity.sum([cached, counts["cacheReadTokens"] ?? 0])
            }
            if TokenActivity.sum(tokens.values) > 0 { scan.days[day] = tokens; scan.cacheReads[day] = cached }
        }
        return scan
    }
    /// What the ledger puts down in yuan since a day, such as "2026-09-20". Nil as soon as one of its models has no price that can be trusted.
    static func spent(_ data: Data, since first: String) throws -> Double? {
        let rows = try days(data).filter { $0.key >= first }.values.flatMap { $0 }
        let costs = rows.compactMap { priced.contains($0.key) ? ($0.value["cost"] as? NSNumber)?.doubleValue : nil }
        return !costs.isEmpty && costs.count == rows.count && costs.allSatisfy { $0.isFinite && $0 >= 0 } ? costs.reduce(0, +) : nil
    }
    public static func spent(last count: Int, now: Date) -> Double? {
        guard let first = TokenActivity.days(count, now: now, calendar: .current).first?.key else { return nil }
        return ledger().flatMap { try? spent($0, since: first) }
    }
    private static func days(_ data: Data) throws -> [String: [String: [String: Any]]] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              root["version"] as? Int == 1, let days = root["days"] as? [String: Any] else { throw ProviderFetchError.invalidResponse }
        return days.compactMapValues { ($0 as? [String: Any])?["deepseek-official"] as? [String: [String: Any]] }
    }
    private static func counts(_ row: [String: Any]) -> [String: Int64]? {
        var found: [String: Int64] = [:]
        // The ledger's input excludes the cache; reasoning is part of the output.
        for key in ["inputTokens", "outputTokens", "cacheReadTokens", "cacheWriteTokens"] {
            guard let number = row[key] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), let count = Int64(exactly: number.doubleValue), count >= 0 else { return nil }
            found[key] = count
        }
        return found
    }
    /// The ledger's prices for Pro are outdated.
    private static let priced: Set = ["deepseek-flash", "deepseek-v4-flash", "deepseek-v4-flash-vision-exp"]
}

public struct DeepSeekProductAdapter: ProductAdapter {
    public let descriptor = ProviderCatalog.product("deepseek.api")
    private let balance: DeepSeekProviderAdapter
    public init(credential: @escaping @Sendable () -> String?) { balance = DeepSeekProviderAdapter(credential: credential) }
    public func fetchProduct(at date: Date) async throws -> ProductQuota {
        var product = ProductMigration.product(try await balance.fetchQuota(at: date), descriptor: descriptor)
        product.meters += DeepSeekLocalUsage.read(at: date)
        return product
    }
}
