import AppKit
import Carbon.HIToolbox
import SwiftUI
import QuotaCore

/// Drives the production panel with synthetic key presses and clicks. Data is made up; nothing is
/// stored, fetched or switched. Only --key takes the keyboard from the app in front, for two seconds:
/// glass looks different in the key window.
/// Usage: check-menu-panel.sh [--english] [--dark] [--many | --key] [--output folder]
@main struct MenuPanelCheck {
    @MainActor static var model: SnapshotController!
    @MainActor static var controller: StatusPanelController!
    static let arguments = CommandLine.arguments
    static func option(_ name: String) -> String? { arguments.firstIndex(of: name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } }

    @MainActor static func main() throws {
        _ = NSApplication.shared; NSApp.setActivationPolicy(.accessory)
        NSApp.appearance = NSAppearance(named: arguments.contains("--dark") ? .darkAqua : .aqua)
        model = SnapshotController(onboardingPreview: true)
        model.preferences.language = arguments.contains("--english") ? .english : .chinese
        model.preferences.selectSurfaceLanguage(.appLanguage)
        model.accounts = ["Alpha", "Beta", "Linked"].enumerated().map { index, name in
            ProviderAccount(signature: name, identityKey: "fixture-\(name)", connection: index == 2 ? .currentSession : .independent)
        }
        model.currentCodexIdentity = model.accounts[0].identityKey
        let services = arguments.contains("--many") ? ["claude-code", "antigravity", "deepseek"] + (1...40).map { "api-\($0)" } : ["claude-code", "antigravity", "deepseek"]
        model.platform.enabledProducts = Set(model.accounts.map(\.productID) + ["claude-code.subscription", "antigravity.subscription", "deepseek.api"])
        model.platform.connectionOrder = model.accounts.map(\.sourceID) + services
        model.platform.providerDisplay = .init(heroProviderID: "codex")
        let accounts = model.accounts.enumerated().map { index, account -> ProviderQuota in
            var value = quota(account.sourceID, "Codex", [69, 42, 8][index], 76)
            value.account = account.presentation(currentIdentity: model.currentCodexIdentity)
            value.bankResetCount = 2 - index; value.bankResetExpiresAt = .now.addingTimeInterval(700_000)
            value.accountLabel = AccountLabel.masked("\(account.signature.lowercased())@example.com")
            var product = ProductMigration.product(value)
            product.id = account.productID; product.providerID = account.providerID; product.account = value.account; product.accountLabel = value.accountLabel
            value.products = [product]
            return value
        }
        model.snapshot = QuotaSnapshot(generatedAt: .now, providers: accounts + services.enumerated().map { quota($1, $1, Double(90 - $0 * 5), 60) })
        model.snapshot?.platformPreferences = model.platform
        controller = StatusPanelController(model: model)
        let screen = NSScreen.main!.visibleFrame
        controller.previewAnchor = NSRect(x: screen.midX, y: screen.maxY, width: 32, height: 22)
        controller.previewScreen = screen
        Task { @MainActor in
            do { try await run(); print("PASS") } catch { print("FAIL: \(error)"); exit(1) }
            NSApp.terminate(nil)
        }
        NSApp.run()
    }
    @MainActor static func quota(_ id: String, _ name: String, _ short: Double, _ long: Double) -> ProviderQuota {
        var value = ProviderQuota(id: id, displayName: name, planName: "Plus",
            limits: [.init(id: "5h", displayName: "5h", remainingPercentage: short, resetAt: .now.addingTimeInterval(9000), isPrimary: true),
                     .init(id: "week", displayName: "Weekly", remainingPercentage: long, resetAt: .now.addingTimeInterval(400_000))], lastUpdated: .now)
        value.health = .init(state: .healthy, lastSuccess: .now)
        return value
    }

