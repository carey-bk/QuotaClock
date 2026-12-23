import Foundation
@testable import QuotaCore

/// Made-up accounts, quotas, histories and token counts for pictures that are shown in public. Nothing here is read from this Mac.
enum DemoFigures {
    static let now = Date.now
    struct Source {
        let id: UUID?, provider: String, name: String, nickname: String?, email: String?, plan: String?
        /// Remaining percent now, hours until the reset, and how much each earlier week took.
        let five: Double?, week: Double, reset: Double, earlier: [Double]
        var current: Bool?, cards: [Double] = []
        var meters: (five: String, week: String) = ("five", "week")
    }
    private static func uuid(_ n: Int) -> UUID { UUID(uuidString: "00000000-0000-4000-8000-00000000000\(n)")! }
    static let sources: [Source] = [
        Source(id: nil, provider: "claude-code", name: "Claude Code", nickname: "Studio", email: "studio@example.com", plan: "Max 5x",
               five: 64, week: 58, reset: 71, earlier: [88, 71, 94, 63], meters: ("five_hour", "seven_day")),
        Source(id: uuid(1), provider: "codex", name: "Codex", nickname: nil, email: "alpha@example.com", plan: "Pro",
               five: 82, week: 43, reset: 38, earlier: [76, 92, 58, 81], current: true, cards: [52, 340], meters: ("codex.primary", "codex.secondary")),
        Source(id: uuid(2), provider: "codex", name: "Codex", nickname: nil, email: "beta@example.com", plan: "Plus",
               five: 100, week: 76, reset: 122, earlier: [64, 97, 45, 70], current: false, meters: ("codex.primary", "codex.secondary")),
        Source(id: nil, provider: "antigravity", name: "Antigravity", nickname: nil, email: "gemini@example.com", plan: nil,
               five: 91, week: 67, reset: 96, earlier: [38, 55, 47, 30], meters: ("gemini-5h", "gemini-weekly"))]
    static let accounts = sources.compactMap { source in source.id.map {
        ProviderAccount(id: $0, signature: source.current == true ? "Alpha" : "Beta", identityKey: "demo-\($0)", email: source.email, plan: source.plan, connection: .independent) } }

    private static func noise(_ a: Int, _ b: Int) -> Double { let x = sin(Double(a) * 12.9898 + Double(b) * 78.233) * 43758.5453; return x - x.rounded(.down) }
    /// People work by day: how much of a day's use is behind them at an hour.
    private static func worked(_ from: Date, _ to: Date, seed: Int) -> Double {
        var at = from, sum = 0.0
        while at < to {
            let hour = Calendar.current.component(.hour, from: at), day = Int(at.timeIntervalSince1970 / 86_400)
            if (9...22).contains(hour) { sum += 0.25 + noise(day * 24 + hour, seed) * (noise(day, seed + 7) + 0.3) }
            at += 3_600
        }
        return sum
    }

    @MainActor static func apply(to model: SnapshotController, histories: URL) throws {
        try FileManager.default.createDirectory(at: histories, withIntermediateDirectories: true)
        var providers: [ProviderQuota] = []
        for (index, source) in sources.enumerated() {
            let reset = now.addingTimeInterval(source.reset * 3_600), account = accounts.first { $0.id == source.id }
            var limits = [LimitWindow(id: source.meters.week, displayName: "Weekly", remainingPercentage: source.week, resetAt: reset, windowDuration: 604_800)]
            if let five = source.five {
                limits.insert(LimitWindow(id: source.meters.five, displayName: "5-hour", remainingPercentage: five, resetAt: five == 100 ? nil : now.addingTimeInterval(9_400), windowDuration: 18_000, isPrimary: true), at: 0)
            }
            var value = ProviderQuota(id: source.provider, displayName: source.name, planName: source.plan, limits: limits, lastUpdated: now)
            value.health = ProviderHealth(state: .healthy, lastAttempt: now, lastSuccess: now)
            if !source.cards.isEmpty {
                value.resetCards = source.cards.map { ResetCard(expiresAt: now.addingTimeInterval($0 * 3_600)) }
                value.bankResetCount = source.cards.count; value.bankResetExpiresAt = value.resetCards?.first?.expiresAt
            }
            value.accountLabel = AccountLabel.masked(source.email)
            var product = ProductMigration.product(value)
            if let account {
                value.id = account.sourceID; value.account = account.presentation(currentIdentity: accounts[0].identityKey)
                product.id = account.productID; product.providerID = account.providerID; product.account = value.account
            }
            if source.provider == "antigravity" { product.id = AntigravityProvider.productID }
            value.products = [product]; providers.append(value)
            var history = QuotaHistory()
            for (turn, used) in (source.earlier + [100 - source.week]).enumerated() {
                let end = reset.addingTimeInterval(Double(turn - source.earlier.count) * 604_800), start = end.addingTimeInterval(-604_800), until = min(end.addingTimeInterval(-60), now)
                let whole = max(worked(start, until, seed: index), 0.01)
                var at = start.addingTimeInterval(60)
                while at < until {
                    history.append(QuotaHistoryPoint(at: at, value: 100 - used * worked(start, at, seed: index) / whole, resetAt: end), to: source.meters.week)
                    at += turn < source.earlier.count - 1 ? 7_200 : 3_600
                }
                history.append(QuotaHistoryPoint(at: until, value: 100 - used, resetAt: end), to: source.meters.week)
            }
            try JSONEncoder().encode(history).write(to: histories.appendingPathComponent(product.id + ".json"))
        }
        let balance = Decimal(string: "24.6")!
        var deepSeek = ProviderQuota(id: "deepseek", displayName: "DeepSeek", planName: nil, limits: [], lastUpdated: now)
        deepSeek.health = ProviderHealth(state: .healthy, lastAttempt: now, lastSuccess: now)
        deepSeek.balances = [BalanceAmount(currency: "USD", total: balance, granted: 0, toppedUp: balance)]; deepSeek.balanceAvailable = true
        deepSeek.products = [ProductMigration.product(deepSeek)]
        providers.append(deepSeek)

        model.accounts = accounts; model.currentCodexIdentity = accounts[0].identityKey
        model.platform = PlatformPreferences()
        model.platform.enabledProducts = Set(providers.compactMap { $0.products?.first?.id })
        model.platform.connectionOrder = providers.map(\.id)
        var studio = ProviderDisplayPreference(); studio.nickname = "Studio"
        model.platform.display["claude-code"] = studio
        for index in providers.indices where providers[index].id == "claude-code" { providers[index].displayPreference = studio }
        var snapshot = QuotaSnapshot(generatedAt: now, providers: providers)
        snapshot.platformPreferences = model.platform
        model.snapshot = snapshot
    }

