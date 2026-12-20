import CodexBarCore
import Foundation

struct ProviderPayload: Encodable {
    let provider: String
    let account: String?
    let cacheAccountKey: String?
    /// Transport-private metadata; never encoded in the usage contract.
    var dashboardAccount: DashboardUsageAccount?
    var dashboardAccountsIncomplete = false
    let version: String?
    let source: String
    let status: ProviderStatusPayload?
    let usage: UsageSnapshot?
    let rateWindowLabels: ProviderWindowLabelsPayload?
    let credits: CreditsSnapshot?
    let resetCredits: ProviderResetCreditsPayload?
    let antigravityPlanInfo: AntigravityPlanInfoSummary?
    let openaiDashboard: OpenAIDashboardSnapshot?
    let diagnostic: String?
    let error: ProviderErrorPayload?
    let pace: ProviderPacePayload?
    /// Seconds since the menu bar app fetched this usage; set only when `source` is `codexbar-app`.
    var ageSeconds: Int?

    private enum CodingKeys: String, CodingKey {
        case provider
        case account
        case version
        case source
        case status
        case usage
        case rateWindowLabels
        case credits
        case resetCredits
        case antigravityPlanInfo
        case openaiDashboard
        case diagnostic
        case error
        case pace
        case ageSeconds
    }

    init(
        provider: UsageProvider,
        account: String?,
        cacheAccountKey: String? = nil,
        version: String?,
        source: String,
        status: ProviderStatusPayload?,
        usage: UsageSnapshot?,
        credits: CreditsSnapshot?,
        antigravityPlanInfo: AntigravityPlanInfoSummary?,
        openaiDashboard: OpenAIDashboardSnapshot?,
        error: ProviderErrorPayload?,
        diagnostic: String? = nil,
        pace: ProviderPacePayload? = nil)
    {
        self.init(
            providerID: provider.rawValue,
            account: account,
            cacheAccountKey: cacheAccountKey,
            version: version,
            source: source,
            status: status,
            usage: usage,
            credits: credits,
            antigravityPlanInfo: antigravityPlanInfo,
            openaiDashboard: openaiDashboard,
            error: error,
            diagnostic: diagnostic,
            pace: pace)
    }

    init(
        providerID: String,
        account: String?,
        cacheAccountKey: String? = nil,
        version: String?,
        source: String,
        status: ProviderStatusPayload?,
        usage: UsageSnapshot?,
        credits: CreditsSnapshot?,
        antigravityPlanInfo: AntigravityPlanInfoSummary?,
        openaiDashboard: OpenAIDashboardSnapshot?,
        error: ProviderErrorPayload?,
        diagnostic: String? = nil,
        pace: ProviderPacePayload? = nil)
    {
        self.provider = providerID
        self.account = account
        self.cacheAccountKey = cacheAccountKey
        self.version = version
        self.source = source
        self.status = status
        self.usage = usage
        self.rateWindowLabels = Self.makeRateWindowLabels(providerID: providerID, usage: usage)
        self.credits = credits
        self.resetCredits = usage.flatMap { ProviderResetCreditsPayload(usage: $0) }
        self.antigravityPlanInfo = antigravityPlanInfo
        self.openaiDashboard = openaiDashboard
        self.diagnostic = diagnostic
        self.error = error
        self.pace = pace
    }

    private static func makeRateWindowLabels(
        providerID: String,
        usage: UsageSnapshot?) -> ProviderWindowLabelsPayload?
    {
        guard let usage, let provider = UsageProvider(rawValue: providerID),
              usage.primary != nil || usage.secondary != nil || usage.tertiary != nil else { return nil }
        let descriptor = ProviderDescriptorRegistry.descriptor(for: provider)
        let labels = descriptor.presentation.rateWindowLabels(metadata: descriptor.metadata, snapshot: usage)
        return ProviderWindowLabelsPayload(
            primary: usage.primary == nil ? nil : labels.primary,
            secondary: usage.secondary == nil ? nil : labels.secondary,
            tertiary: usage.tertiary == nil ? nil : labels.tertiary)
    }
}

struct ProviderResetCreditsPayload: Encodable {
    let available: Int
    let nextExpiresAt: Date?
    /// QuotaClock: the expiry of every unused reset, soonest first, and null for one that has none.
    let expirations: [Date?]

    init(expirations: [Date?]) {
        self.available = expirations.count
        self.nextExpiresAt = expirations.compactMap(\.self).first
        self.expirations = expirations
    }

    /// QuotaClock: the same block for every service that hands out resets, not only Codex.
    init?(usage: UsageSnapshot, now: Date = Date()) {
        if let codex = usage.codexResetCredits {
            self.init(expirations: codex.availableCredits(at: now).map(\.expiresAt))
        } else if let claude = usage.claudeResetCredits {
            self.init(expirations: claude.availableExpirations(at: now))
        } else if let grok = usage.grokResetCredits {
            self.init(expirations: grok.availableExpirations(at: now))
        } else {
            return nil
        }
    }
}

struct ProviderWindowLabelsPayload: Encodable, Equatable {
    let primary: String?
    let secondary: String?
    let tertiary: String?
}

struct ProviderPacePayload: Encodable {
    let primary: PacePayload?
    let secondary: PacePayload?
    let tertiary: PacePayload?
}

struct PacePayload: Encodable {
    let stage: String
    /// Rounded (used − expected); positive = deficit, negative = reserve.
    let deltaPercent: Double
    let expectedUsedPercent: Double
    let willLastToReset: Bool
    let etaSeconds: TimeInterval?
    /// Always absent in CLI output; kept for schema parity.
    let runOutProbability: Double?
    let summary: String
}

struct ProviderStatusPayload: Encodable {
    let indicator: ProviderStatusIndicator
    let description: String?
    let updatedAt: Date?
    let url: String

    var descriptionSuffix: String {
        guard let description, !description.isEmpty else { return "" }
        return " – \(description)"
    }
}

extension ProviderStatusIndicator {
    var cliLabel: String {
        switch self {
        case .none: "Operational"
        case .minor: "Partial outage"
        case .major: "Major outage"
        case .critical: "Critical issue"
        case .maintenance: "Maintenance"
        case .unknown: "Status unknown"
        }
    }
}