    struct Failure: Error, CustomStringConvertible { let description: String }
    static func expect(_ condition: Bool, _ message: String) throws { if condition { print("ok  \(message)") } else { throw Failure(description: message) } }
    static func settle(_ milliseconds: Int = 450) async throws { try await Task.sleep(for: .milliseconds(milliseconds)) }
    @MainActor static func press(_ code: UInt16, _ characters: String = "", _ flags: NSEvent.ModifierFlags = []) async throws {
        let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: controller.previewPanel!.windowNumber, context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!
        NSApp.postEvent(event, atStart: false)
        try await settle(60)
    }
    /// Coordinates count from the top left of the panel's content.
    @MainActor static func click(_ x: Double, _ y: Double) async throws {
        let panel = controller.previewPanel!, content = controller.previewContentFrame!
        let point = NSPoint(x: content.minX + x - panel.frame.minX, y: content.maxY - y - panel.frame.minY)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            NSApp.postEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!, atStart: false)
            try await settle(40)
        }
    }
    @MainActor static func capture(_ name: String, screen: CGRect? = nil) throws {
        guard let folder = option("--output") else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        let target = screen.map { "-R\(Int($0.minX)),\(Int($0.minY)),\(Int($0.width)),\(Int($0.height))" } ?? "-l\(controller.previewPanel!.windowNumber)"
        process.arguments = ["-x", "-o", target, "\(folder)/\(name).png"]
        try process.run(); process.waitUntilExit()
    }
    @MainActor static func run() async throws {
        typealias M = MenuPanelMetrics
        controller.previewToggle(); try await settle(700)
        let content = MenuPanelContent(snapshot: model.snapshot), ids = content.sourceIDs
        let closed = controller.previewContentFrame!, panel = controller.previewPanel!
        if arguments.contains("--key") {
            panel.becomesKeyOnlyIfNeeded = false; panel.makeKey(); try await settle()
            try expect(panel.isKeyWindow, "the panel can take the keyboard")
            controller.previewToggle(); controller.previewToggle(); panel.makeKey(); try await settle(800)
            // Glass looks different in the key window, and a window capture leaves out what lies behind it.
            // Photograph the screen instead, entirely covered by a backdrop of our own.
            for (name, colors) in [("wallpaper", [Color(red: 0.16, green: 0.30, blue: 0.52), Color(red: 0.82, green: 0.50, blue: 0.36)]), ("white", [.white, .white])] {
                let backdrop = NSWindow(contentRect: panel.frame, styleMask: .borderless, backing: .buffered, defer: false)
                backdrop.isReleasedWhenClosed = false
                backdrop.contentView = NSHostingView(rootView: LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                backdrop.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue - 1)
                backdrop.orderFrontRegardless(); try await settle(600)
                let content = controller.previewContentFrame!.insetBy(dx: -18, dy: -18).intersection(panel.frame)
                try capture("key-\(name)", screen: CGRect(x: content.minX, y: NSScreen.screens[0].frame.maxY - content.maxY, width: content.width, height: content.height))
                backdrop.orderOut(nil)
            }
            return
        }
        if arguments.contains("--many") {
            try expect(abs(closed.height - (panel.frame.height - 36)) < 1, "many sources fill the available height")
            for _ in ids { try await press(125) }
            try await settle(); try capture("many")
            try expect(model.menuNavigation.selectedID == ids.last, "arrow keys reach the last source")
            return
        }
        // Where clicks go.
        let gap = NSPoint(x: closed.midX, y: closed.maxY - M.margin - M.cardHeight - M.spacing / 2)
        try expect(NSWindow.windowNumber(at: gap, belowWindowWithWindowNumber: 0) == panel.windowNumber, "a gap between cards belongs to the panel")
        try expect(NSWindow.windowNumber(at: NSPoint(x: closed.midX, y: closed.minY - 60), belowWindowWithWindowNumber: 0) != panel.windowNumber, "empty space below passes clicks through")
        try capture("rest")
        // Keyboard.
        try await press(125); try await press(125)
        try expect(model.menuNavigation.selectedID == ids[1], "down arrow selects the second row")
        try await press(36); try await settle()
        try expect(model.menuNavigation.expandedID == ids[1], "Return opens it")
        let open = controller.previewContentFrame!
        try expect(open.maxY == closed.maxY && open.height == closed.height + M.cardHeight + M.actionsHeight + M.insetGap * 2 - M.rowHeight, "the panel grows downwards by the opened card")
        try capture("open")
        try await press(123); try expect(model.menuNavigation.expandedID == nil && panel.isVisible, "left arrow collapses it")
        try await press(124); try await press(53); try expect(model.menuNavigation.expandedID == nil && panel.isVisible, "the first Esc collapses")
        try await press(53); try expect(!panel.isVisible, "the second Esc closes")
        // Pointer. Rows start below the featured card, the headings and the group title.
        controller.previewToggle(); try await settle(700)
        try expect(model.menuNavigation == MenuPanelNavigation(), "reopening starts fresh")
        let firstRow = M.margin + M.cardHeight + M.spacing + M.listPadding + M.headingsHeight + M.groupHeight + M.rowHeight / 2
        try await click(200, firstRow); try await settle()
        try expect(model.menuNavigation.expandedID == ids[0], "a click opens the first account")
        try await click(200, firstRow); try await settle()
        try expect(model.menuNavigation.expandedID == nil, "a click on the open card closes it")
        // Switching, with a fixture in place of the real account switch.
        var switched: UUID?
        controller.previewSwitchAccount = { id in switched = id; model.switchingAccountID = id; model.accountSwitchStage = "Closing Codex…" }
        try await click(M.margin + M.listPadding + 18, firstRow); try await settle()
        try expect(model.menuNavigation.confirmingID == ids[0], "the switch button asks first")
        try capture("confirm")
        try await press(36); try expect(switched == nil && model.menuNavigation.confirmingID == ids[0], "Return does not confirm")
        let buttons = firstRow - M.rowHeight / 2 + M.insetGap + M.confirmHeight / 2
        try await click(M.width - 40, buttons); try await settle(300)
        try expect(switched == model.accounts[1].id, "Switch starts the switch for that account")
        try capture("switching")
        model.switchingAccountID = nil; model.accountSwitchStage = nil; model.accountSwitchFeedback = "Codex login switched."
        try await settle(300); try capture("switched")
        // Empty space, when a click does reach the window.
        try await click(100, controller.previewContentFrame!.height + 80)
        try expect(!panel.isVisible, "a click outside the content closes the panel")
        // A click on the icon: macOS 27 replays the press a few milliseconds before the action, as a press in no known window.
        let start = ProcessInfo.processInfo.systemUptime, icon = NSPoint(x: controller.previewAnchor!.midX, y: controller.previewAnchor!.midY)
        func clickIcon(_ time: TimeInterval, held: TimeInterval = 0.01, at place: NSPoint? = nil) async throws {
            if panel.isVisible { controller.previewPress(place ?? icon, at: start + time) }
            controller.previewIconAction(at: start + time + held); try await settle(200)
        }
        try await clickIcon(0); try expect(panel.isVisible, "a click on the icon opens the panel")
        try await clickIcon(1); try expect(!panel.isVisible, "a second click on the icon closes it and leaves it closed")
        try await clickIcon(1.2); try expect(panel.isVisible, "a quick third click opens it again")
        try await clickIcon(3, held: 2); try expect(!panel.isVisible, "a long press on the icon closes it too")
        try await clickIcon(6)
        // The icon on another display: its place is not known, the press still closes the panel just before the action.
        try await clickIcon(7, at: NSPoint(x: icon.x - 900, y: icon.y)); try expect(!panel.isVisible, "a click on the icon of another display closes it")
        try await clickIcon(8)
        controller.previewPress(NSPoint(x: icon.x - 900, y: icon.y - 300), at: start + 9); try expect(!panel.isVisible, "a click elsewhere closes it")
        try await clickIcon(10); try expect(panel.isVisible, "after a click elsewhere, one click on the icon opens it")
        controller.previewToggle()
        // The global shortcut, registered for this check only and triggered without a real key press.
        let hotKey = GlobalHotKey.shared; hotKey.isActive = true; defer { hotKey.clear() }
        hotKey.record(GlobalShortcut(keyCode: 20, modifiers: [.command, .shift], characters: "3")!)
        try expect(hotKey.shortcut == nil && hotKey.problem != nil, "a macOS shortcut is refused: \(hotKey.problem ?? "-")")
        let shortcut = GlobalShortcut(keyCode: 80, modifiers: [.control, .option, .command], characters: nil)!
        hotKey.record(shortcut); try expect(hotKey.shortcut == shortcut && hotKey.problem == nil, "\(shortcut.label) registers")
        var taken: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(shortcut.keyCode), shortcut.carbonModifiers, EventHotKeyID(signature: 1, id: 9), GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &taken)
        try expect(status != noErr, "the combination is held exclusively")
        var event: EventRef?
        CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, EventAttributes(kEventAttributeNone), &event)
        SendEventToEventTarget(event, GetEventDispatcherTarget()); try await settle()
        try expect(panel.isVisible, "pressing it opens the panel")
        SendEventToEventTarget(event, GetEventDispatcherTarget()); try await settle(200)
        try expect(!panel.isVisible, "pressing it again closes the panel")
        print("menu: " + controller.previewContextMenu.items.map { $0.isSeparatorItem ? "—" : $0.title }.joined(separator: " | "))
    }
}
