import Foundation
@testable import QuotaCore

/// Made-up accounts, quotas, histories and token counts for pictures that are shown in public. Nothing here is read from this Mac.
enum DemoFigures {
    static let now = Date.now
    struct Source {
        let id: UUID?, provider: String, name: String, nickname: String?, email: String?, plan: String?
        /// Remaining percent now, hours until the reset, and how much each earlier cycle took.
        let five: Double?, week: Double, reset: Double, earlier: [Double]
        var current: Bool?, cards: [Double] = []
        var meters: (five: String, week: String) = ("five", "week"), weekName = "Weekly"
        /// How long a cycle lasts.
        var days = 7.0
        var duration: TimeInterval { days * 86_400 }
    }
    private static func uuid(_ n: Int) -> UUID { UUID(uuidString: "00000000-0000-4000-8000-00000000000\(n)")! }
    /// One Claude, two Codex accounts, Antigravity, and Grok Build, which has a weekly quota and no 5-hour one.
    static let sources: [Source] = [
        Source(id: nil, provider: "claude-code", name: "Claude Code", nickname: "Studio", email: "studio@example.com", plan: "Max 5x",
               five: 64, week: 58, reset: 71, earlier: [79, 88, 71, 94, 63], meters: ("five_hour", "seven_day")),
        Source(id: uuid(1), provider: "codex", name: "Codex", nickname: nil, email: "alpha@example.com", plan: "Pro",
               five: 82, week: 43, reset: 38, earlier: [69, 76, 92, 58, 81], current: true, cards: [52, 340], meters: ("codex.primary", "codex.secondary")),
        Source(id: uuid(2), provider: "codex", name: "Codex", nickname: nil, email: "beta@example.com", plan: "Plus",
               five: 100, week: 76, reset: 122, earlier: [83, 64, 97, 45, 70], current: false, meters: ("codex.primary", "codex.secondary")),
        Source(id: nil, provider: "antigravity", name: "Antigravity", nickname: nil, email: "gemini@example.com", plan: nil,
               five: 91, week: 31, reset: 86, earlier: [61, 38, 55, 47, 30], meters: ("gemini-5h", "gemini-weekly")),
        Source(id: nil, provider: "engine-cursor", name: "Grok Build", nickname: nil, email: "build@example.com", plan: "Pro",
               five: nil, week: 67, reset: 94, earlier: [72, 58, 84, 66, 77], meters: ("", "primary"))]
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

    /// `alpha` is what the signed-in Codex account has left of its five hours.
    @MainActor static func apply(to model: SnapshotController, histories: URL, alpha: Double? = nil) throws {
        try FileManager.default.createDirectory(at: histories, withIntermediateDirectories: true)
        var providers: [ProviderQuota] = []
        let usage = Self.usage(activity())
        for (index, source) in sources.enumerated() {
            let reset = now.addingTimeInterval(source.reset * 3_600), account = accounts.first { $0.id == source.id }
            var limits = [LimitWindow(id: source.meters.week, displayName: source.weekName, remainingPercentage: source.week, resetAt: reset, windowDuration: source.duration, isPrimary: source.five == nil)]
            if let five = source.current == true ? alpha ?? source.five : source.five {
                limits.insert(LimitWindow(id: source.meters.five, displayName: "5-hour", remainingPercentage: five, resetAt: five == 100 ? nil : now.addingTimeInterval(9_400), windowDuration: 18_000, isPrimary: true), at: 0)
            }
            var value = ProviderQuota(id: source.provider, displayName: source.name, planName: source.plan, limits: limits, lastUpdated: now)
            value.health = ProviderHealth(state: .healthy, lastAttempt: now, lastSuccess: now)
            if !source.cards.isEmpty {
                value.resetCards = source.cards.map { ResetCard(expiresAt: now.addingTimeInterval($0 * 3_600)) }
                value.bankResetCount = source.cards.count; value.bankResetExpiresAt = value.resetCards?.first?.expiresAt
            }
            value.accountLabel = AccountLabel.masked(source.email); value.usage = usage[source.nickname ?? source.email ?? ""]
            var product = ProductMigration.product(value)
            if let account {
                value.id = account.sourceID; value.account = account.presentation(currentIdentity: accounts[0].identityKey)
                product.id = account.productID; product.providerID = account.providerID; product.account = value.account
            }
            if source.provider == "antigravity" { product.id = AntigravityProvider.productID }
            if source.provider == "engine-cursor" { product.id = "engine-cursor.usage" }
            value.products = [product]; providers.append(value)
            var history = QuotaHistory()
            for (turn, used) in (source.earlier + [100 - source.week]).enumerated() {
                let end = reset.addingTimeInterval(Double(turn - source.earlier.count) * source.duration), start = end.addingTimeInterval(-source.duration), until = min(end.addingTimeInterval(-60), now)
                let whole = max(worked(start, until, seed: index), 0.01)
                var at = start.addingTimeInterval(60)
                while at < until {
                    history.append(QuotaHistoryPoint(at: at, value: 100 - used * worked(start, at, seed: index) / whole, resetAt: end), to: source.meters.week)
                    at += turn < source.earlier.count - 1 ? 7_200 : 3_600
                }
                history.append(QuotaHistoryPoint(at: until, value: 100 - used, resetAt: end), to: source.meters.week)
            }
            if let five = source.five { record(five, of: source, seed: index, in: &history) }
            try JSONEncoder().encode(history).write(to: histories.appendingPathComponent(product.id + ".json"))
        }

        model.accounts = accounts; model.currentCodexIdentity = accounts[0].identityKey
        model.platform = PlatformPreferences()
        model.platform.providerDisplay = ProviderDisplayConfiguration(menuLimit: 8, heroProviderID: "claude-code")
        model.platform.enabledProducts = Set(providers.compactMap { $0.products?.first?.id })
        model.platform.connectionOrder = providers.map(\.id)
        var studio = ProviderDisplayPreference(); studio.nickname = "Studio"
        model.platform.display["claude-code"] = studio
        for index in providers.indices where providers[index].id == "claude-code" { providers[index].displayPreference = studio }
        var snapshot = QuotaSnapshot(generatedAt: now, providers: providers)
        snapshot.platformPreferences = model.platform
        model.snapshot = snapshot
    }

