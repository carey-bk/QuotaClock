import AppKit
import SwiftUI
@testable import QuotaCore

/// The app's own window scenes, fed with a copy of this Mac's exported figures. Nothing is refreshed, saved or signed in.
/// Goes on without a window, as the app does.
private final class CheckDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationDidFinishLaunching(_ notification: Notification) { if !CommandLine.arguments.contains("--sheets-block") { QuittableSheets.use() } }
    func applicationWillTerminate(_ notification: Notification) { print("ok   the app quits\nPASS") }
}
@main struct CheckWindows: App {
    @NSApplicationDelegateAdaptor(CheckDelegate.self) private var delegate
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
        // "--demo" shows made-up accounts and figures only, for pictures that are published.
        if args.contains("--demo") {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-demo-\(ProcessInfo.processInfo.processIdentifier)"), histories = folder.appendingPathComponent("History")
            do { try DemoFigures.apply(to: model, histories: histories) } catch { print("No figures: \(error)"); exit(1) }
            model.coordinator = ProviderRefreshCoordinator(adapters: [], publisher: SnapshotPublisher(shared: SnapshotStore(url: folder.appendingPathComponent("a.json")), display: SnapshotStore(url: folder.appendingPathComponent("b.json"))),
                existing: model.snapshot, preferences: model.platform, history: QuotaHistoryStore(directory: histories), historyScope: { _ in nil })
            return model
        }
        do {
            let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/QuotaClock")
            // The saved accounts of Codex and Claude Code, without their logins.
            let accounts = ["Accounts", "ClaudeAccounts"].flatMap { (try? JSONDecoder().decode([ProviderAccount].self, from: Data(contentsOf: support.appendingPathComponent($0 + "/accounts.json")))) ?? [] }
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
            if args.contains("--spending") { try spending(&snapshot, in: copy.appendingPathComponent("History/deepseek.api.json")); model.snapshot = snapshot }
            // The figures do not tell whose they are, which the app keeps histories apart by. The newest history of a product is the one of its login now.
            let folder = copy.appendingPathComponent("History")
            let kept = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).sorted {
                let dates = [$0, $1].map { (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast }; return dates[0] > dates[1]
            }.map { $0.deletingPathExtension().lastPathComponent }
            let scope: @Sendable (String) -> String? = { id in kept.contains(id) ? nil : kept.first { $0.hasPrefix(id + "@") }.map { String($0.dropFirst(id.count + 1)) } }
            model.coordinator = ProviderRefreshCoordinator(adapters: [], publisher: SnapshotPublisher(shared: SnapshotStore(url: copy.appendingPathComponent("a.json")), display: SnapshotStore(url: copy.appendingPathComponent("b.json"))),
                existing: snapshot, preferences: model.platform, history: QuotaHistoryStore(directory: copy.appendingPathComponent("History")), historyScope: scope)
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
    /// Two months of a balance that is used, paid into twice and gone unread for a while. Only the copy of the histories is written to.
    private static func spending(_ snapshot: inout QuotaSnapshot, in file: URL) throws {
        let amounts: [Double] = [0.4, 1.1, 0, 0.7, 2.3, 0.2, 0, 0.9, 1.6, 0.5, 3.1, 0.3, 0, 0.8], now = Date.now, start = Calendar.current.startOfDay(for: now)
        var balance = 38.0, history = QuotaHistory()
        for ago in (0..<60).reversed() {
            for hour in 0..<24 {
                let at = start.addingTimeInterval(Double(hour - ago * 24) * 3_600)
                if at >= now { break }
                if hour >= 10, hour < 20 { balance -= amounts[ago % amounts.count] / 10 }
                if ago == 41 && hour == 9 { balance += 20 }; if ago == 12 && hour == 15 { balance += 10 }
                if (24...26).contains(ago) { continue }
                let meter = Meter(id: "balance.CNY", displayName: "Balance", kind: .balance, value: Decimal((balance * 100).rounded() / 100), currency: "CNY", updatedAt: at, reliability: .officialPublicAPI)
                _ = history.record(ProductQuota(id: "deepseek.api", providerID: "deepseek", displayName: "DeepSeek API", meters: [meter], at: at), at: at)
            }
        }
        try JSONEncoder().encode(history).write(to: file)
        guard let index = snapshot.providers.firstIndex(where: { $0.id == "deepseek" }) else { return }
        let value = Decimal((balance * 100).rounded() / 100), split = [BalanceAmount(currency: "CNY", total: value, granted: 5, toppedUp: value - 5)]
        var provider = snapshot.providers[index]; provider.balances = split
        provider.products = provider.products?.map { product in
            var product = product; product.balances = split
            product.meters = product.meters.map { meter in var meter = meter; if meter.kind == .balance { meter.value = value }; return meter }
            return product
        }
        snapshot.providers[index] = provider
    }
    /// Token counts saved as "claude.json" and so on stand in for the engine, which this check does not bundle.
    private struct SavedLogs: ProviderEngineTransport {
        let folder: URL
        func usage(provider: String) async throws -> Data { throw CocoaError(.featureUnsupported) }
        func cost(provider: String, days: Int) async throws -> Data? { try Data(contentsOf: folder.appendingPathComponent(provider + ".json")) }
    }
    static func loadActivity() async {
        if args.contains("--demo") { model.activity = DemoFigures.activity(); return }
        guard let snapshot = model.snapshot else { return }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-activity-\(ProcessInfo.processInfo.processIdentifier).json")
        let folder = option("--logs").map { URL(fileURLWithPath: $0) }
        if folder == nil { try? FileManager.default.copyItem(at: TokenActivityStore.defaultURL, to: copy) }
        let store = TokenActivityStore(url: copy, transport: SavedLogs(folder: folder ?? copy))
        _ = await store.record(snapshot.providers)
        if folder == nil { _ = await store.readLogs(of: ["deepseek"], olderThan: 0) }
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
    private static func click(_ x: Double, _ y: Double, in other: NSWindow? = nil) async {
        guard let window = other ?? front else { return }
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

    /// One gesture of two fingers at a place in the window, with the way it goes on by itself afterwards.
    private static func swipe(_ x: Double, _ y: Double, dx: Int32, dy: Int32, steps: Int) async {
        guard let window = front, let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGEventSetWindowLocation") else { return }
        // An event made by hand names its window and its place in there by itself, as this one may lie behind others.
        let put = unsafeBitCast(symbol, to: (@convention(c) (CGEvent, CGPoint) -> Void).self)
        func send(_ phase: Int64, _ momentum: Int64, _ dx: Int32, _ dy: Int32) async {
            guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0) else { return }
            event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1); event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
            event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
            event.setIntegerValueField(CGEventField(rawValue: 51)!, value: Int64(window.windowNumber)); put(event, CGPoint(x: x, y: y))
            if let event = NSEvent(cgEvent: event) { NSApp.postEvent(event, atStart: false) }
            await settle(8)
        }
        await send(1, 0, dx, dy)
        for _ in 0..<steps { await send(2, 0, dx, dy) }
        await send(4, 0, 0, 0); await send(0, 1, dx / 2, dy / 2)
        for _ in 0..<steps / 2 { await send(0, 2, dx / 3, dy / 3) }
        await send(0, 3, 0, 0); await settle(200)
    }
    /// Two fingers that move apart (more than 1) or together, seen as one gesture. Returns whether such an event could be made.
    @discardableResult private static func pinch(_ x: Double, _ y: Double, by factor: Double, steps: Int) async -> Bool {
        guard let window = front, let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGEventSetWindowLocation") else { return false }
        let put = unsafeBitCast(symbol, to: (@convention(c) (CGEvent, CGPoint) -> Void).self)
        for step in 0...steps + 1 {
            guard let event = CGEvent(source: nil), let type = CGEventType(rawValue: 29) else { return false }
            event.type = type
            event.setIntegerValueField(CGEventField(rawValue: 110)!, value: 8)
            event.setIntegerValueField(CGEventField(rawValue: 132)!, value: step == 0 ? 1 : step > steps ? 4 : 2)
            event.setDoubleValueField(CGEventField(rawValue: 113)!, value: step == 0 || step > steps ? 0 : pow(factor, 1 / Double(steps)) - 1)
            event.setIntegerValueField(CGEventField(rawValue: 51)!, value: Int64(window.windowNumber)); put(event, CGPoint(x: x, y: y))
            guard let made = NSEvent(cgEvent: event), made.type == .magnify else { return false }
            NSApp.postEvent(made, atStart: false); await settle(8)
        }
        await settle(150); return true
    }
    private static func footprint() -> Int {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        _ = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return Int(info.phys_footprint / 1_048_576)
    }
    /// Pinching brings the days closer around the fingers, ends at both limits, and the button leads back.
    static func checkPinches(_ rounds: Int) async {
        AppNavigator.shared.destination = .overview; await settle(1_500)
        guard let window = front, let scroll = scrollView(in: window.contentView) else { expect(false, "the overview scrolls"); return }
        let x = 640.0, y = 480.0, top = scroll.contentView.bounds.minY
        await swipe(x, y, dx: 3, dy: 0, steps: 4); let usual = CycleSlide.days; await swipe(x, y, dx: -3, dy: 0, steps: 4)
        expect(await pinch(x, y, by: 2, steps: 20), "a pinch can be made"); let closer = CycleSlide.days
        expect(abs(closer - usual / 2) < 0.2, String(format: "fingers apart show fewer days: %.1f instead of %.1f", closer, usual)); await capture("5-pinch-closer")
        let middle = CycleSlide.middle
        await pinch(x, y, by: 0.5, steps: 20); await pinch(x, y, by: 2, steps: 20)
        expect(abs(CycleSlide.middle.timeIntervalSince(middle)) < 1_800, "and lead to the same place again")
        expect(scroll.contentView.bounds.minY == top, "the page stays where it is")
        await pinch(x, y, by: 30, steps: 30); expect(abs(CycleSlide.days - 2) < 0.01, String(format: "not closer than %.1f days", CycleSlide.days)); await capture("5-pinch-closest")
        await pinch(x, y, by: 0.01, steps: 40); let widest = CycleSlide.days
        expect(widest >= usual && widest <= 60.01, String(format: "not wider than %.1f days", widest)); await capture("5-pinch-widest")
        await pinch(x, 60, by: 3, steps: 5); expect(CycleSlide.days == widest, "a pinch outside the chart leaves it alone")
        let watch = Stretches(); var frames: [Double] = []; _ = watch.take()
        for round in 0..<rounds {
            await pinch(x, y, by: round % 2 == 0 ? 12 : 1.0 / 12, steps: 60); let taken = watch.take(); frames += taken
            if args.contains("--frames") { print("round \(round):", taken.enumerated().filter { $0.element > 14 }.map { "\($0.offset)/\(taken.count): \(Int($0.element))" }.joined(separator: ", ")) }
        }
        let long = frames.filter { $0 > 1_000 / 60 }.sorted(by: >)
        print(String(format: "pinches: busy %.1f ms a step, longest %.1f ms, over a frame %d times in %d steps", frames.reduce(0, +) / Double(rounds * 62), frames.max() ?? 0, long.count, rounds * 62) + "; " + long.prefix(6).map { String(format: "%.0f", $0) }.joined(separator: " "))
        await settle(2_000); let before = footprint(); await pinch(x, y, by: 100, steps: 10); await settle(2_000)
        print("memory: \(before) MB with all days, \(footprint()) MB with two")
        await pinch(x, y, by: 4, steps: 10); _ = watch.take()
        let home = (option("--home") ?? "").split(separator: ",").compactMap { Double($0) }; if home.count == 2 { await click(home[0], home[1]) }; await settle(700); frames = watch.take(); watch.stop()
        expect(abs(CycleSlide.days - usual) < 0.01 && abs(CycleSlide.shown) < 1, String(format: "the button restores %.1f days around now, longest frame %.1f ms", CycleSlide.days, frames.max() ?? 0)); await capture("5-pinch-home")
        print(failures == 0 ? "PASS" : "\(failures) failure(s)")
    }
    /// The chart takes gestures that go sideways and leaves the others to the page.
    static func checkSwipes(_ rounds: Int) async {
        AppNavigator.shared.destination = .overview; await settle(1_500)
        guard let window = front, let scroll = scrollView(in: window.contentView) else { expect(false, "the overview scrolls"); return }
        func top() -> CGFloat { scroll.contentView.bounds.minY }
        let x = 700.0, y = 480.0, start = top()
        await swipe(x, y, dx: 6, dy: 1, steps: 12); let back = CycleSlide.shown
        expect(back > 20, "a swipe to the right shows earlier days: \(Int(back)) points"); expect(top() == start, "the page stays where it is")
        await swipe(x, y, dx: 1, dy: -6, steps: 12)
        expect(CycleSlide.shown == back, "an upright gesture leaves the chart alone"); expect(top() > start + 20, "and scrolls the page: \(Int(top() - start)) points")
        await swipe(x, y, dx: 0, dy: 8, steps: 24)
        await swipe(x, 60, dx: 8, dy: 0, steps: 6); expect(CycleSlide.shown == back, "a swipe outside the chart leaves it alone")
        await swipe(x, y, dx: 60, dy: 0, steps: 30); let end = CycleSlide.shown; await swipe(x, y, dx: 60, dy: 0, steps: 4)
        expect(CycleSlide.shown == end, "it ends at the first day there is: \(Int(end)) points")
        await swipe(x, y, dx: -60, dy: 0, steps: 40); expect(CycleSlide.shown < 0, "and shows the days ahead: \(Int(CycleSlide.shown)) points")
        let watch = Stretches(); _ = watch.take(); var frames: [Double] = []
        for round in 0..<rounds { await swipe(x, y, dx: round % 2 == 0 ? 5 : -5, dy: 0, steps: 60); frames += watch.take() }
        watch.stop(); let long = frames.filter { $0 > 1_000 / 60 }.sorted(by: >)
        print(String(format: "swipes: busy %.1f ms a step, longest %.1f ms, over a frame %d times in %d steps", frames.reduce(0, +) / Double(rounds * 90), frames.max() ?? 0, long.count, rounds * 90))
    }
    private static func scrollView(in view: NSView?) -> NSScrollView? {
        guard let view else { return nil }
        if let scroll = view as? NSScrollView, scroll.frame.width > 400, scroll.documentView.map({ $0.frame.height > scroll.frame.height }) == true { return scroll }
        return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }

    private static func expect(_ condition: Bool, _ message: String) { print(condition ? "ok   \(message)" : "FAIL \(message)"); if !condition { failures += 1 } }
    private static var failures = 0

    /// The window comes back as large as it was left, also with the sidebar hidden or on another page.
    private static func checkReopening() async {
        let navigator = AppNavigator.shared
        func size() -> NSSize { front?.frame.size ?? .zero }
        func reopen(_ what: String, _ open: () -> Void) async {
            let before = size()
            front?.close(); _ = await until { front == nil }; await settle(700)
            open(); _ = await until { front.map(isMain) == true }; await settle(900)
            expect(abs(size().width - before.width) < 1 && abs(size().height - before.height) < 1, "\(what): \(Int(before.width))x\(Int(before.height)) comes back as \(Int(size().width))x\(Int(size().height))")
        }
        await settle(900)
        await reopen("closed and opened") { navigator.showMain(.overview) }
        await reopen("a second time") { navigator.showMain() }
        await reopen("on the settings") { navigator.showSettings(.about) }
        navigator.destination = .overview; await settle()
        NSApp.sendAction(#selector(NSSplitViewController.toggleSidebar(_:)), to: nil, from: nil); await settle(900)
        await reopen("with a hidden sidebar") { navigator.showMain(.overview) }
        front?.setContentSize(NSSize(width: 1100, height: 860)); await settle()
        await reopen("after another size") { navigator.showMain(.overview) }
        navigator.addService(); _ = await until { front?.attachedSheet != nil }; await settle(700)
        navigator.addingService = false; _ = await until { front?.attachedSheet == nil }; await settle()
        await reopen("after a dialog") { navigator.showMain(.overview) }
        front?.miniaturize(nil); await settle(1_200); navigator.showMain(); await settle(1_200)
        expect(abs(size().width - 1100) < 1, "minimised and back: \(Int(size().width))")
        print(failures == 0 ? "PASS" : "\(failures) failure(s)")
    }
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
        if args.contains("--reopen") { await checkReopening(); exit(failures == 0 ? 0 : 1) }
        if let rounds = option("--sidebar").flatMap(Int.init) { await settle(800); await checkSidebar(rounds); exit(failures == 0 ? 0 : 1) }
        if let rounds = option("--swipes").flatMap(Int.init) { await settle(800); await checkSwipes(rounds); exit(failures == 0 ? 0 : 1) }
        if let rounds = option("--pinches").flatMap(Int.init) { await settle(800); await checkPinches(rounds); exit(failures == 0 ? 0 : 1) }
        if args.contains("--quit") {
            navigator.addService(); expect(await until { front?.attachedSheet != nil }, "a dialog is open"); await settle(900)
            NSApp.terminate(nil); await settle(1_500)
            expect(false, "the dialog keeps the app from quitting"); exit(1)
        }
        // "--click" operates the overview when only that is photographed.
        if option("--only")?.hasPrefix("1-") == true {
            await settle()
            for point in (option("--click") ?? "").split(separator: ";").map({ $0.split(separator: ",").compactMap { Double($0) } }) where point.count == 2 { await click(point[0], point[1]) }
            // "--rest 5,-30" shows the card for row 5 thirty hours ago, "--rest 5,ring" and "--rest 5,ticket" those of the marks beside the name,
            // and "--rest usage,3;activity,10" the days so long ago in the other two charts. "--rest slide,-96" moves the chart four days back,
            // and "--rest late,9;late,2;late,0" lets the cycles arrive one after the other, those of the first sources last.
            for rest in option("--rest")?.split(separator: ";") ?? [] {
                NotificationCenter.default.post(name: CyclesCard.rest, object: rest.split(separator: ",").map(String.init))
                if rest.hasPrefix("late") { await settle(700) }
            }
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
        // The whole list with every mark, a screen at a time.
        if option("--only") == "3-list" {
            navigator.addService(); _ = await until { front?.attachedSheet != nil }; await settle(900)
            if let scroll = scrollView(in: front?.attachedSheet?.contentView), let height = scroll.documentView?.frame.height {
                for (index, top) in stride(from: 0, to: height, by: scroll.contentView.bounds.height).enumerated() {
                    scroll.contentView.scroll(to: NSPoint(x: 0, y: min(top, height - scroll.contentView.bounds.height))); scroll.reflectScrolledClipView(scroll.contentView); await settle(300)
                    await capture("3-list-\(index)")
                }
            }
            navigator.addingService = false; _ = await until { front?.attachedSheet == nil }
        }
        // Going on to a service and back again: the dialog follows what it holds, and the cursor is where to type.
        if option("--only") == nil || option("--only") == "3-steps" {
            navigator.addService(); _ = await until { front?.attachedSheet != nil }; await settle(900)
            await click(200, 165, in: front?.attachedSheet)
            expect(await until { (front?.attachedSheet?.frame.height ?? 999) < 450 }, "a chosen service makes the dialog as small as its step"); await settle(600)
            expect(front?.attachedSheet?.firstResponder is NSTextView, "the cursor is in the first field"); await capture("3-steps-1")
            await click(31, 34, in: front?.attachedSheet)
            expect(await until { (front?.attachedSheet?.frame.height ?? 0) > 590 }, "the way back leads to the whole list"); await settle(600); await capture("3-steps-2")
            navigator.addingService = false; _ = await until { front?.attachedSheet == nil }
        }
        // Codex with a login of this Mac that is not listed yet, while someone signs in, and after that failed.
        if option("--only").map({ $0 == "3-codex" }) ?? true {
            let accounts = model.accounts, identity = model.currentCodexIdentity
            model.currentCodexIdentity = "another"
            navigator.addService(.codex); _ = await until { front?.attachedSheet != nil }; await capture("3-codex-local")
            model.accountFeedback = "Request timed out"; await capture("3-codex-problem")
            navigator.addingService = false; _ = await until { front?.attachedSheet == nil }
            model.currentCodexIdentity = nil; model.accountFeedback = nil; model.signingIn = true
            navigator.addService(.codex); _ = await until { front?.attachedSheet != nil }; await capture("3-codex-signing"); model.signingIn = false
            navigator.addingService = false; _ = await until { front?.attachedSheet == nil }
            model.accounts = accounts; model.currentCodexIdentity = identity
        }
        // Every kind of second step; "--empty" offers the services that are connected on this Mac as well.
        let steps: [(String, AddServiceView.Step)] = [("codex", .codex), ("claude", .claudeAccount), ("custom", .custom)] + ["claude-code", "antigravity", "gemini", "deepseek", "kimi", "glm", "bailian", "engine-grok", "engine-openrouter"].map { ($0, .service($0)) }
        for (name, step) in steps where option("--only").map({ "3-add-\(name)".hasPrefix($0) || $0.hasPrefix("3-add-\(name)") }) ?? true {
            navigator.addService(step); expect(await until { front?.attachedSheet != nil }, "the step for \(name) opens"); await capture("3-add-\(name)")
            navigator.addingService = false; _ = await until { front?.attachedSheet == nil }
        }
        front?.close()
        expect(await until { front == nil }, "main window closes, the app goes on")
        for page in SettingsPage.allCases {
            navigator.showSettings(page)
            expect(await until { front.map(isMain) == true && navigator.destination == .settings(page) }, "settings open on \(page.rawValue)")
            if option("--only") == "4-settings-\(page.rawValue)", let points = option("--click") {
                await settle()
                for point in points.split(separator: ";").map({ $0.split(separator: ",").compactMap { Double($0) } }) where point.count == 2 { await click(point[0], point[1]) }
                if let typed = option("--type"), let sheet = front?.attachedSheet { (sheet.firstResponder as? NSTextView)?.insertText(typed, replacementRange: NSRange(location: 0, length: 0)); await settle(4_000) }
                // "--then 510,20;470,200" goes on inside the dialog that is open now.
                for point in (option("--then") ?? "").split(separator: ";").map({ $0.split(separator: ",").compactMap { Double($0) } }) where point.count == 2 { await click(point[0], point[1], in: front?.attachedSheet); await settle(1_500) }
            }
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
