import Foundation

/// When widgets are drawn, and for which moments ahead. A widget cannot tick: every countdown it will show is drawn beforehand
/// as a picture of its own, in every appearance the system may need. That makes one reload the most expensive thing the app
/// causes, so it asks for few pictures and does not ask again for each point of a quota.
public enum WidgetPace {
    /// Every minute until the next reload is due while the app runs, then further apart for the time without it.
    public static let minutesAhead = Array(0...10) + [15, 20, 30, 45, 60, 90, 120]
    /// Shortest time between two reloads for figures that merely move.
    public static let interval: TimeInterval = 180
    /// Without any change a reload is due after this long, so that nothing looks old.
    public static let longest: TimeInterval = 600
    /// Several sources are read one after another. This leaves time for the others.
    static let gathering: TimeInterval = 10, soon: TimeInterval = 1.5

    /// When to reload after a change. `urgent` is one that is seen at a glance, such as a source that came or went.
    public static func due(after last: Date, now: Date, urgent: Bool) -> Date {
        urgent ? now.addingTimeInterval(soon) : max(now.addingTimeInterval(gathering), last.addingTimeInterval(interval))
    }
}

/// What widgets show of a snapshot, without the reading times that change with every refresh.
public struct WidgetFigures: Equatable, Sendable {
    /// Which sources there are and how they stand.
    let state: [String]
    /// What moves all the time while an account is used.
    let figures: [String]

    public init(_ snapshot: QuotaSnapshot, now: Date = Date()) {
        var state = [snapshot.hero?.id ?? "", snapshot.overviewProviders.map(\.id).joined(separator: "|")], figures: [String] = []
        for provider in snapshot.forSurface(.widget).providers {
            let source = SourcePresentation(provider, now: now)
            state.append(([source.id, source.nickname ?? "", source.plan ?? "", String(source.headline == nil), String(source.isOutdated(at: now)), String(provider.bankResetCount ?? -1)]
                + source.windows.map { "\($0.id) \($0.tone)" }).joined(separator: "|"))
            figures.append(([source.headline ?? ""] + source.windows.map {
                "\(Int($0.remaining.rounded())) \($0.notStarted ? 0 : Int((($0.resetAt?.timeIntervalSince1970 ?? 0) / 120).rounded()))"
            }).joined(separator: "|"))
        }
        if let tokens = snapshot.tokens {
            figures += [tokens.end] + tokens.services.merging(tokens.sources) { $1 }.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }
        }
        self.state = state; self.figures = figures
    }
    /// Whether the change from `old` to this one should not wait.
    public func isUrgent(since old: WidgetFigures?) -> Bool { old?.state != state }
}
