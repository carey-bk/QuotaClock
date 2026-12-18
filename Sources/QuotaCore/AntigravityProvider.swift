import Foundation

/// Antigravity model quotas from the Antigravity app signed in on this Mac.
///
/// The bundled engine reads the running Antigravity language server first (local, no
/// network credentials leave the Mac) and falls back to the app's own stored login.
/// QuotaClock never stores Antigravity credentials, and only shortened account names reach snapshots.
public struct AntigravityProvider: ProductAdapter {
    public static let productID = "antigravity.local"
    public static let engineID = "antigravity"
    public var descriptor: ProductDescriptor { ProviderCatalog.product(Self.productID) }
    /// Model quotas move in five-hour windows; polling faster only wakes the language server.
    public var minimumRefreshInterval: TimeInterval { 120 }
    private let transport: any ProviderEngineTransport
    public init(transport: any ProviderEngineTransport = BundledProviderEngine()) { self.transport = transport }

    public func fetchProduct(at date: Date) async throws -> ProductQuota {
        try Self.parse(await transport.usage(provider: Self.engineID), at: date)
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
