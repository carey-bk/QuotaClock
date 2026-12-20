import Foundation

/// Pure presentation of the same selected Product/Meter used by the menu card.
public struct MenuBarIndicator: Equatable, Sendable {
    public let text: String
    public let fraction: Double?
    public let providerName: String
    public let providerID: String?
    public let isStale: Bool
    public let tone: QuotaTone
    public init(snapshot: QuotaSnapshot?, now: Date = Date()) {
        let provider = Self.provider(snapshot)
        providerID = provider?.baseProviderID
        providerName = provider?.sourceTitle ?? "QuotaClock"
        isStale = provider?.isQuotaStale(at: now) ?? false
        guard let meter = provider?.primaryMeter else { text = "—"; fraction = nil; tone = .unknown; return }
        if meter.kind == .percentageQuota {
            let value = NSDecimalNumber(decimal: meter.value).doubleValue
            fraction = min(1, max(0, value / 100))
            text = QuotaFormat.percentage(value)
            tone = provider.flatMap { SourcePresentation($0, now: now).windows.first { $0.id == meter.id }?.tone } ?? QuotaTone(remaining: value)
        } else { text = meter.formattedValue; fraction = nil; tone = .unknown }
    }
    static func provider(_ snapshot: QuotaSnapshot?) -> ProviderQuota? {
        let visible = snapshot?.forSurface(.menuBar)
        return snapshot?.platformPreferences?.providerDisplay != nil || snapshot?.platformPreferences?.surfaces != nil ? visible?.providers.first :
            (visible?.hero ?? visible?.providers.first { $0.displayPreference?.heroEligible ?? true })
    }
}

/// The same source in two lines: the 5-hour quota with its countdown, and the weekly quota as a bar.
public struct MenuBarDetails: Equatable, Sendable {
    /// The 5-hour percentage. The weekly one, or a balance, where a service has no 5-hour quota.
    public let value: String
    /// Hours and minutes until that quota resets, as narrow as can be: "3:41", or "1d22h" from a day on. Nil when nothing is counting down.
    public let countdown: String?
    public let resetAt: Date?
    /// Weekly quota left, from 0 to 1.
    public let weekly: Double?
    /// When the countdown shows its next minute.
    public let changesAt: Date?
    public init(snapshot: QuotaSnapshot?, now: Date = Date()) {
        let columns = MenuBarIndicator.provider(snapshot).flatMap { SourcePresentation($0, now: now).rowColumns }
        weekly = columns?.weekly.map { $0.remaining / 100 }
        guard let window = columns?.fiveHour ?? columns?.weekly else {
            value = MenuBarIndicator(snapshot: snapshot, now: now).text; countdown = nil; resetAt = nil; changesAt = nil; return
        }
        value = QuotaFormat.percentage(window.remaining)
        if let reset = window.resetAt, !window.notStarted, reset > now {
            let minutes = Int((reset.timeIntervalSince(now) / 60).rounded(.up))
            countdown = minutes < 1440 ? String(format: "%d:%02d", minutes / 60, minutes % 60) : QuotaFormat.countdown(to: reset, now: now).replacingOccurrences(of: " ", with: "")
            resetAt = reset
            let left = reset.timeIntervalSince(now).truncatingRemainder(dividingBy: 60)
            changesAt = now.addingTimeInterval(left > 0 ? left : 60)
        } else { countdown = nil; resetAt = nil; changesAt = nil }
    }
    /// The next minute is no change of its own.
    public static func == (a: Self, b: Self) -> Bool { a.value == b.value && a.countdown == b.countdown && a.weekly == b.weekly }
}
