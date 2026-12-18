import AppKit
import SwiftUI
@testable import QuotaCore

/// Renders production views for visual review. `cards` is offline and uses synthetic data;
/// `panel` shows the real menu panel over the desktop, because live glass cannot be rendered offline.
@main struct RenderRedesign {
    static let args = CommandLine.arguments
    static func option(_ name: String, _ fallback: String) -> String {
        guard let i = args.firstIndex(of: name), args.indices.contains(i + 1) else { return fallback }
        return args[i + 1]
    }
    @MainActor static func main() throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        let mode = args.count > 1 ? args[1] : "cards"
        let output = URL(fileURLWithPath: option("--output", "build.noindex/redesign/out"), isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let language = AppLanguage(rawValue: option("--language", "english")) ?? .english
        switch mode {
        case "panel": try panel(output: output, language: language)
        default: try cards(output: output, language: language)
        }
    }

    // MARK: Cards

    @MainActor static func cards(output: URL, language: AppLanguage) throws {
        let sizes: [(String, ProviderCardDensity, CGSize)] = [
            ("full", .full, .init(width: 360, height: 360)), ("medium", .medium, .init(width: 360, height: 170)),
            ("compact", .compact, .init(width: 170, height: 170)), ("ambient", .ambientHero, .init(width: 360, height: 360)),
            ("rail", .ambientRail, .init(width: 360, height: 170))]
        for (name, provider) in try providers() {
            for (size, density, frame) in sizes {
                for tinted in [false, true] {
                    let view = ProviderCard(provider: provider, density: density, drawsPanel: false, language: language, usesSystemTint: tinted)
                        .frame(width: frame.width, height: frame.height)
                        .background(tinted ? Color(white: 0.95) : Color(white: 0.15))
                        .environment(\.colorScheme, tinted ? .light : .dark)
                    try write(view, to: output.appendingPathComponent("\(name)-\(size)\(tinted ? "-light" : "").png"))
                }
            }
        }
    }
    @MainActor static func write(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view); renderer.scale = 2
        guard let image = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url)
    }
    static func providers() throws -> [(String, ProviderQuota?)] {
        args.contains("--live") ? try liveSnapshot().providers.enumerated().map { ("\($0.offset)-\($0.element.baseProviderID)", $0.element) } : RedesignFixtures.cards
    }
    static func liveSnapshot() throws -> QuotaSnapshot { try SnapshotStore(url: SnapshotLocations.saverExport()).read() }

    // MARK: Panel

    @MainActor static func panel(output: URL, language: AppLanguage) throws {
        let dark = args.contains("--dark")
        NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let snapshot = args.contains("--live") ? try liveSnapshot() : RedesignFixtures.snapshot
        let height = Double(option("--height", "920")) ?? 920, margin = 18.0, width = 372.0
        let view = MenuCardsView(choosingAccount: .constant(false), snapshot: snapshot, language: language, refreshing: false,
            refresh: {}, showSettings: {}, quit: {}, presentationID: 1, forceReducedMotion: true, largeHero: true)
            .frame(width: width, height: height).padding(margin)
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.level = .popUpMenu
        panel.contentView = NSHostingView(rootView: view)
        let screen = NSScreen.main!.frame
        let rect = NSRect(x: screen.maxX - width - 300, y: screen.maxY - 30 - height, width: width, height: height)
        panel.setFrame(rect.insetBy(dx: -margin, dy: -margin), display: true)
        // A controlled backdrop keeps private desktop content out of review images.
        let backdrop = NSWindow(contentRect: rect.insetBy(dx: -60, dy: -60), styleMask: .borderless, backing: .buffered, defer: false)
        backdrop.level = .popUpMenu; backdrop.isReleasedWhenClosed = false
        backdrop.contentView = NSHostingView(rootView: RedesignBackdrop(style: option("--backdrop", "wallpaper")))
        backdrop.orderFrontRegardless(); panel.orderFrontRegardless()
        let file = output.appendingPathComponent(option("--name", "panel") + ".png").path
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            let capture = Process(); capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-x", "-R\(Int(rect.minX) - 40),\(Int(screen.maxY - rect.maxY) - 20),\(Int(width) + 80),\(Int(height) + 40)", file]
            try? capture.run(); capture.waitUntilExit(); NSApp.terminate(nil)
        }
        NSApp.run()
    }
}

