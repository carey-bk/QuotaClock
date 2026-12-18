import Foundation

/// The single rule for how urgent a quota looks, shared by every surface and by alerts.
public enum QuotaTone: Int, Codable, Comparable, Sendable {
    case unknown, normal, caution, critical

    public static let cautionBelow = 30.0
    public static let criticalBelow = 10.0

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// Critical below 10%. Caution below 30%, or when the current pace runs out before the reset.
    public init(remaining: Double?, pace: QuotaPace? = nil) {
        guard let remaining, remaining.isFinite else { self = .unknown; return }
        if remaining < Self.criticalBelow { self = .critical }
        else if remaining < Self.cautionBelow { self = .caution }
        else if case .runsOut = pace { self = .caution }
        else { self = .normal }
    }
}
