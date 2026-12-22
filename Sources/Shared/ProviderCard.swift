import SwiftUI
import QuotaCore

enum ProviderCardDensity { case compact, medium, full, menuHero, ambientHero, ambientRail }
enum CardComposition { case compact, medium, full }

/// One content family shared by Widget, Menu Bar and Screen Saver. Surfaces supply only frame and scale.
struct ProviderCard: View {
    let provider: ProviderQuota?
    let density: ProviderCardDensity
    var drawsPanel = true
    var panelReadabilityShade: Double = 0
    var saverPanel = false
    var language: AppLanguage = .english
    var layoutScale: CGFloat = 1
    var usesSystemTint = false
    @Environment(\.colorScheme) var scheme
    var ink: Color { usesSystemTint ? .primary : ProviderCardTokens.ink }
    var muted: Color { usesSystemTint ? .primary.opacity(0.72) : ProviderCardTokens.muted }
    var rule: Color { usesSystemTint ? .primary.opacity(0.22) : ProviderCardTokens.rule }
    var accent: Color { usesSystemTint ? .primary : ProviderCardTokens.accent }
    /// Grey like everything else, until a quota runs low.
    func tint(_ remaining: Double?, else plain: Color) -> Color { (freshness == nil ? QuotaTone(remaining: remaining).color(scheme) : nil) ?? plain }
    var track: Color { usesSystemTint ? .primary.opacity(0.18) : .white.opacity(0.13) }