    static func activity() -> TokenActivity {
        // Service, model, millions of tokens on a busy day, dollars per million with most of it read from the cache.
        let models: [(String, String, Double, Double)] = [("claude-code", "claude-opus-5-5", 34, 0.62), ("claude-code", "claude-sonnet-5-5", 16, 0.31), ("claude-code", "claude-haiku-5-5", 5, 0.02),
            ("codex", "gpt-5.5-codex", 41, 0.28), ("codex", "gpt-5.5", 12, 0.34), ("antigravity", "gemini-3.5-pro", 9, 0.4)]
        var activity = TokenActivity()
        let calendar = Calendar.current, today = calendar.startOfDay(for: now)
        for service in ["claude-code", "codex", "antigravity"] {
            var scan = TokenLogScan(), hours: [HourlyUsage] = []
            for ago in 0..<300 {
                guard let date = calendar.date(byAdding: .day, value: -ago, to: today) else { continue }
                let weekend = calendar.isDateInWeekend(date), key = TokenActivity.key(date, calendar), growth = 1 - Double(ago) / 420
                if noise(ago, 3) < (weekend ? 0.45 : 0.06) { continue }
                var dayTokens = 0.0, dayCost = 0.0
                for (row, entry) in models.enumerated() where entry.0 == service {
                    var tokens = entry.2 * 1_000_000 * (0.2 + 0.8 * noise(ago, row + 11)) * growth * (weekend ? 0.5 : 1)
                    if ago == 0 { tokens *= 0.7 }
                    scan.days[key, default: [:]][entry.1] = Int64(tokens)
                    scan.costs[key, default: [:]][entry.1] = CostEstimate(usd: tokens / 1_000_000 * entry.3)
                    dayTokens += tokens; dayCost += tokens / 1_000_000 * entry.3
                }
                scan.cacheReads[key] = Int64(dayTokens * 0.91)
                if ago < 15 {
                    for hour in 10..<20 { hours.append(HourlyUsage(hour: date.addingTimeInterval(Double(hour) * 3_600), tokens: Int64(dayTokens / 10), costUSD: dayCost / 10)) }
                }
            }
            scan.hourly = hours.filter { $0.hour <= now }
            if service == "codex" {
                for source in sources where source.provider == "codex" {
                    for (turn, used) in (source.earlier + [100 - source.week]).enumerated() {
                        let reset = now.addingTimeInterval(source.reset * 3_600 + Double(turn - source.earlier.count) * 604_800), tokens = used * (source.plan == "Pro" ? 2_100_000 : 620_000)
                        scan.codexWindows.append(CodexWindowUsage(planType: source.plan?.lowercased(), secondaryResetAt: Int64(reset.timeIntervalSince1970), tokens: Int64(tokens), costUSD: tokens / 1_000_000 * 0.3))
                    }
                }
            }
            activity.recordLogScan(service, scan)
        }
        return activity
    }
}
