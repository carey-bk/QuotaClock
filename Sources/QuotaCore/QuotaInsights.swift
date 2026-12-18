import Foundation

/// Where a rolling window is heading at its current burn rate.
public enum QuotaPace: Equatable, Sendable {
    /// The current rate leaves quota at reset.
    case lastsUntilReset
    /// The current rate empties the window before it resets.
    case runsOut(Date)

    /// Linear projection from the share of the window already elapsed.
    /// Returns nil when the window is unknown or too young for a rate to mean anything.
    public static func project(remaining: Double, resetAt: Date?, window: TimeInterval?, at now: Date = Date()) -> QuotaPace? {
        guard let resetAt, let window, window > 0, resetAt > now, remaining.isFinite else { return nil }
        let left = resetAt.timeIntervalSince(now)
        let elapsed = window - left
        guard elapsed >= max(600, window * 0.05), left <= window else { return nil }
        let used = min(100, max(0, 100 - remaining))
        guard remaining > 0 else { return .runsOut(now) }
        guard used >= 1 else { return .lastsUntilReset }
        let exhaustion = now.addingTimeInterval(remaining / (used / elapsed))
        return exhaustion < resetAt.addingTimeInterval(-60) ? .runsOut(exhaustion) : .lastsUntilReset
    }

    /// Window length for well-known limit IDs when the source does not report one.
    public static func window(for limit: LimitWindow) -> TimeInterval? {
        if let duration = limit.windowDuration { return duration }
        let id = limit.id.lowercased(), name = limit.displayName.lowercased()
        if id == "five_hour" || id.hasSuffix("-5h") || name.hasSuffix(" 5h") || name == "5-hour" { return 18_000 }
        if id == "seven_day" || id == "week" || id.hasSuffix("-weekly") || name.hasSuffix("weekly") { return 604_800 }
        return nil
    }
}

/// Quotas named "<Family> <Window>", such as Antigravity's "Gemini 5h" and "Claude/GPT Weekly",
/// read best as a grid: one row per model family, one column per window.
public struct QuotaMatrix<Item> {
    public enum Window: String, CaseIterable, Sendable {
        case fiveHour = "5h", weekly = "Weekly"
    }
    public let families: [String]
    public let windows: [Window]
    private let cells: [String: Item]

    public init?(_ items: [Item], name: (Item) -> String) {
        var families: [String] = [], windows = Set<Window>(), cells: [String: Item] = [:]
        for item in items {
            let label = name(item)
            guard let window = Window.allCases.first(where: { label.hasSuffix(" " + $0.rawValue) }) else { return nil }
            let family = String(label.dropLast(window.rawValue.count + 1)).trimmingCharacters(in: .whitespaces)
            guard !family.isEmpty, cells[family + "|" + window.rawValue] == nil else { return nil }
            if !families.contains(family) { families.append(family) }
            windows.insert(window)
            cells[family + "|" + window.rawValue] = item
        }
        guard families.count >= 2, !windows.isEmpty else { return nil }
        self.families = families
        self.windows = Window.allCases.filter(windows.contains)
        self.cells = cells
    }
    public func item(_ family: String, _ window: Window) -> Item? { cells[family + "|" + window.rawValue] }
}
