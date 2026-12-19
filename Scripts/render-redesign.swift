import AppKit
import SwiftUI
import WidgetKit
@testable import QuotaCore

/// Renders production views for visual review. `cards`, `widgets` and `saver` are offline and use synthetic data;
/// `menu` uses a real window, because live glass cannot be rendered offline.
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
        case "menu": try menu(output: output, language: language)
        case "widgets": try widgets(output: output, language: language)
        case "saver": try saver(output: output, language: language)
        default: try cards(output: output, language: language)
        }
    }

    // MARK: Cards

    @MainActor static func cards(output: URL, language: AppLanguage) throws {
        let sizes: [(String, ProviderCardDensity, CGSize)] = [
            ("full", .full, .init(width: 360, height: 360)), ("medium", .medium, .init(width: 360, height: 170)),
            ("compact", .compact, .init(width: 170, height: 170))]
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
    // MARK: Widgets and screen saver

    static var tokens: TokenDays? {
        get throws {
            guard args.contains("--live") else { return RedesignFixtures.tokens }
            let snapshot = try liveSnapshot()
            let activity = try JSONDecoder().decode(TokenActivity.self, from: Data(contentsOf: TokenActivityStore.defaultURL))
            return activity.recent(sources: snapshot.providers.map { ($0.id, $0.baseProviderID) }, now: .now)
        }
    }
    /// Every source at every size, as the system would draw the widget, then the overview.
    @MainActor static func widgets(output: URL, language: AppLanguage) throws {
        let tokens = try tokens, tinted = args.contains("--tinted"), mode: WidgetRenderingMode = tinted ? .accented : .fullColor
        func frame(_ view: some View, _ family: WidgetFamily) -> some View {
            let size = SourceCard.base(family == .systemSmall ? .small : family == .systemMedium ? .medium : .large)
            return view.frame(width: size.width, height: size.height)
                .background { if tinted { Color.primary.opacity(0.10) } else { WidgetCardBackground() } }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        func sheet(_ view: some View, _ name: String) throws {
            try write(view.padding(16).background(tinted && !args.contains("--dark") ? Color(white: 0.86) : Color(white: 0.34)).environment(\.colorScheme, args.contains("--dark") ? .dark : .light), to: output.appendingPathComponent(name + ".png"))
        }
        for (name, provider) in try providers() {
            try sheet(HStack(alignment: .top, spacing: 14) {
                ForEach([WidgetFamily.systemSmall, .systemMedium, .systemLarge], id: \.self) { family in
                    frame(WidgetCardContent(provider: provider, tokens: tokens, family: family, language: language, renderingMode: mode), family)
                }
            }, name)
        }
        var snapshot = args.contains("--live") ? try liveSnapshot() : RedesignFixtures.snapshot
        snapshot.tokens = tokens
        func overview(_ count: Int, _ family: WidgetFamily, tokens: Bool = true, only service: String? = nil) -> some View {
            var part = snapshot; part.providers = Array(snapshot.providersInDisplayOrder.filter { service == nil || $0.baseProviderID == service }.prefix(count)); if !tokens { part.tokens = nil }
            return frame(OverviewWidgetContent(snapshot: part, family: family, language: language, renderingMode: mode), family)
        }
        try sheet(HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 14) { overview(20, .systemMedium); overview(2, .systemMedium) }
            overview(20, .systemLarge); overview(3, .systemLarge); overview(20, .systemLarge, tokens: false); overview(20, .systemLarge, only: "codex")
        }, "overview")
    }
    @MainActor static func saver(output: URL, language: AppLanguage) throws {
        var snapshot = args.contains("--live") ? try liveSnapshot() : RedesignFixtures.snapshot
        snapshot.tokens = try tokens
        var preferences = args.contains("--live") ? AmbientPreferences.read() : AmbientPreferences()
        preferences.saverLanguage = language; preferences.useAppLanguageForSurfaces = false
        for (name, width, height) in [("wide", 2560.0, 1440.0), ("laptop", 1512, 982), ("ultrawide", 3440, 1440), ("portrait", 1080, 1920), ("preview", 296, 184)] {
            for count in name == "wide" || name == "portrait" ? [1, 2, 3, 20] : [20] {
                var part = snapshot; part.providers = Array(snapshot.providersInDisplayOrder.prefix(count))
                let view = AmbientDisplay(snapshot: part, preferences: preferences, now: .now, page: 0, preview: name == "preview", accelerated: false, allowsMotion: false).frame(width: width, height: height).environment(\.colorScheme, .dark)
                try write(view, to: output.appendingPathComponent("\(name)-\(count).png"), scale: name == "preview" ? 2 : 1)
            }
        }
    }
    @MainActor static func write(_ view: some View, to url: URL, scale: CGFloat = 2) throws {
        let renderer = ImageRenderer(content: view); renderer.scale = scale
        guard let image = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url)
    }
    static func providers() throws -> [(String, ProviderQuota?)] {
        args.contains("--live") ? try liveSnapshot().providers.enumerated().map { ("\($0.offset)-\($0.element.baseProviderID)", $0.element) } : RedesignFixtures.cards
    }
    static func liveSnapshot() throws -> QuotaSnapshot { try SnapshotStore(url: SnapshotLocations.saverExport()).read() }

    // MARK: Menu panel

    /// Shows the panel's states side by side: at rest, one row open, and confirming a switch.
    @MainActor static func menu(output: URL, language: AppLanguage) throws {
        NSApp.appearance = NSAppearance(named: args.contains("--dark") ? .darkAqua : .aqua)
        var snapshot = args.contains("--live") ? try liveSnapshot() : RedesignFixtures.snapshot
        // The display export has no account names; stand in for them.
        for i in snapshot.providers.indices where snapshot.providers[i].accountLabel == nil && snapshot.providers[i].baseProviderID != "deepseek" {
            snapshot.providers[i].accountLabel = AccountLabel.masked("\(["anna", "robert", "chris", "dora", "emil"][i % 5])@\(i % 2 == 0 ? "gmail.com" : "outlook.com")")
        }
        let content = MenuPanelContent(snapshot: snapshot), listed = content.rows.compactMap(\.source)
        let switchable = Set(listed.filter { $0.isCurrentLogin == false }.map(\.id)), account = listed.first { $0.isCurrentLogin == false }
        var rest = MenuPanelNavigation(), open = MenuPanelNavigation(), confirm = MenuPanelNavigation()
        if let account { for _ in 0...(listed.firstIndex { $0.id == account.id } ?? 0) { _ = rest.press(.down, in: content.sourceIDs) }; confirm.confirm(account.id) }
        if let id = (listed.first { $0.familyID == "antigravity" } ?? listed.first)?.id { open.toggle(id) }
        let height = Double(option("--height", "800")) ?? 800
        func panel(_ navigation: MenuPanelNavigation, detailed: Bool) -> some View {
            MenuPanelView(snapshot: snapshot, language: language, navigation: navigation, status: MenuPanelStatus(switchableIDs: switchable),
                          detailedFeature: detailed, forceReducedMotion: true).frame(width: MenuPanelMetrics.outerWidth, height: height)
        }
        capture(HStack(alignment: .top, spacing: 20) { panel(rest, detailed: true); panel(open, detailed: false); panel(confirm, detailed: false) }.padding(24),
                name: "menu", output: output)
    }
    /// Captures only this process's own window, so nothing from the desktop can end up in an image.
    @MainActor static func capture(_ view: some View, name: String, output: URL) {
        let content = view.background { RedesignBackdrop(style: option("--backdrop", "wallpaper")) }
        let hosting = NSHostingView(rootView: content), size = hosting.fittingSize
        let origin = NSScreen.main!.visibleFrame.origin
        let window = NSWindow(contentRect: NSRect(origin: origin, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false; window.contentView = hosting
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.orderBack(nil)
        let file = output.appendingPathComponent(option("--name", name) + ".png").path
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-o", "-l\(window.windowNumber)", file]
            try? process.run(); process.waitUntilExit()
            if process.terminationStatus != 0, let root = window.contentView {
                root.layoutSubtreeIfNeeded(); root.displayIfNeeded()
                if let rep = root.bitmapImageRepForCachingDisplay(in: root.bounds) {
                    root.cacheDisplay(in: root.bounds, to: rep)
                    if let data = rep.representation(using: .png, properties: [:]) {
                        try? data.write(to: URL(fileURLWithPath: file))
                    }
                }
            }
            print("\(file) \(Int(size.width))x\(Int(size.height))"); NSApp.terminate(nil)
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
    static func trend(_ meter: String, _ values: [Double]) -> QuotaTrend { QuotaTrend(meterID: meter, start: now.addingTimeInterval(-86_400), end: now, values: values) }
    static var tokens: TokenDays {
        func days(_ peak: Int64, _ shape: [Double]) -> [Int64] { shape.map { Int64($0 * Double(peak)) } }
        let claude: [Double] = [0.2, 0.5, 0, 0.1, 0.7, 1, 0.4, 0.6, 0.3, 0, 0.5, 0.8, 0.4, 0.3], codex: [Double] = [0.6, 0.2, 0.4, 0.9, 1, 0.5, 0.2, 0, 0.3, 0.7, 0.6, 0.9, 0.5, 0.4]
        var value = TokenDays(end: TokenActivity.key(now, .current), services: ["claude-code": days(124_600_000, claude), "codex": days(380_000_000, codex), "antigravity": days(21_000_000, claude.reversed()), "deepseek": days(640_000, codex.reversed())])
        for provider in snapshot.providers where provider.account != nil { value.sources[provider.id] = days(95_000_000, codex) }
        return value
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
            $0.usage = usage(); $0.bankResetCount = 2; $0.bankResetExpiresAt = now.addingTimeInterval(691_000)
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
         ("kimi", quota("kimi", "Kimi", plan: "Allegro", limits: [limit("5h", "5-hour", 71, resetIn: 2, window: 18_000, primary: true), limit("week", "Weekly", 38, resetIn: 80, window: 604_800)]) { $0.trend = trend("5h", [100, 96, 88, 71, 60, 41, 100, 93, 80, 80, 75, 71]) }),
         ("glm", quota("glm", "GLM / Zhipu", limits: [limit("tokens", "5-hour", 93, resetIn: 4, window: 18_000, primary: true)])),
         ("generic", quota("engine-cursor", "Grok Build", plan: "Pro", limits: [limit("monthly", "Monthly", 64, resetIn: 300, window: 2_592_000, primary: true)])),
         ("usd", quota("engine-openai", "OpenAI") { $0.balances = [BalanceAmount(currency: "USD", total: 12345.67, granted: 10, toppedUp: 12335.67)]; $0.balanceAvailable = true; $0.trend = trend("balance", [1500, 1490, 1420, 1400, 1330, 1280, 1234.56]) }),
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
