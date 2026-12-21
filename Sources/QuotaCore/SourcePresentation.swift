import Foundation

/// One quota window, ready to draw. Names stay as localization keys.
public struct QuotaWindowPresentation: Identifiable, Equatable, Sendable {
    public enum Span: Equatable, Sendable { case fiveHour, weekly, other }
    public let id: String
    public let name: String
    public let span: Span
    public let remaining: Double
    public let resetAt: Date?
    public let duration: TimeInterval?
    public let pace: QuotaPace?
    public let tone: QuotaTone
    /// Untouched: the service reports a full window that would begin only now, so its reset moves along
    /// with the clock and is no date to wait for.
    public let notStarted: Bool

    /// `readAt` is when the figures were read, which may be a while before `now`.
    public init(_ limit: LimitWindow, stale: Bool, now: Date, readAt: Date? = nil) {
        id = limit.id; name = limit.displayName
        remaining = min(100, max(0, limit.remainingPercentage)); resetAt = limit.resetAt
        duration = QuotaPace.window(for: limit)
        span = duration == 18_000 ? .fiveHour : duration == 604_800 ? .weekly : .other
        pace = stale ? nil : QuotaPace.project(remaining: limit.remainingPercentage, resetAt: limit.resetAt, window: duration, at: now)
        tone = QuotaTone(remaining: limit.remainingPercentage)
        if remaining >= 99.5, let resetAt, let duration { notStarted = resetAt.timeIntervalSince(readAt ?? now) > duration - 120 }
        else { notStarted = false }
    }
}