    var composition: CardComposition {
        switch density {
        case .compact: .compact
        case .medium, .menuHero, .ambientRail: .medium
        case .full, .ambientHero: .full
        }
    }
    func s(_ value: CGFloat) -> CGFloat { value * layoutScale }
    func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: s(size), weight: weight, design: .default)
    }
    func editorial(_ size: CGFloat, text: String, weight: Font.Weight = .regular) -> Font {
        let hasHan = text.unicodeScalars.contains { (0x3040...0x9FFF).contains(Int($0.value)) || (0xAC00...0xD7AF).contains(Int($0.value)) }
        return .system(size: s(size), weight: weight, design: hasHan ? .default : .serif)
    }
    var isClaude: Bool { provider?.baseProviderID == "claude-code" }
    var isClaudeMax: Bool {
        guard isClaude, let plan = provider?.planName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else { return false }
        return plan == "max" || plan.hasPrefix("max ")
    }
    var claudeWeekTotal: String {
        guard let days = provider?.usage?.dailyHistory, !days.isEmpty else { return "—" }
        return compactCount(days.suffix(7).reduce(Int64(0)) { $0 &+ $1.tokens })
    }
    var claudeLastDay: String {
        provider?.usage?.lastDailyTokens.map(compactCount) ??
            provider?.usage?.dailyHistory?.sorted { $0.date < $1.date }.last.map { compactCount($0.tokens) } ?? "—"
    }
    var claudeSession: LimitWindow? { provider?.limits.first { $0.id == "five_hour" } }
    var claudeWeekly: LimitWindow? { provider?.limits.first { $0.id == "seven_day" } }
    var claudeFable: LimitWindow? {
        provider?.limits.first { $0.id.hasPrefix("weekly_scoped.") && $0.displayName.lowercased() == "fable weekly" }
    }
    var primary: LimitWindow? { provider.flatMap(SourcePresentation.primaryLimit) }
    var balance: BalanceAmount? { provider?.primaryBalance }
    var secondary: LimitWindow? { isClaude ? claudeWeekly : provider?.limits.first { $0.id != primary?.id } }
    var codexWeekly: LimitWindow? {
        guard provider?.baseProviderID == "codex" else { return nil }
        return provider?.limits.first {
            $0.windowDuration == 604_800 || $0.displayName.lowercased().contains("week") || $0.id == "week"
        }
    }
    var progressLimit: LimitWindow? { isClaude ? claudeWeekly : codexWeekly ?? secondary ?? primary }
    var showsFullProgress: Bool { secondary != nil || codexWeekly != nil }
    var showsSecondaryProgress: Bool { secondary != nil || (composition == .compact && codexWeekly != nil) }
    var metric: String? { provider.flatMap { SourcePresentation.headline($0, primary: primary) } }
    var supportingMeters: [Meter] {
        guard let product = provider?.selectedProduct, let primary = provider?.primaryMeter,
              primary.kind == .usage || primary.kind == .spend || primary.kind == .credits else { return [] }
        return product.meters.filter { $0.id != primary.id && $0.primaryEligible }
    }
    var wideBalance: Bool { balance != nil && (metric?.count ?? 0) > 8 }

    var primaryLabel: String { AppText.value(provider.map(SourcePresentation.headlineLabel) ?? "Remaining", language) }
    var resetLabel: String {
        guard let primary else { return "" }
        if isClaude { return AppText.value("SESSION RESET", language) }
        let key = primary.windowDuration == 18_000 || (primary.id.lowercased().contains("5h") || primary.id == "five_hour") ? "5H RESET" :
            primary.windowDuration == 604_800 || primary.displayName.lowercased().contains("week") ? "WEEK RESET" : "RESET"
        return AppText.value(key, language)
    }
    func resetTime(compact: Bool) -> String {
        guard let date = primary?.resetAt else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeIdentifier)
        formatter.timeZone = .current
        formatter.dateFormat = compact ? "HH:mm" : "MM/dd HH:mm"
        return formatter.string(from: date)
    }
    /// A reset time in the past, or a quota that needs sign-in, must not read as current.
    /// The header then reports when the numbers were last confirmed instead.
    var freshness: (label: String, time: String, needsSignIn: Bool)? {
        guard let provider, provider.hasMetric || !provider.limits.isEmpty else { return nil }
        let now = Date()
        let needsSignIn = provider.health?.state == .authenticationRequired
        guard needsSignIn || provider.isQuotaStale(at: now) else { return nil }
        var time = "—"
        if let date = provider.successfulQuotaUpdate {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: language.localeIdentifier)
            formatter.timeZone = .current
            formatter.dateFormat = Calendar.current.isDate(date, inSameDayAs: now) ? "HH:mm" : "MM/dd HH:mm"
            time = formatter.string(from: date)
        }
        return (AppText.value(needsSignIn ? "SIGN-IN REQUIRED" : "LAST UPDATED", language), time, needsSignIn)
    }
    var headerLabel: String { freshness?.label ?? resetLabel }
    func headerTime() -> String { freshness?.time ?? resetTime(compact: false) }
    var showsHeaderStatus: Bool { freshness != nil || primary?.resetAt != nil }
    var headerStatusColor: Color { freshness?.needsSignIn == true ? ProviderCardTokens.warning : muted }
    /// Older numbers stay legible but recede, so a glance does not mistake them for live data.
    var valueOpacity: Double { freshness == nil ? 1 : 0.5 }
    func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeIdentifier)
        formatter.timeZone = .current
        formatter.dateFormat = Calendar.current.isDate(date, inSameDayAs: Date()) ? "HH:mm" : "MM/dd HH:mm"
        return formatter.string(from: date)
    }
    func pace(_ limit: LimitWindow?) -> QuotaPace? {
        guard let limit, provider?.isQuotaStale() != true else { return nil }
        return QuotaPace.project(remaining: limit.remainingPercentage, resetAt: limit.resetAt, window: QuotaPace.window(for: limit))
    }
    /// One short phrase for a stat row: where this window lands at the current rate.
    func paceShort(_ limit: LimitWindow?) -> String? {
        switch pace(limit) {
        case .lastsUntilReset: AppText.value("Lasts to reset", language)
        case .runsOut(let date): String(format: AppText.value("Out by %@", language), clock(date))
        case nil: nil
        }
    }
    var statusCopy: String {
        if provider?.isQuotaStale() == true { return "" }
        guard let primary else { return "" }
        switch pace(primary) {
        case .runsOut(let date):
            return String(format: AppText.value("At this pace, the limit runs out around %@.", language), clock(date))
        case .lastsUntilReset where primary.remainingPercentage < 60:
            return AppText.value("At this pace, the limit lasts until reset.", language)
        default: break
        }
        let text = primary.remainingPercentage >= 60 ? "Plenty of limit remains." :
            primary.remainingPercentage >= 30 ? "Keep an eye on pace. You still have room to work." :
            "Slow the pace. Your limit is getting close."
        return AppText.value(text, language)
    }
    func compactCount(_ value: Int64) -> String {
        let magnitude = abs(Double(value))
        let divisor: Double = magnitude >= 1_000_000_000 ? 1_000_000_000 : magnitude >= 1_000_000 ? 1_000_000 : magnitude >= 1_000 ? 1_000 : 1
        let suffix = divisor == 1_000_000_000 ? "B" : divisor == 1_000_000 ? "M" : divisor == 1_000 ? "K" : ""
        guard divisor > 1 else { return value.formatted() }
        return String(format: divisor == 1_000_000_000 ? "%.2f%@" : "%.1f%@", Double(value) / divisor, suffix)
    }

    var body: some View {
        Group {
            if provider?.id == "deepseek", metric != nil {
                deepSeekContent
            } else if let matrix = modelMatrix {
                matrixContent(matrix)
            } else if usesSubscriptionLayout {
                subscriptionContent
            } else { switch composition {
            case .compact: compactContent
            case .medium: mediumContent
            case .full: fullContent
            } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .clipShape(RoundedRectangle(cornerRadius: s(ProviderCardTokens.radius)))
        .background {
            if drawsPanel {
                GlassCardBackground(radius: s(ProviderCardTokens.radius),
                                    readabilityShade: panelReadabilityShade, saverPanel: saverPanel)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
