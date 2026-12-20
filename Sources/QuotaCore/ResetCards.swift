import Foundation

/// One unused reset that a service handed out and that fills a quota up before its time. Codex calls them rate limit
/// reset credits, Claude limit resets. No service is named here: whichever adapter fills `resetCards` has them shown.
public struct ResetCard: Codable, Equatable, Sendable {
    /// Nil when it does not expire.
    public var expiresAt: Date?
    public init(expiresAt: Date? = nil) { self.expiresAt = expiresAt }
}

/// The resets a source can still use. There is no value for a source without any, so nothing gets drawn for it.
public struct UnusedResets: Equatable, Sendable {
    /// More than anyone is handed out. A longer list is a misread answer.
    public static let most = 100
    /// The soonest to expire first, then those without an end.
    public let cards: [ResetCard]
    /// Counted by the service without a word on when they expire.
    public let undated: Int
    public var count: Int { cards.count + undated }

    /// `count` is what the service counted, `cards` what it told about each one. Either may be missing.
    public init?(count: Int?, cards: [ResetCard]?, soonest: Date? = nil, now: Date) {
        let told = cards ?? soonest.map { [ResetCard(expiresAt: $0)] } ?? []
        let valid = told.filter { $0.expiresAt.map { $0 > now } ?? true }.sorted { ($0.expiresAt ?? .distantFuture) < ($1.expiresAt ?? .distantFuture) }
        self.cards = Array(valid.prefix(max(0, count ?? valid.count)))
        // Whatever expired since the reading was part of the count.
        undated = max(0, (count ?? told.count) - told.count)
        if self.count == 0 { return nil }
    }
}
public extension ProviderQuota {
    func unusedResets(at now: Date) -> UnusedResets? { UnusedResets(count: bankResetCount, cards: resetCards, soonest: bankResetExpiresAt, now: now) }
}
