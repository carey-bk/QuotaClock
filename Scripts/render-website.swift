import AppKit
import SwiftUI
import WidgetKit
@testable import QuotaCore

/// The website's pictures of the panel, the widgets and the screen saver, and the figures of its interactive time axis.
/// Everything comes from the made-up accounts in demo-figures.swift. Nothing is read from this Mac, stored, fetched or switched.
/// The main window is photographed by check-windows.sh with the same figures. See render-website.sh.
@main struct RenderWebsite {
    static let arguments = CommandLine.arguments
    static let output = URL(fileURLWithPath: arguments[1], isDirectory: true)
    /// Folder names are those of the website's assets.
    static let languages: [(String, AppLanguage)] = [("en", .english), ("zh-hans", .chinese), ("zh-hant", .traditionalChinese)]
    @MainActor static func main() {
        _ = NSApplication.shared; NSApp.setActivationPolicy(.accessory); NSApp.appearance = NSAppearance(named: .aqua)
        Task { @MainActor in
            do { try await run(); print("PASS") } catch { print("FAIL: \(error)"); exit(1) }
            NSApp.terminate(nil)
        }
        NSApp.run()
    }
    @MainActor static func run() async throws {
        let activity = DemoFigures.activity()
        let usual = try figures(), low = try figures(alpha: 6), switched = try figures(alpha: 6, current: 1)
        try timeline(usual, activity)
        for (folder, language) in languages {
            let target = output.appendingPathComponent(folder, isDirectory: true)
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            try widgets(usual.snapshot, activity, language, target)
            for style in MenuBarIconStyle.allCases { try icon(usual.snapshot, style, language, target) }
            try await scenes(usual.snapshot, low.snapshot, switched.snapshot, activity, language, target)
        }
    }
    struct Figures { let snapshot: QuotaSnapshot, histories: URL }
    @MainActor static func figures(alpha: Double? = nil, current: Int = 0) throws -> Figures {
        let model = SnapshotController(onboardingPreview: true), folder = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-website-\(UUID().uuidString)")
        try DemoFigures.apply(to: model, histories: folder, alpha: alpha, current: current)
        guard let snapshot = model.snapshot else { throw CocoaError(.coderValueNotFound) }
        return Figures(snapshot: snapshot, histories: folder)
    }

    // MARK: Drawn without a window

