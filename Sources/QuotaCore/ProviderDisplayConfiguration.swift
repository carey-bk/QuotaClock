import Foundation

/// One provider queue feeds every automatic display. Legacy per-surface pins
/// remain decodable, but are ignored once this configuration is present.
public struct ProviderDisplayConfiguration: Codable, Equatable, Sendable {
    /// A service, which follows its signed-in account, or the source ID of one saved account.
    public var heroProviderID: String?
    public var autoHero: Bool
    public var menuLimit: Int
    /// Kept for older versions, which showed two or three cards.
    public var saverLimit: Int
    public var effectiveMenuLimit: Int { min(8, max(1, menuLimit)) }
    /// The featured card and the rows beside it.
    public static let saverSources = 1 + AmbientLayoutEngine.maximumRows
    public init(autoHero: Bool = true, menuLimit: Int = 3, saverLimit: Int = 3, heroProviderID: String? = nil) {
        self.heroProviderID = heroProviderID
        self.autoHero = autoHero; self.menuLimit = menuLimit; self.saverLimit = saverLimit
    }
    private enum CodingKeys: String, CodingKey { case autoHero, menuLimit, saverLimit, heroProviderID }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(autoHero: try c.decodeIfPresent(Bool.self, forKey: .autoHero) ?? true,
                  menuLimit: try c.decodeIfPresent(Int.self, forKey: .menuLimit) ?? 3,
                  saverLimit: try c.decodeIfPresent(Int.self, forKey: .saverLimit) ?? 3,
                  heroProviderID: try c.decodeIfPresent(String.self, forKey: .heroProviderID))
    }
}

public extension QuotaSnapshot {
    var providersInConnectionOrder: [ProviderQuota] {
        let ids = platformPreferences?.connectionOrder ?? []
        let known = Dictionary(uniqueKeysWithValues: providers.map { ($0.id, $0) })
        var seen = Set<String>()
        return (ids + providers.map(\.id)).compactMap { id in
            guard seen.insert(id).inserted else { return nil }
            return known[id]
        }
    }
    /// Stay on one saved account when it was chosen; otherwise follow the logged-in account
    /// within the chosen provider family. Never substitute another saved account when the
    /// current login is unavailable.
    var automaticDisplayHero: ProviderQuota? {
        let ordered = providersInConnectionOrder
        let selected = platformPreferences?.providerDisplay?.heroProviderID
        if let pinned = ordered.first(where: { $0.id == selected && $0.account != nil }) { return pinned }
        // A removed account leaves its service featured.
        let service = selected.map { DisplaySourceID.provider(of: $0) }
        let family = ordered.first(where: { $0.baseProviderID == service })?.baseProviderID ?? ordered.first?.baseProviderID
        let candidates = ordered.filter { $0.baseProviderID == family }
        guard let first = candidates.first else { return nil }
        if let current = candidates.first(where: { $0.account?.isCurrent == true }) { return current }
        // Only Codex has one login that all its saved accounts are measured against. A saved Claude Code account
        // is no login of Claude Desktop's, so the first of the family is featured.
        if !candidates.contains(where: { $0.account != nil }) || family != "codex" { return first }
        var missing = ProviderQuota(id: first.baseProviderID, displayName: first.displayName, planName: nil, limits: [], lastUpdated: generatedAt)
        missing.health = .init(state: .unavailable, reason: "Current account unavailable")
        return missing
    }
    /// What the overview widget lists: the featured source first, without those kept out of widgets.
    var overviewProviders: [ProviderQuota] {
        guard platformPreferences?.providerDisplay != nil else { return forSurface(.widget).providers }
        return providersInDisplayOrder.filter { (platformPreferences?.preference($0.id) ?? .init()).availableInWidgets }
    }
    var providersInDisplayOrder: [ProviderQuota] {
        let ordered = providersInConnectionOrder
        guard platformPreferences?.providerDisplay?.autoHero == true,
              let chosen = automaticDisplayHero else { return ordered }
        return [chosen] + ordered.filter { $0.id != chosen.id }
    }

}

public extension MeterKind {
    var drivesAutoHero: Bool {
        switch self {
        case .percentageQuota, .absoluteQuota, .balance, .credits: true
        case .usage, .spend: false
        }
    }
}
