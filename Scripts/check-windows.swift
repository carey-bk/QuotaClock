import AppKit
import SwiftUI
@testable import QuotaCore

/// The app's own window scenes, fed with a copy of this Mac's exported figures. Nothing is refreshed, saved or signed in.
@main struct CheckWindows: App {
    @StateObject private var model = Check.model
    var body: some Scene {
        Window("QuotaClock", id: AppNavigator.mainWindow) { QuotaClockRootView(model: model, flow: Check.flow) }
            .defaultSize(MainWindowView.defaultSize).windowResizability(.contentMinSize)
            .commands { AppCommands(model: model) }
    }
    init() {
        ThinScrollers.use()
        // Stays in the background unless asked, so it never catches keys meant for another app.
        NSApplication.shared.setActivationPolicy(Check.args.contains("--activate") ? .regular : .accessory)
        NSApplication.shared.appearance = NSAppearance(named: Check.args.contains("--dark") ? .darkAqua : .aqua)
        Task { @MainActor in await Check.run() }
    }
}

@MainActor enum Check {
    static let args = CommandLine.arguments
    static func option(_ name: String) -> String? { args.firstIndex(of: name).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } }
    static let flow: OnboardingController = {
        let flow = OnboardingController(persists: false)
        if !args.contains("--guide") { flow.finish() }
        return flow
    }()
    static let model: SnapshotController = {
        let model = SnapshotController(onboardingPreview: true)
        model.preferences.language = option("--language").flatMap(AppLanguage.init(rawValue:)) ?? .chinese
        model.preferences.appearance = args.contains("--dark") ? .dark : .light
        guard !args.contains("--empty") else { return model }
        do {
            let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/QuotaClock")
            let accounts = (try? JSONDecoder().decode([ProviderAccount].self, from: Data(contentsOf: support.appendingPathComponent("Accounts/accounts.json")))) ?? []
            var snapshot = try SnapshotStore(url: SnapshotLocations.saverExport()).read()
            model.platform = snapshot.platformPreferences ?? PlatformPreferences()
            model.accounts = accounts
            model.currentCodexIdentity = accounts.first { account in snapshot.providers.first { $0.id == account.sourceID }?.account?.isCurrent == true }?.identityKey
            for index in snapshot.providers.indices {
                let id = snapshot.providers[index].id
                snapshot.providers[index].accountLabel = id == "claude-code" ? AccountLabel.claude(desktop: true) : AccountLabel.masked(accounts.first { $0.sourceID == id }?.email)
            }
            if args.contains("--trouble") { trouble(&snapshot) }
            // The pool that is not the headline one runs low: compact cards must still show it.
            if args.contains("--low-pool"), let index = snapshot.providers.firstIndex(where: { $0.limits.count > 2 }) {
                for (limit, value) in [(2, 24.0), (3, 6.0)] where snapshot.providers[index].limits.indices.contains(limit) {
                    snapshot.providers[index].limits[limit].remainingPercentage = value
                }
            }
            model.snapshot = snapshot
            if args.contains("--extra") { extra(model) }
            // Histories are read from a copy, so the check can never write into the real ones.
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-check-windows-\(ProcessInfo.processInfo.processIdentifier)")
            try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
            // "--history folder" stands in for what this Mac has recorded, as for a source with many cycles.
            try? FileManager.default.copyItem(at: option("--history").map { URL(fileURLWithPath: $0) } ?? support.appendingPathComponent("History"), to: copy.appendingPathComponent("History"))
            model.coordinator = ProviderRefreshCoordinator(adapters: [], publisher: SnapshotPublisher(shared: SnapshotStore(url: copy.appendingPathComponent("a.json")), display: SnapshotStore(url: copy.appendingPathComponent("b.json"))),
                existing: snapshot, preferences: model.platform, history: QuotaHistoryStore(directory: copy.appendingPathComponent("History")), historyScope: { $0 == "claude-code.subscription" ? "desktop" : nil })
        } catch { print("No figures: \(error.localizedDescription)") }
        return model
    }()
    /// Sources this Mac may not have: several products, an engine's many fields, an own API and a paused account.
    private static func extra(_ model: SnapshotController) {
        let engine = ProviderEngineCatalog.all.first { $0.sources.count > 1 }?.productID
        for id in ["kimi.code", "kimi.api", engine].compactMap({ $0 }) { model.platform.enabledProducts.insert(id) }
        let api = GenericAPIConfiguration(name: "Example", baseURL: "https://api.example.com/v1", model: "example-1")
        model.customAPIs = [api]; model.platform.enabledProducts.insert(api.productID)
        if let account = model.accounts.last { model.platform.enabledProducts.remove(account.productID) }
    }
    /// Token counts saved as "claude.json" and so on stand in for the engine, which this check does not bundle.
    private struct SavedLogs: ProviderEngineTransport {
        let folder: URL
        func usage(provider: String) async throws -> Data { throw CocoaError(.featureUnsupported) }
        func cost(provider: String, days: Int) async throws -> Data? { try Data(contentsOf: folder.appendingPathComponent(provider + ".json")) }
    }
    static func loadActivity() async {
        guard let snapshot = model.snapshot else { return }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-activity-\(ProcessInfo.processInfo.processIdentifier).json")
        let folder = option("--logs").map { URL(fileURLWithPath: $0) }
        if folder == nil { try? FileManager.default.copyItem(at: TokenActivityStore.defaultURL, to: copy) }
        let store = TokenActivityStore(url: copy, transport: SavedLogs(folder: folder ?? copy))
        _ = await store.record(snapshot.providers)
        model.activity = folder == nil ? await store.current() : await store.readLogs(of: Set(snapshot.providers.map(\.baseProviderID)), olderThan: 0)
        try? FileManager.default.removeItem(at: copy)
    }
    /// A login that ended, figures that went stale and quotas that are nearly gone.
    private static func trouble(_ snapshot: inout QuotaSnapshot) {
        for (index, state) in [ProviderHealthState.authenticationRequired, .stale, .rateLimited].enumerated() where snapshot.providers.indices.contains(index) {
            let reason = ["Authentication required", "Request timed out", "Rate limited"][index]
            snapshot.providers[index].health = ProviderHealth(state: state, lastAttempt: .now, lastSuccess: .now.addingTimeInterval(-7_200), reason: reason, usingLastKnownGood: true)
        }
        for index in snapshot.providers.indices.dropFirst(3) {
            for limit in snapshot.providers[index].limits.indices { snapshot.providers[index].limits[limit].remainingPercentage = index % 2 == 0 ? 4 : 22 }
        }
    }

    private static func settle(_ milliseconds: Int = 700) async { try? await Task.sleep(for: .milliseconds(milliseconds)) }
    /// Polls instead of waiting a fixed time.
    private static func until(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<60 { if condition() { return true }; await settle(50) }
        return condition()
    }
    private static func isMain(_ window: NSWindow) -> Bool { window.identifier?.rawValue.hasPrefix(AppNavigator.mainWindow) == true }
    private static func isSettings(_ window: NSWindow) -> Bool { window.identifier?.rawValue.localizedCaseInsensitiveContains("settings") == true }
    /// macOS decides whether a program started from a terminal may come forward, so order is checked among the app's own windows.
    private static var front: NSWindow? { NSApp.orderedWindows.first { $0.isVisible && $0.canBecomeMain && !$0.isSheet } }
    /// Draws every window as the active one, so pictures show the selection and button colours whatever app is in front.
    static func drawAsActive() {
        let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
        for name in ["hasKeyAppearance", "hasMainAppearance", "_hasActiveAppearance", "_hasActiveAppearanceIgnoringKeyFocus"] {
            let selector = NSSelectorFromString(name)
            guard let method = class_getInstanceMethod(NSWindow.self, selector) else { continue }
            class_replaceMethod(NSWindow.self, selector, imp_implementationWithBlock(yes), method_getTypeEncoding(method))
        }
    }
    /// Presses a point of the front window, counted from its top left corner.
    private static func click(_ x: Double, _ y: Double) async {
        guard let window = front else { return }
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            if let event = NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: window.frame.height - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                              windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(event, atStart: false) }
        }
        await settle()
    }
    private static func capture(_ name: String) async {
        guard option("--only").map({ name.hasPrefix($0) }) ?? true else { return }
        await settle()
        guard let window = front else { print("No window for \(name)"); return }
        await picture(of: window.attachedSheet ?? window, name)
    }
    private static func picture(of window: NSWindow, _ name: String) async {
        let output = URL(fileURLWithPath: option("--output") ?? "build.noindex/redesign/windows", isDirectory: true)
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let file = output.appendingPathComponent(name + (args.contains("--dark") ? "-dark" : "") + ".png").path
        // The system now and then refuses a window that is still appearing, so a refused picture is tried again before falling back to in-process capture.
        for _ in 0..<2 {
            let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-o", "-l\(window.windowNumber)", file]
            do { try process.run() } catch { break }
            process.waitUntilExit()
            if process.terminationStatus == 0 { print(file, Int(window.frame.width), "x", Int(window.frame.height)); return }
            await settle(250)
        }
        if renderInProcess(window: window, to: file) {
            print(file, Int(window.frame.width), "x", Int(window.frame.height), "(in-process)")
            return
        }
        expect(false, "picture of \(name)")
    }
    private static func renderInProcess(window: NSWindow, to path: String) -> Bool {
        guard let view = window.contentView?.superview ?? window.contentView else { return false }
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return false }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return false }
        return (try? data.write(to: URL(fileURLWithPath: path))) != nil
    }
    /// Covers the screen for about a second each time, then ends the preview the way a key and a click do.
    private static func checkSaver() async {
        func preview() -> NSWindow? { NSApp.windows.first { $0.level == .screenSaver && $0.isVisible } }
        for (name, type) in [("key", NSEvent.EventType.keyDown), ("click", .leftMouseDown)] {
            SaverPreview.show(model)
            guard await until({ preview() != nil }), let window = preview() else { expect(false, "full-screen saver preview opens"); return }
            expect(NSScreen.screens.contains { $0.frame == window.frame }, "saver preview fills a whole screen")
            await settle(500)
            if type == .keyDown { await picture(of: window, "5-saver") }
            let event = type == .keyDown
                ? NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49)
                : NSEvent.mouseEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            if let event { window.sendEvent(event) }
            expect(await until { preview() == nil }, "a \(name) ends the saver preview")
            preview()?.orderOut(nil)
        }
    }
    // MARK: Sidebar

    /// How long the main thread was busy each time it woke up. A stretch longer than a frame is one the animation stood still for.
    private final class Stretches {
        private(set) var all: [Double] = []
        private var began: CFAbsoluteTime?, observer: CFRunLoopObserver?
        init() {
            let activities: CFRunLoopActivity = [.afterWaiting, .beforeWaiting]
            observer = CFRunLoopObserverCreateWithHandler(nil, activities.rawValue, true, .max) { [weak self] _, activity in
                guard let self else { return }
                if activity == .afterWaiting { began = CFAbsoluteTimeGetCurrent() } else if let from = began { all.append((CFAbsoluteTimeGetCurrent() - from) * 1_000); began = nil }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        }
        func take() -> [Double] { defer { all = [] }; return all }
        func stop() { if let observer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes) } }
    }
    /// Clicks the button at the top of the sidebar.
    private static func pressSidebarButton() -> Bool {
        guard let window = front, let button = window.toolbar?.items.first(where: { $0.itemIdentifier.rawValue.hasSuffix("toggleSidebar") })?.view, button.window === window else { return false }
        let point = button.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return false }
            NSApp.postEvent(event, atStart: false)
        }
        return true
    }
    /// What the sidebar leaves to the page.
    private static func room(in window: NSWindow) -> CGFloat {
        func sidebar(_ view: NSView?) -> NSSplitView? { view as? NSSplitView ?? view?.subviews.lazy.compactMap { sidebar($0) }.first }
        guard let split = sidebar(window.contentView?.superview), let first = split.arrangedSubviews.first, !split.isSubviewCollapsed(first), !first.isHidden else { return window.frame.width }
        return window.frame.width - first.frame.maxX
    }
    /// Pulls the divider to the right, or back when it can go no further, and lets go. The page follows at every step.
    private static func drag(_ window: NSWindow) async {
        let from = window.frame.width - room(in: window), way: CGFloat = from > 270 ? -6 : 6, y = window.frame.height / 2, before = SteadyPages.last ?? 0
        func post(_ type: NSEvent.EventType, _ x: CGFloat) {
            if let event = NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(event, atStart: false) }
        }
        var widths: [Int] = []
        // Posted from elsewhere, as the split view keeps the main thread to itself while it is dragged.
        let steps = Task.detached {
            for step in 0...8 { await MainActor.run { post(step == 0 ? .leftMouseDown : .leftMouseDragged, from + CGFloat(step) * way); widths.append(Int(SteadyPages.last ?? 0)) }; try? await Task.sleep(for: .milliseconds(40)) }
            await MainActor.run { post(.leftMouseUp, from + 8 * way) }
        }
        await steps.value; await settle(300)
        let last = SteadyPages.last ?? 0
        expect(abs(last - room(in: window)) < 1 && abs(last - before) > 20, "the page follows the divider: \(widths), then \(Int(last)) of \(Int(room(in: window)))")
    }
    /// "--sidebar 6" hides and shows the sidebar so often on every kind of page and tells how long the main thread was held up.
    static func checkSidebar(_ rounds: Int) async {
        var pages: [(String, AppNavigator.Destination)] = [("overview", .overview)]
        if let id = model.connectedSources.first { pages.append(("source", .source(id))) }
        pages.append(("settings", .settings(.general)))
        for (name, page) in pages where option("--page").map({ $0 == name }) ?? true {
            AppNavigator.shared.destination = page; await settle(1_200)
            let watch = Stretches(); var frames: [Double] = []
            for _ in 0..<rounds * 2 {
                _ = watch.take(); guard pressSidebarButton() else { expect(false, "the sidebar's button can be pressed"); return }
                await settle(900)
                frames += watch.take()
            }
            // Two clicks in a row turn the sidebar around on its way. The page must end up with the room there is.
            if name != "settings", let window = front {
                let width = window.frame.width
                for (clicks, pause) in [(2, 120), (3, 60), (1, 0)] {
                    for _ in 0..<clicks { _ = pressSidebarButton(); await settle(pause) }
                    await settle(1_000); let room = room(in: window)
                    expect(abs((SteadyPages.last ?? 0) - room) < 1, "\(name) fits after \(clicks) quick click(s): \(Int(SteadyPages.last ?? 0)) of \(Int(room))")
                    expect(window.frame.width == width, "the window keeps its width: \(Int(window.frame.width))")
                }
                if room(in: window) < window.frame.width { await drag(window) }
            }
            watch.stop(); let long = frames.filter { $0 > 1_000 / 60 }.sorted(by: >)
            print(name.padding(toLength: 9, withPad: " ", startingAt: 0), String(format: "busy %4.0f ms a time, longest %3.0f ms, over a frame %.1f times a time", frames.reduce(0, +) / Double(rounds * 2), long.first ?? frames.max() ?? 0, Double(long.count) / Double(rounds * 2)),
                  "[" + long.prefix(8).map { String(format: "%.0f", $0) }.joined(separator: " ") + "]")
        }
    }

    private static func expect(_ condition: Bool, _ message: String) { print(condition ? "ok   \(message)" : "FAIL \(message)"); if !condition { failures += 1 } }
    private static var failures = 0

    static func run() async {
        await loadActivity()
        let navigator = AppNavigator.shared, tall = option("--height").flatMap(Double.init)
        drawAsActive(); navigator.comesForward = args.contains("--activate")
        _ = await until { front != nil }
        navigator.showMain(.overview)
        expect(await until { front.map(isMain) == true }, "main window opens")
        if args.contains("--guide") {
            for step in OnboardingStep.allCases {
                await capture("0-guide-\(step.position + 1)")
                if step == .connection {
                    // The guide opens the same dialog as the main window, at the step of the chosen service.
                    navigator.addService(.codex); expect(await until { front?.attachedSheet != nil }, "the guide opens the dialog"); await capture("0-guide-add")
                    navigator.addingService = false; _ = await until { front?.attachedSheet == nil }
                }
                if step != OnboardingStep.allCases.last {
                    flow.move(1, reducedMotion: true)
                    expect(await until { !flow.transitioning && flow.progress.step.position == step.position + 1 }, "guide goes on to step \(step.position + 2)")
                }
            }
            navigator.destination = .settings(.general); flow.finish(); await settle(900)
            expect(navigator.destination == .overview, "the guide leads to the overview")
            if option("--only")?.hasPrefix("0-") == true { print(failures == 0 ? "PASS" : "FAIL"); exit(failures == 0 ? 0 : 1) }
        }
        let wide = option("--width").flatMap(Double.init)
        if let front, tall != nil || wide != nil, let screen = NSScreen.screens.max(by: { $0.visibleFrame.height < $1.visibleFrame.height }) {
            // The largest screen, as a low one would cut the window short.
            front.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 20, y: screen.visibleFrame.minY + 10))
            front.setContentSize(NSSize(width: wide ?? 1020, height: tall ?? 720))
        }
        if let rounds = option("--sidebar").flatMap(Int.init) { await settle(800); await checkSidebar(rounds); exit(failures == 0 ? 0 : 1) }
        // "--click" operates the overview when only that is photographed.
        if option("--only")?.hasPrefix("1-") == true {
            await settle()
            for point in (option("--click") ?? "").split(separator: ";").map({ $0.split(separator: ",").compactMap { Double($0) } }) where point.count == 2 { await click(point[0], point[1]) }
            // "--rest 5,-30" shows the card for row 5 thirty hours ago, "--rest 5,ring" and "--rest 5,ticket" those of the marks beside the name,
            // and "--rest usage,3;activity,10" the days so long ago in the other two charts.
            for rest in option("--rest")?.split(separator: ";") ?? [] { NotificationCenter.default.post(name: CyclesCard.rest, object: rest.split(separator: ",").map(String.init)) }
        }
        await capture("1-overview")
        for (index, id) in model.connectedSources.enumerated() {
            navigator.destination = .source(id)
            // "--settings" shows the dialog over the page.
            if args.contains("--settings") { await settle(); navigator.editingSource = true; expect(await until { front?.attachedSheet != nil }, "the settings of source \(index) open as a dialog") }
            // "--click 10,20;30,40 --type text" operates the one page that is being photographed.
            if let points = option("--click"), option("--only") == "2-source-\(index)" {
                await settle()
                for point in points.split(separator: ";").map({ $0.split(separator: ",").compactMap { Double($0) } }) where point.count == 2 { await click(point[0], point[1]) }
                if let typed = option("--type") {
                    let editor = front?.firstResponder as? NSTextView
                    expect(editor != nil, "the click puts the cursor into the field")
                    editor?.selectAll(nil); editor?.insertText(typed, replacementRange: NSRange(location: NSNotFound, length: 0)); editor?.insertNewline(nil); await settle()
                    // The preview keeps its first snapshot, so the name is looked up where it is saved.
                    expect(model.platform.preference(id).nickname == typed, "Return saves the nickname")
                }
            }
            if option("--only") == "2-source-\(index)" {
                await settle()
                for rest in option("--rest")?.split(separator: ";") ?? [] { NotificationCenter.default.post(name: CyclesCard.rest, object: rest.split(separator: ",").map(String.init)) }
            }
            await capture("2-source-\(index)")
            if args.contains("--settings") { navigator.editingSource = false; _ = await until { front?.attachedSheet == nil } }
        }
        navigator.addService(); expect(await until { front?.attachedSheet != nil }, "adding a service opens the dialog"); await capture("3-add")
        navigator.addingService = false; _ = await until { front?.attachedSheet == nil }
        front?.close()
        expect(await until { front == nil }, "main window closes, the app goes on")
        for page in SettingsPage.allCases {
            navigator.showSettings(page)
            expect(await until { front.map(isMain) == true && navigator.destination == .settings(page) }, "settings open on \(page.rawValue)")
            await capture("4-settings-\(page.rawValue)")
        }
        if args.contains("--saver") { await checkSaver() }
        navigator.showMain(.overview)
        expect(await until { front.map(isMain) == true && navigator.destination == .overview }, "main window returns to overview from settings")
        front?.miniaturize(nil); _ = await until { NSApp.windows.contains { isMain($0) && $0.isMiniaturized } }
        navigator.showMain()
        expect(await until { front.map(isMain) == true }, "a minimised window returns")
        print(failures == 0 ? "PASS" : "\(failures) failure(s)")
        if !args.contains("--stay") { exit(failures == 0 ? 0 : 1) }
    }
}