/// Everything a surface needs to describe one source, derived once from the snapshot.
/// Views choose layout and localize; they do not re-derive quota semantics.
public struct SourcePresentation: Identifiable, Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case live
        /// Last confirmed time, when there is one.
        case stale(Date?)
        case signInRequired(Date?)
        /// No figures at all; the key describes why.
        case empty(reason: String)
    }
    public let id: String
    public let familyID: String
    public let title: String
    public let nickname: String?
    /// Shortened sign-in name, when the service has one.
    public let accountLabel: String?
    /// The apps signed in with this account, as "Desktop · Code", when it stands for more than one login.
    public let logins: String?
    public let plan: String?
    /// Signed in on this Mac right now. Nil for sources without saved accounts.
    public let isCurrentLogin: Bool?
    /// A login of this Mac that is not signed in: shown as it was last read, never read itself.
    public let isRememberedLogin: Bool
    public let status: Status
    public let windows: [QuotaWindowPresentation]
    public let primaryWindowID: String?
    /// Formatted headline value: a percentage, a balance or a usage total.
    public let headline: String?
    /// Localization key describing `headline`.
    public let headlineLabel: String
    public let updatedAt: Date?
    /// Nil without any reset to use, whichever service it is.
    public let resets: UnusedResets?

    public init(_ provider: ProviderQuota, now: Date = Date()) {
        id = provider.id; familyID = provider.baseProviderID
        title = Self.title(provider)
        nickname = provider.nickname; accountLabel = provider.accountLabel; plan = provider.planName
        logins = provider.loginSources.flatMap { $0.count > 1 ? $0.joined(separator: " · ") : nil }
        isCurrentLogin = provider.account?.isCurrent ?? provider.isSignedIn
        isRememberedLogin = provider.products?.contains(where: \.isRememberedLogin) == true
        updatedAt = provider.successfulQuotaUpdate; resets = provider.unusedResets(at: now)
        let stale = provider.isQuotaStale(at: now)
        windows = provider.limits.map { QuotaWindowPresentation($0, stale: stale, now: now, readAt: provider.successfulQuotaUpdate) }
        let primary = Self.primaryLimit(provider)
        primaryWindowID = primary?.id
        headline = Self.headline(provider, primary: primary)
        headlineLabel = Self.headlineLabel(provider)
        if headline == nil {
            status = provider.health?.state == .authenticationRequired ? .signInRequired(nil) :
                .empty(reason: provider.health.map { $0.state == .healthy ? "No data yet" : $0.state.displayName } ?? "No data yet")
        } else if provider.health?.state == .authenticationRequired { status = .signInRequired(updatedAt) }
        else { status = stale ? .stale(updatedAt) : .live }
    }

    public var primary: QuotaWindowPresentation? { windows.first { $0.id == primaryWindowID } ?? windows.first }
    /// The two windows worth a compact row: a short and a long one from the headline's own pool.
    public var rowWindows: [QuotaWindowPresentation] {
        let pool = matrix.flatMap { matrix -> [QuotaWindowPresentation]? in
            guard let family = matrix.families.first(where: { family in matrix.windows.contains { matrix.item(family, $0)?.id == primary?.id } }) else { return nil }
            return matrix.windows.compactMap { matrix.item(family, $0) }
        } ?? windows
        let ordered = [pool.first { $0.span == .fiveHour }, pool.first { $0.span == .weekly }].compactMap { $0 }
        if ordered.count == 2 { return ordered }
        guard let primary else { return [] }
        return [primary] + pool.filter { $0.id != primary.id }.prefix(1)
    }
    /// `rowWindows` under fixed "5-hour" and "weekly" headings. Nil when neither fits, such as a monthly quota,
    /// which must not stand under a heading that names another period.
    public var rowColumns: (fiveHour: QuotaWindowPresentation?, weekly: QuotaWindowPresentation?)? {
        let fiveHour = rowWindows.first { $0.span == .fiveHour }, weekly = rowWindows.first { $0.span == .weekly }
        return fiveHour == nil && weekly == nil ? nil : (fiveHour, weekly)
    }
    /// What the overview lists: the headline's pool, then every other pool or extra window that has been used.
    public var pools: [QuotaPool] {
        guard !windows.isEmpty else { return [] }
        if let matrix, let headline = rowFamily {
            return ([headline] + matrix.families.filter { $0 != headline }).compactMap { family in
                let items = matrix.windows.compactMap { matrix.item(family, $0) }
                return family == headline || items.contains { $0.remaining < 99.5 } ? QuotaPool(name: family, windows: items) : nil
            }
        }
        let row = rowWindows
        return [QuotaPool(name: nil, windows: row)] + windows.filter { window in window.remaining < 99.5 && !row.contains { $0.id == window.id } }
            .map { QuotaPool(name: $0.name, windows: [$0]) }
    }
    /// The window that holds the source back: the lowest one in use.
    public var tightestWindow: QuotaWindowPresentation? {
        let ordered = rowWindows + windows.filter { window in !rowWindows.contains { $0.id == window.id } }
        return ordered.filter { !$0.notStarted }.min { $0.remaining < $1.remaining } ?? ordered.first
    }
    /// Model family of the headline pool, such as "Gemini".
    public var rowFamily: String? {
        guard let matrix else { return nil }
        return matrix.families.first { family in matrix.windows.contains { matrix.item(family, $0)?.id == primary?.id } }
    }
    public var matrix: QuotaMatrix<QuotaWindowPresentation>? { QuotaMatrix(windows) { $0.name } }
    /// The most urgent window decides how the whole source looks.
    public var tone: QuotaTone { windows.map(\.tone).max() ?? .unknown }
    public var isStale: Bool { if case .live = status { false } else { true } }
    /// Old enough to matter at a glance. One failed reading leaves figures that are minutes old as good as they were.
    public func isOutdated(at now: Date) -> Bool {
        guard isStale else { return false }
        if case .signInRequired = status { return true }
        return updatedAt.map { now.timeIntervalSince($0) >= ProviderRefreshCoordinator.freshnessThreshold } ?? true
    }
    /// Soonest moment a window is projected to run dry before it resets.
    public var runsOutAt: Date? {
        windows.compactMap { if case .runsOut(let date) = $0.pace { date } else { nil } }.min()
    }

    // MARK: Shared derivations

    public static func title(_ provider: ProviderQuota) -> String {
        provider.baseProviderID == "claude-code" ? "Claude" : provider.displayName
    }
    /// Claude always leads with its session window, whatever the source marked as primary.
    public static func primaryLimit(_ provider: ProviderQuota) -> LimitWindow? {
        provider.baseProviderID == "claude-code" ? provider.limits.first { $0.id == "five_hour" } : provider.primaryLimit
    }
    public static func headline(_ provider: ProviderQuota, primary: LimitWindow?) -> String? {
        if provider.baseProviderID == "claude-code" {
            return provider.limits.isEmpty ? nil : primary.map { QuotaFormat.percentage($0.remainingPercentage) } ?? "—"
        }
        if provider.products != nil { return provider.primaryMeter?.formattedValue }
        if let primary { return QuotaFormat.percentage(primary.remainingPercentage) }
        if let balance = provider.primaryBalance { return balance.formatted(balance.total) }
        return nil
    }
    public static func headlineLabel(_ provider: ProviderQuota) -> String {
        if provider.baseProviderID == "claude-code" { return "Session Remaining" }
        guard let meter = provider.primaryMeter else { return provider.primaryBalance == nil ? "Remaining" : "Balance" }
        return meter.kind == .usage || meter.kind == .spend ? meter.displayName : meter.label
    }
}

/// Windows that belong together, under fixed "5-hour" and "weekly" headings. Other periods keep their own names.
public struct QuotaPool: Identifiable, Equatable, Sendable {
    /// Model family or window name, a localization key. Nil for a source's only pool.
    public let name: String?
    public let fiveHour: QuotaWindowPresentation?
    public let weekly: QuotaWindowPresentation?
    public let others: [QuotaWindowPresentation]
    public var id: String { name ?? "" }
    init(name: String?, windows: [QuotaWindowPresentation]) {
        self.name = name
        fiveHour = windows.first { $0.span == .fiveHour }; weekly = windows.first { $0.span == .weekly }
        let placed = [fiveHour?.id, weekly?.id]
        others = windows.filter { !placed.contains($0.id) }
    }
}

/// A service with one or more connected accounts, in display order.
public struct SourceGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public var sources: [SourcePresentation]
    public static func grouping(_ sources: [SourcePresentation]) -> [SourceGroup] {
        sources.reduce(into: []) { groups, source in
            if let i = groups.firstIndex(where: { $0.id == source.familyID }) { groups[i].sources.append(source) }
            else { groups.append(SourceGroup(id: source.familyID, title: source.title, sources: [source])) }
        }
    }
}