struct RedesignBackdrop: View {
    let style: String
    var body: some View {
        switch style {
        case "white": Color.white
        case "black": Color.black
        default:
            ZStack {
                LinearGradient(colors: [Color(red: 0.16, green: 0.30, blue: 0.52), Color(red: 0.82, green: 0.50, blue: 0.36)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(Color(red: 0.96, green: 0.80, blue: 0.46)).frame(width: 260).offset(x: 110, y: -190)
                Circle().fill(Color(red: 0.20, green: 0.52, blue: 0.50)).frame(width: 320).offset(x: -130, y: 220)
            }.clipped()
        }
    }
}

/// Synthetic values only. Every card layout has at least one case here.
enum RedesignFixtures {
    static let now = Date()
    static func limit(_ id: String, _ name: String, _ remaining: Double, resetIn hours: Double?, window: TimeInterval?, primary: Bool = false) -> LimitWindow {
        LimitWindow(id: id, displayName: name, remainingPercentage: remaining, resetAt: hours.map { now.addingTimeInterval($0 * 3600) }, windowDuration: window, isPrimary: primary)
    }
    static func usage(_ scope: LocalTokenScope? = nil) -> UsageStatistics {
        let values: [Int64] = [24_000_000, 31_000_000, 18_000_000, 64_000_000, 82_000_000, 47_000_000, 18_800_000]
        return UsageStatistics(totalTokens: 412_800_000, peakDailyTokens: 82_000_000, lastDailyTokens: 18_800_000,
            dailyHistory: values.enumerated().map { UsageDay(date: now.addingTimeInterval(Double($0.offset - 7) * 86_400), tokens: $0.element) },
            localScope: scope, localStatus: scope == nil ? nil : .available)
    }
    static func quota(_ id: String, _ name: String, plan: String? = nil, limits: [LimitWindow] = [], nickname: String? = nil,
                      state: ProviderHealthState = .healthy, age: TimeInterval = 20, configure: (inout ProviderQuota) -> Void = { _ in }) -> ProviderQuota {
        var value = ProviderQuota(id: id, displayName: name, planName: plan, limits: limits, lastUpdated: now.addingTimeInterval(-age))
        value.health = ProviderHealth(state: state, lastAttempt: now, lastSuccess: now.addingTimeInterval(-age), usingLastKnownGood: state == .stale)
        if let nickname { var p = ProviderDisplayPreference(); p.nickname = nickname; value.displayPreference = p }
        configure(&value)
        return value
    }
    static func codex(_ name: String, _ five: Double, _ week: Double, current: Bool = false, fiveReset: Double = 2.4, plan: String = "Plus") -> ProviderQuota {
        let uuid = UUID(uuidString: "00000000-0000-0000-0000-0000000000" + String(format: "%02X", name.utf8.reduce(0) { ($0 + Int($1)) % 256 }))!
        let account = AccountPresentation(id: uuid, signature: name, isCurrent: current)
        var value = quota("codex", "Codex", plan: plan,
            limits: [limit("codex.primary", "5-hour", five, resetIn: fiveReset, window: 18_000, primary: true),
                     limit("codex.secondary", "Weekly", week, resetIn: 96, window: 604_800)]) {
            $0.usage = usage(); $0.bankResetCount = 2
        }
        var product = ProductMigration.product(value)
        product.account = account
        value.id = DisplaySourceID.make(provider: "codex", account: uuid)
        value.account = account; value.products = [product]
        return value
    }
    static var claude: ProviderQuota {
        quota("claude-code", "Claude Code", plan: "Pro", limits: [limit("five_hour", "Session", 63, resetIn: 1.8, window: 18_000, primary: true),
            limit("seven_day", "Weekly", 72, resetIn: 60, window: 604_800)], nickname: "Studio") { $0.usage = usage(.claudeDesktop) }
    }
    static var antigravity: ProviderQuota {
        quota("antigravity", "Antigravity", limits: [limit("gemini-5h", "Gemini 5h", 87, resetIn: 3.1, window: 18_000),
            limit("gemini-weekly", "Gemini Weekly", 24, resetIn: 50, window: 604_800, primary: true),
            limit("3p-5h", "Claude/GPT 5h", 100, resetIn: nil, window: 18_000), limit("3p-weekly", "Claude/GPT Weekly", 100, resetIn: nil, window: 604_800)])
    }
    static var deepSeek: ProviderQuota {
        quota("deepseek", "DeepSeek") {
            $0.balances = [BalanceAmount(currency: "CNY", total: 5.30, granted: 0, toppedUp: 5.30)]; $0.balanceAvailable = true
        }
    }
    static var cards: [(String, ProviderQuota?)] {
        [("codex", codex("Alpha", 87, 20, current: true)),
         ("codex-plain", quota("codex", "Codex", plan: "Plus", limits: [limit("5h", "5-hour", 19, resetIn: 2, window: 18_000, primary: true)])),
         ("claude", claude),
         ("claude-nologs", quota("claude-code", "Claude Code", plan: "Pro", limits: [limit("five_hour", "Session", 8, resetIn: 3, window: 18_000, primary: true), limit("seven_day", "Weekly", 41, resetIn: 60, window: 604_800)])),
         ("claude-max", quota("claude-code", "Claude Code", plan: "Max 20x", limits: [limit("five_hour", "Session", 55, resetIn: 3, window: 18_000, primary: true), limit("seven_day", "Weekly", 41, resetIn: 60, window: 604_800), limit("weekly_scoped.fable", "Fable Weekly", 33, resetIn: 60, window: 604_800)]) { $0.usage = usage(.claudeCLI); $0.bankResetCount = 3 }),
         ("antigravity", antigravity), ("deepseek", deepSeek),
         ("kimi", quota("kimi", "Kimi", plan: "Allegro", limits: [limit("5h", "5-hour", 71, resetIn: 2, window: 18_000, primary: true), limit("week", "Weekly", 38, resetIn: 80, window: 604_800)])),
         ("glm", quota("glm", "GLM / Zhipu", limits: [limit("tokens", "5-hour", 93, resetIn: 4, window: 18_000, primary: true)])),
         ("generic", quota("engine-cursor", "Grok Build", plan: "Pro", limits: [limit("monthly", "Monthly", 64, resetIn: 300, window: 2_592_000, primary: true)])),
         ("usd", quota("engine-openai", "OpenAI") { $0.balances = [BalanceAmount(currency: "USD", total: 1234.56, granted: 10, toppedUp: 1224.56)]; $0.balanceAvailable = true }),
         ("auth", quota("claude-code", "Claude Code", state: .authenticationRequired)),
         ("auth-values", quota("codex", "Codex", plan: "Plus", limits: [limit("5h", "5-hour", 40, resetIn: 2, window: 18_000, primary: true)], state: .authenticationRequired, age: 90_000)),
         ("stale", quota("codex", "Codex", plan: "Plus", limits: [limit("5h", "5-hour", 40, resetIn: 2, window: 18_000, primary: true), limit("week", "Weekly", 36, resetIn: 70, window: 604_800)], state: .stale, age: 4000)),
         ("empty", nil)]
    }
    static var snapshot: QuotaSnapshot {
        var value = QuotaSnapshot(generatedAt: now, providers: [claude, codex("Alpha", 100, 55, current: true), codex("Beta", 17, 39, fiveReset: 1.1),
            codex("Gamma", 80, 62), codex("Delta", 6, 91, fiveReset: 4), antigravity, deepSeek])
        var preferences = PlatformPreferences()
        preferences.providerDisplay = .init(autoHero: true, menuLimit: 8, saverLimit: 3, heroProviderID: "claude-code")
        preferences.connectionOrder = value.providers.map(\.id)
        value.platformPreferences = preferences
        return value
    }
}