    @MainActor static func write(_ view: some View, _ name: String, _ folder: URL, scale: CGFloat = 2) throws {
        let renderer = ImageRenderer(content: view); renderer.scale = scale
        guard let image = renderer.cgImage, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: folder.appendingPathComponent(name + ".png"))
    }
    static func quota(_ snapshot: QuotaSnapshot, _ service: String, current: Bool? = nil) -> ProviderQuota? {
        snapshot.providers.first { $0.baseProviderID == service && (current == nil || $0.account?.isCurrent == current) }
    }
    static func tokens(_ snapshot: QuotaSnapshot, _ activity: TokenActivity) -> TokenDays {
        activity.recent(sources: snapshot.providers.map { ($0.id, $0.baseProviderID) }, now: DemoFigures.now)
    }
    @MainActor static func widgets(_ snapshot: QuotaSnapshot, _ activity: TokenActivity, _ language: AppLanguage, _ folder: URL) throws {
        var snapshot = snapshot; let tokens = tokens(snapshot, activity); snapshot.tokens = tokens
        func framed(_ view: some View, _ family: WidgetFamily) -> some View {
            let size = SourceCard.base(family == .systemSmall ? .small : family == .systemMedium ? .medium : .large)
            return view.frame(width: size.width, height: size.height).background { WidgetCardBackground() }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        let sources: [(String, ProviderQuota?, WidgetFamily)] = [("widget-small", quota(snapshot, "engine-cursor"), .systemSmall), ("widget-medium", quota(snapshot, "claude-code"), .systemMedium),
                                                                 ("widget-large", quota(snapshot, "codex", current: true), .systemLarge)]
        for (name, provider, family) in sources {
            try write(framed(WidgetCardContent(provider: provider, tokens: tokens, family: family, language: language, renderingMode: .fullColor, now: DemoFigures.now), family), name, folder)
        }
        try write(framed(OverviewWidgetContent(snapshot: snapshot, family: .systemLarge, language: language, renderingMode: .fullColor, now: DemoFigures.now), .systemLarge), "widget-overview", folder)
    }
    /// On the display of a MacBook, and on an upright one for the page on a phone.
    @MainActor static func saver(_ snapshot: QuotaSnapshot, _ activity: TokenActivity, _ language: AppLanguage, _ width: CGFloat = 1512, _ height: CGFloat = 964) -> some View {
        var snapshot = snapshot; snapshot.tokens = tokens(snapshot, activity)
        var preferences = AmbientPreferences(); preferences.setLanguage(language, for: .screenSaver)
        return AmbientDisplay(snapshot: snapshot, preferences: preferences, now: DemoFigures.now, page: 0, preview: false, accelerated: false, allowsMotion: false)
            .frame(width: width, height: height).background(.black).environment(\.colorScheme, .dark)
    }
    @MainActor static func icon(_ snapshot: QuotaSnapshot, _ style: MenuBarIconStyle, _ language: AppLanguage, _ folder: URL) throws {
        try write(MenuBarStatusLabel(snapshot: snapshot, language: language, iconStyle: style).foregroundStyle(Color.black).frame(height: 18), "icon-\(style.rawValue)", folder, scale: 5)
    }

    // MARK: The panel under its menu bar

    /// Live glass cannot be drawn offscreen, so these stand in real windows behind all others for a moment. Only the windows themselves are photographed.
    @MainActor static func scenes(_ usual: QuotaSnapshot, _ low: QuotaSnapshot, _ switched: QuotaSnapshot, _ activity: TokenActivity, _ language: AppLanguage, _ folder: URL) async throws {
        func content(_ snapshot: QuotaSnapshot) -> MenuPanelContent { MenuPanelContent(snapshot: snapshot, now: DemoFigures.now) }
        // The panel leads with the account Codex is signed in to, as it does after "Follow the current Codex account" was chosen.
        func following(_ snapshot: QuotaSnapshot) -> QuotaSnapshot { var next = snapshot; next.platformPreferences?.providerDisplay = .init(heroProviderID: "codex"); return next }
        let low = following(low), switched = following(switched)
        guard let beta = content(low).rows.compactMap(\.source).first(where: { $0.isCurrentLogin == false }) else { throw CocoaError(.coderValueNotFound) }
        func others(_ snapshot: QuotaSnapshot) -> Set<String> { Set(content(snapshot).rows.compactMap(\.source).filter { $0.isCurrentLogin == false }.map(\.id)) }
        var pointed = MenuPanelNavigation(), asked = MenuPanelNavigation()
        asked.confirm(beta.id); pointed.confirm(beta.id); pointed.cancelConfirmation()
        typealias Scene = (String, QuotaSnapshot, MenuPanelNavigation, MenuPanelStatus, CGFloat)
        // One picture for each row that can be opened.
        let opened = content(usual).sourceIDs.enumerated().map { index, id -> Scene in
            var navigation = MenuPanelNavigation(); navigation.toggle(id)
            return ("menu-open-\(index + 1)", usual, navigation, .init(switchableIDs: others(usual)), 712)
        }
        let all: [Scene] = opened + [
            ("menu-rest", usual, .init(), .init(switchableIDs: others(usual)), 712),
            ("switch-rest", low, .init(), .init(switchableIDs: others(low)), 548), ("switch-pointed", low, pointed, .init(switchableIDs: others(low)), 548),
            ("switch-asked", low, asked, .init(switchableIDs: others(low)), 548),
            ("switch-busy", low, .init(), .init(switchingSourceID: beta.id, switchingStage: "Opening Codex…"), 548),
            ("switch-done", switched, .init(), .init(switchableIDs: others(switched), feedback: "Codex login saved and app reopened. Verify the signed-in account in Codex."), 548)]
        let windows = [("saver", show(saver(usual, activity, language))), ("saver-portrait", show(saver(usual, activity, language, 640, 1060)))] + all.map { name, snapshot, navigation, status, height -> (String, NSWindow) in
            (name, show(Desktop(snapshot: snapshot, language: language, navigation: navigation, status: status).frame(width: 520, height: height)))
        }
        try await Task.sleep(for: .milliseconds(1_500))
        let captures = try windows.map { name, window -> Process in
            let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-o", "-l\(window.windowNumber)", folder.appendingPathComponent(name + ".png").path]
            try process.run(); return process
        }
        for capture in captures {
            while capture.isRunning { try await Task.sleep(for: .milliseconds(20)) }
            guard capture.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
        }
        windows.forEach { $0.1.close() }
    }
    @MainActor static func show(_ view: some View) -> NSWindow {
        let hosting = NSHostingView(rootView: view), size = hosting.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: NSScreen.main!.visibleFrame.origin, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false; window.contentView = hosting
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.orderBack(nil)
        return window
    }

    // MARK: Figures of the time axis

    /// Hours count from now, so that the page can put today's dates to them.
    static func timeline(_ figures: Figures, _ activity: TokenActivity) throws {
        let now = DemoFigures.now, sources = figures.snapshot.providers.map { SourcePresentation($0, now: now) }
        func hours(_ date: Date) -> Double { (date.timeIntervalSince(now) / 3_600 * 100).rounded() / 100 }
        var turns: [String: [String: [QuotaCycle]]] = [:]
        for (source, quota) in zip(sources, figures.snapshot.providers) {
            guard let id = quota.products?.first?.id else { continue }
            let history = try JSONDecoder().decode(QuotaHistory.self, from: Data(contentsOf: figures.histories.appendingPathComponent(id + ".json")))
            turns[source.id] = QuotaCycle.turns(of: source, history: history, now: now)
        }
        func cycles(_ source: SourcePresentation) -> [QuotaCycle] { CycleLane.lanes(of: source, turns: turns[source.id] ?? [:]).first?.turns ?? [] }
        let rows = sources.enumerated().map { index, source -> [String: Any] in
            let lane = CycleLane.lanes(of: source, turns: turns[source.id] ?? [:])[0], window = lane.window!
            var row: [String: Any] = ["service": source.familyID, "title": source.title, "label": source.accountLabel ?? "", "left": window.remaining, "reset": hours(window.resetAt!), "days": window.duration! / 86_400]
            row["name"] = source.nickname; row["plan"] = source.plan; row["current"] = source.isCurrentLogin
            if case .runsOut(let date) = window.pace { row["empty"] = hours(date) }
            if let five = lane.fiveHour { row["five"] = five.remaining; row["fiveReset"] = five.notStarted ? nil : five.resetAt.map(hours) }
            if let resets = source.resets { row["cards"] = resets.cards.compactMap(\.expiresAt).map(hours) }
            row["logs"] = TokenLogs.engineIDs[DisplaySourceID.provider(of: source.familyID)] != nil
            row["turns"] = lane.turns.map { turn -> [String: Any] in
                let used = activity.usage(of: turn, source: source, cycles: lane.turns, others: sources.enumerated().filter { $0.offset != index }.map { ($0.element, cycles($0.element)) }, now: now)?.local
                // A reading every few hours is as fine as the page can show.
                let step = window.duration! / 3_600 > 200 ? 12.0 : 4.0, until = min(turn.end, now), count = max(1, Int((until.timeIntervalSince(turn.start) / 3_600 / step).rounded(.up)))
                let points = (0...count).map { index -> Double in ((turn.remaining(at: min(until, turn.start.addingTimeInterval(Double(index) * step * 3_600))) ?? 100) * 10).rounded() / 10 }
                var value: [String: Any] = ["start": hours(turn.start), "end": hours(turn.end), "step": step, "points": points]
                if let used { value["tokens"] = used.tokens; value["usd"] = (used.cost.usd * 100).rounded() / 100; value["estimated"] = used.isEstimated }
                return value
            }
            return row
        }
        let data = try JSONSerialization.data(withJSONObject: ["captured": ISO8601DateFormatter().string(from: now), "sources": rows], options: [.sortedKeys, .withoutEscapingSlashes])
        try data.write(to: output.appendingPathComponent("timeline.json"))
    }
}

