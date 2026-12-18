import Foundation

/// The single rule for how urgent a quota looks, shared by every surface and by alerts.
public enum QuotaTone: Int, Codable, Comparable, Sendable {
    case unknown, normal, caution, critical

    public static let cautionBelow = 30.0
    public static let criticalBelow = 10.0

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// Critical below 10%, caution below 30%. The projected pace is worth a sentence, not a colour.
    public init(remaining: Double?) {
        guard let remaining, remaining.isFinite else { self = .unknown; return }
        if remaining < Self.criticalBelow { self = .critical }
        else if remaining < Self.cautionBelow { self = .caution }
        else { self = .normal }
    }
}
