import AppKit
import SwiftUI
import WidgetKit
@testable import QuotaCore

/// The figures behind the interfaces one can operate on the website, and the pictures a browser without JavaScript shows in their place.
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
        let usual = try figures(), low = try figures(alpha: 6)
        try figures(usual, activity)
        for (folder, language) in languages {
            let target = output.appendingPathComponent(folder, isDirectory: true)
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            try widgets(usual.snapshot, activity, language, target)
            try await scenes(usual.snapshot, low.snapshot, activity, language, target)
        }
    }
    struct Figures { let snapshot: QuotaSnapshot, histories: URL }
    @MainActor static func figures(alpha: Double? = nil) throws -> Figures {
        let model = SnapshotController(onboardingPreview: true), folder = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-website-\(UUID().uuidString)")
        try DemoFigures.apply(to: model, histories: folder, alpha: alpha)
        guard let snapshot = model.snapshot else { throw CocoaError(.coderValueNotFound) }
        return Figures(snapshot: snapshot, histories: folder)
    }

    // MARK: Drawn without a window

    @MainActor static func write(_ view: some View, _ name: String, _ folder: URL, scale: CGFloat = 2) throws {
        let renderer = ImageRenderer(content: view); renderer.scale = scale
        guard let image = renderer.cgImage, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: folder.appendingPathComponent(name + ".png"))
    }
    static func tokens(_ snapshot: QuotaSnapshot, _ activity: TokenActivity) -> TokenDays {
        activity.recent(sources: snapshot.providers.map { ($0.id, $0.baseProviderID) }, now: DemoFigures.now)
    }
    @MainActor static func widgets(_ snapshot: QuotaSnapshot, _ activity: TokenActivity, _ language: AppLanguage, _ folder: URL) throws {
        var snapshot = snapshot; snapshot.tokens = tokens(snapshot, activity)
        let size = SourceCard.base(.large)
        try write(OverviewWidgetContent(snapshot: snapshot, family: .systemLarge, language: language, renderingMode: .fullColor, now: DemoFigures.now)
            .frame(width: size.width, height: size.height).background { WidgetCardBackground() }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)), "widget-overview", folder)
    }
    @MainActor static func saver(_ snapshot: QuotaSnapshot, _ activity: TokenActivity, _ language: AppLanguage) -> some View {
        var snapshot = snapshot; snapshot.tokens = tokens(snapshot, activity)
        var preferences = AmbientPreferences(); preferences.setLanguage(language, for: .screenSaver)
        return AmbientDisplay(snapshot: snapshot, preferences: preferences, now: DemoFigures.now, page: 0, preview: false, accelerated: false, allowsMotion: false)
            .frame(width: 1280, height: 720).background(.black).environment(\.colorScheme, .dark)
    }

    // MARK: The panel under its menu bar

    /// Live glass cannot be drawn offscreen, so these stand in real windows behind all others for a moment. Only the windows themselves are photographed.
    @MainActor static func scenes(_ usual: QuotaSnapshot, _ low: QuotaSnapshot, _ activity: TokenActivity, _ language: AppLanguage, _ folder: URL) async throws {
        // The panel leads with the account Codex is signed in to, as it does after "Follow the current Codex account" was chosen.
        var low = low; low.platformPreferences?.providerDisplay = .init(heroProviderID: "codex")
        func others(_ snapshot: QuotaSnapshot) -> [String] { MenuPanelContent(snapshot: snapshot, now: DemoFigures.now).rows.compactMap(\.source).filter { $0.isCurrentLogin == false }.map(\.id) }
        guard let beta = others(low).first else { throw CocoaError(.coderValueNotFound) }
        var asked = MenuPanelNavigation(); asked.confirm(beta)
        func desktop(_ snapshot: QuotaSnapshot, _ navigation: MenuPanelNavigation, _ height: CGFloat) -> NSWindow {
            show(Desktop(snapshot: snapshot, language: language, navigation: navigation, status: .init(switchableIDs: Set(others(snapshot)))).frame(width: 520, height: height))
        }
        let windows = [("saver", show(saver(usual, activity, language))), ("menu-rest", desktop(usual, .init(), 700)), ("switch-asked", desktop(low, asked, 548))]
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

    // MARK: Figures for the windows, cards and charts one can operate on the page

    /// Hours and days count from now, so that the page can put today's dates to them.
    static func figures(_ figures: Figures, _ activity: TokenActivity) throws {
        let now = DemoFigures.now, sources = figures.snapshot.providers.map { SourcePresentation($0, now: now) }
        func hours(_ date: Date) -> Double { (date.timeIntervalSince(now) / 3_600 * 100).rounded() / 100 }
        var turns: [String: [String: [QuotaCycle]]] = [:], short: [String: [QuotaCycle]] = [:]
        for (source, quota) in zip(sources, figures.snapshot.providers) {
            guard let id = quota.products?.first?.id else { continue }
            let history = try JSONDecoder().decode(QuotaHistory.self, from: Data(contentsOf: figures.histories.appendingPathComponent(id + ".json")))
            turns[source.id] = QuotaCycle.turns(of: source, history: history, now: now)
            if let five = source.windows.first(where: { $0.span == .fiveHour }) { short[source.id] = QuotaCycle.turns(of: source, history: history, now: now, withShort: true)[five.id] }
        }
        func cycles(_ source: SourcePresentation) -> [QuotaCycle] { CycleLane.lanes(of: source, turns: turns[source.id] ?? [:]).first?.turns ?? [] }
        let rows = sources.enumerated().map { index, source -> [String: Any] in
            let lane = CycleLane.lanes(of: source, turns: turns[source.id] ?? [:])[0], window = lane.window!
            var row: [String: Any] = ["service": source.familyID, "title": source.title, "label": source.accountLabel ?? "", "left": window.remaining, "reset": hours(window.resetAt!), "days": window.duration! / 86_400]
            row["name"] = source.nickname; row["plan"] = source.plan; row["current"] = source.isCurrentLogin
            if case .runsOut(let date) = window.pace { row["empty"] = hours(date) }
            if let five = lane.fiveHour { row["five"] = five.remaining; row["fiveReset"] = five.notStarted ? nil : five.resetAt.map(hours) }
            if let resets = source.resets { row["cards"] = resets.cards.compactMap(\.expiresAt).map(hours) }
            row["fiveTurns"] = (short[source.id] ?? []).map { turn -> [String: Any] in
                let until = min(turn.end, now), count = max(1, Int((until.timeIntervalSince(turn.start) / 900).rounded(.up)))
                return ["start": hours(turn.start), "end": hours(turn.end), "step": 0.25, "points": (0...count).map { ((turn.remaining(at: min(until, turn.start.addingTimeInterval(Double($0) * 900))) ?? 100) * 10).rounded() / 10 }]
            }
            if let usage = figures.snapshot.providers[index].usage {
                row["usage"] = ["total": usage.totalTokens ?? 0, "peak": usage.peakDailyTokens ?? 0, "week": (usage.dailyHistory ?? []).map(\.tokens)]
            }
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
        // Thousands of tokens a day, the last day is today.
        let days = TokenActivity.days(300, now: now, calendar: .current)
        let models = DemoFigures.models.map { service, name, _, rate -> [String: Any] in
            ["service": service, "name": name, "rate": rate, "days": days.map { day in Int(((Double(activity.logs[day.key]?[service]?[name] ?? 0)) / 1_000).rounded()) }]
        }
        let data = try JSONSerialization.data(withJSONObject: ["captured": ISO8601DateFormatter().string(from: now), "sources": rows, "models": models], options: [.sortedKeys, .withoutEscapingSlashes])
        try data.write(to: output.appendingPathComponent("demo.json"))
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