/// A pale desktop in the colours of the website, with the end of a menu bar and the panel hanging from it.
private struct Desktop: View {
    let snapshot: QuotaSnapshot, language: AppLanguage, navigation: MenuPanelNavigation, status: MenuPanelStatus
    /// As the menu bar of macOS writes it.
    private var clock: String {
        let format = DateFormatter(); format.locale = Locale(identifier: language == .english ? "en_US" : language == .chinese ? "zh_CN" : "zh_TW")
        format.dateFormat = language == .english ? "EEE MMM d  h:mm a" : "M月d日 EEE  HH:mm"
        return format.string(from: DemoFigures.now)
    }
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Wallpaper()
            HStack(spacing: 14) {
                Text("Finder").font(.system(size: 13, weight: .semibold))
                Spacer()
                MenuBarStatusLabel(snapshot: snapshot, language: language).padding(.horizontal, 8).frame(height: 22).background(Color.black.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                Image(systemName: "wifi").font(.system(size: 13, weight: .medium))
                Text(clock).font(.system(size: 13, weight: .medium))
            }.padding(.horizontal, 16).frame(height: 30).background(Color.white.opacity(0.36))
            MenuPanelView(snapshot: snapshot, language: language, navigation: navigation, status: status, forceReducedMotion: true)
                .frame(width: MenuPanelMetrics.outerWidth).padding(.top, 34).padding(.trailing, 74)
        }.foregroundStyle(Color.black.opacity(0.85)).environment(\.colorScheme, .light)
    }
}
private struct Wallpaper: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.93, green: 0.91, blue: 0.86), Color(red: 0.80, green: 0.82, blue: 0.76)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(Color(red: 0.86, green: 0.77, blue: 0.58)).frame(width: 420).blur(radius: 60).offset(x: 170, y: -130)
            Circle().fill(Color(red: 0.62, green: 0.70, blue: 0.64)).frame(width: 460).blur(radius: 70).offset(x: -180, y: 230)
        }.clipped()
    }
}