    /// The latest windows of five hours: six that ended, two or so on a day, and the one that runs unless nothing of it is used.
    private static func record(_ left: Double, of source: Source, seed: Int, in history: inout QuotaHistory) {
        let start = now.addingTimeInterval(9_400 - 18_000), begun = [74.9, 56.0, 50.8, 32.1, 26.3, 6.2].map { start.addingTimeInterval(-$0 * 3_600) }, used: [Double] = [62, 88, 41, 73, 35, 57]
        var turns = begun.indices.map { (begun[$0], used[($0 + seed * 2) % used.count]) }
        if left < 100 { turns.append((start, 100 - left)) }
        for (turn, (from, used)) in turns.enumerated() {
            let end = from.addingTimeInterval(18_000), until = min(end.addingTimeInterval(-60), now), steps = Int(until.timeIntervalSince(from) / 600)
            let taken = (0..<steps).map { step in max(0, noise(turn * 40 + step, seed + 23) - 0.35) }, whole = max(taken.reduce(0, +), 0.01)
            var sum = 0.0
            for step in 0..<steps {
                history.append(QuotaHistoryPoint(at: from.addingTimeInterval(Double(step) * 600 + 60), value: 100 - used * sum / whole, resetAt: end), to: source.meters.five)
                sum += taken[step]
            }
            history.append(QuotaHistoryPoint(at: until, value: 100 - used, resetAt: end), to: source.meters.five)
        }
    }

    /// What the cards tell of each account whose tokens are known: the last seven days, their peak, and the total. The two Codex accounts share theirs.
    private static func usage(_ activity: TokenActivity) -> [String: UsageStatistics] {
        let services = ["claude-code", "codex"], recent = activity.recent(300, sources: services.map { ($0, $0) }, now: now)
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: now), today = TokenActivity.utc.date(from: parts) ?? now
        var found: [String: UsageStatistics] = [:]
        for (key, service, share) in [("Studio", "claude-code", 1), ("alpha@example.com", "codex", 0.78), ("beta@example.com", "codex", 0.22)] {
            let days = (recent.services[service] ?? []).map { Int64(Double($0) * share) }, week = Array(days.suffix(7))
            found[key] = UsageStatistics(totalTokens: days.reduce(0, +), peakDailyTokens: week.max(), lastDailyTokens: week.last,
                dailyHistory: week.enumerated().map { UsageDay(date: today.addingTimeInterval(Double($0.offset - 6) * 86_400), tokens: $0.element) },
                localScope: service == "claude-code" ? .claudeDesktop : nil, localStatus: service == "claude-code" ? .available : nil)
        }
        return found
    }
    /// Service, model, millions of tokens on a busy day, dollars per million with most of it read from the cache.
    static let models: [(String, String, Double, Double)] = [("claude-code", "claude-opus-5-5", 34, 0.62), ("claude-code", "claude-sonnet-5-5", 16, 0.31), ("claude-code", "claude-haiku-4-5", 5, 0.1),
            ("codex", "gpt-5.6", 41, 0.28), ("codex", "gpt-5.5", 12, 0.34), ("antigravity", "gemini-3.1-pro", 9, 0.4)]
    static func activity() -> TokenActivity {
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
