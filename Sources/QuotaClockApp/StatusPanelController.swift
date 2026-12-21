import AppKit
import SwiftUI
import Combine
import OSLog
import QuotaCore

private let panelLog = Logger(subsystem: "com.quotaclock", category: "panel")

private final class StatusGlassPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func sendEvent(_ event: NSEvent) {
        // A gap between cards or the toolbar still belongs to the menu. Route wheel
        // and momentum events to the list once, independent of the hit view.
        if event.type == .scrollWheel, containsContent(at: event.locationInWindow), let contentView {
            func scrollView(in view: NSView) -> NSScrollView? {
                if let scroll = view as? NSScrollView { return scroll }
                return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
            }
            scrollView(in: contentView)?.scrollWheel(with: event)
            return
        }
        super.sendEvent(event)
    }
    /// False in the shadow margin and in the empty space under the panel's content.
    func containsContent(at location: NSPoint) -> Bool {
        guard let contentView else { return false }
        return contentView.hitTest(contentView.superview?.convert(location, from: nil) ?? location) != nil
    }
}

/// Transparent room around the menu content, so card shadows fade out instead of
/// being cut off at the window edge. Clicks there fall through to the app behind.
private let menuShadowMargin: CGFloat = 18

/// The window is as tall as the screen allows, so only the current content takes clicks.
private final class MenuPanelHostingView<Content: View>: NSHostingView<Content> {
    var contentHeight: () -> Double = { 0 }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let content = CGRect(x: menuShadowMargin, y: menuShadowMargin, width: MenuPanelMetrics.outerWidth, height: contentHeight())
        guard content.contains(local) else { return nil }
        return super.hitTest(point) ?? self
    }
}

@MainActor final class StatusPanelController: NSObject {
    private weak var model: SnapshotController?
    private var item: NSStatusItem?
    private var panel: StatusGlassPanel?
    private let presence = MenuPanelPresence()
    private var observation: AnyCancellable?
    private var outsideMonitor: Any?
    private var localMonitor: Any?
    private var menuTracking = false
    /// When a press outside last closed the panel, in seconds since startup.
    private var closedByPress: TimeInterval?
    /// Longest time between a press that closed the panel and the icon's action for the same click.
    private static let sameClick: TimeInterval = 0.35
    private var menuObservations: [AnyCancellable] = []
    #if ONBOARDING_PREVIEW
    var previewSwitchAccount: ((UUID) -> Void)?
    var previewAnchor: NSRect?
    var previewScreen: NSRect?
    #endif
    init(model: SnapshotController) {
        self.model = model
        super.init()
        observation = model.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.update() }
        }
        menuObservations = [
            NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification).sink { [weak self] _ in self?.menuTracking = true },
            NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification).sink { [weak self] _ in self?.menuTracking = false }
        ]
        #if !ONBOARDING_PREVIEW
        menuObservations.append(
            NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification).sink { [weak self] note in
                guard let self, let panel = self.panel, note.object as AnyObject? === panel, !self.menuTracking else { return }
                self.close()
            }
        )
        #endif
        GlobalHotKey.shared.action = { [weak self] in self?.toggle() }
        GlobalHotKey.shared.isActive = model.platform.showMenuBar && !model.onboardingPreview
        update()
    }
    private var visibleInMenuBar = true
    private struct StatusLabelKey: Equatable {
        let unconfigured: Bool
        let indicator: MenuBarIndicator
        let language: AppLanguage
        let iconStyle: MenuBarIconStyle
        let showValue: Bool
        let gaugeColor: MenuBarGaugeColor
        let details: MenuBarDetails?
    }
    private var lastStatusKey: StatusLabelKey?
    private var nextMinute: Task<Void, Never>?
    deinit {
        nextMinute?.cancel()
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        if let item { NSStatusBar.system.removeStatusItem(item) }
    }
    private func update() {
        guard let model else { return }
        if visibleInMenuBar != model.platform.showMenuBar {
            visibleInMenuBar = model.platform.showMenuBar
            GlobalHotKey.shared.isActive = visibleInMenuBar && !model.onboardingPreview
        }
        if !model.platform.showMenuBar {
            close(); nextMinute?.cancel()
            if let item { NSStatusBar.system.removeStatusItem(item); self.item = nil; lastStatusKey = nil }
            return
        }
        if item == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.button?.setAccessibilityLabel("QuotaClock")
            item.button?.target = self; item.button?.action = #selector(statusItemClicked)
            item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
            self.item = item
            lastStatusKey = nil
        }
        let unconfigured = model.connectedSources.isEmpty
        let language = model.preferences.effectiveMenuLanguage
        let iconStyle = model.platform.effectiveMenuBarIconStyle(hasConfiguredProviders: !unconfigured)
        let indicator = MenuBarIndicator(snapshot: unconfigured ? nil : model.snapshot)
        let details = iconStyle == .detailed ? MenuBarDetails(snapshot: model.snapshot) : nil
        let key = StatusLabelKey(unconfigured: unconfigured, indicator: indicator, language: language,
                                 iconStyle: iconStyle, showValue: model.platform.menuBarShowValue,
                                 gaugeColor: model.platform.menuBarGaugeColor, details: details)
        keepCounting(until: details?.changesAt)
        if key != lastStatusKey {
            lastStatusKey = key
            let emptyLabel = AppText.value("No providers configured", language)
            let liveSummary = unconfigured ? emptyLabel : details.map { summary($0, of: indicator, language) } ?? "\(indicator.providerName) \(indicator.text)"
            item?.button?.title = ""
            item?.button?.toolTip = liveSummary
            item?.button?.image = MenuBarStatusLabel(snapshot: unconfigured ? nil : model.snapshot, language: language, iconStyle: iconStyle, showValue: model.platform.menuBarShowValue, gaugeColor: model.platform.menuBarGaugeColor).statusImage
            item?.button?.setAccessibilityLabel("QuotaClock — \(liveSummary)")
        }
        if panel?.isVisible == true { position() }
    }

    /// Draws the countdown anew when its minute is over. Nothing runs while nothing counts down.
    private func keepCounting(until date: Date?) {
        nextMinute?.cancel()
        guard let date else { return }
        nextMinute = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(max(1, date.timeIntervalSinceNow + 0.2)), tolerance: .seconds(3)) } catch { return }
            self?.update()
        }
    }
    private func summary(_ details: MenuBarDetails, of indicator: MenuBarIndicator, _ language: AppLanguage) -> String {
        var parts = [indicator.providerName + " " + details.value]
        if let reset = details.resetAt { parts.append(String(format: AppText.value("Resets in %@", language), QuotaFormat.countdown(to: reset))) }
        if let weekly = details.weekly { parts.append(AppText.value("Weekly quota", language) + " " + QuotaFormat.percentage(weekly * 100)) }
        return parts.joined(separator: " · ")
    }

    // MARK: Status item

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true { showContextMenu(); return }
        iconClicked(at: ProcessInfo.processInfo.systemUptime)
    }
    /// The system draws the menu bar and passes a click on the icon on in its own way: depending on the macOS
    /// version the press comes as a press outside, or is replayed together with the release (macOS 27).
    /// So a press on the icon never closes the panel, and a panel that the same click closed stays closed.
    private func iconClicked(at time: TimeInterval) {
        defer { closedByPress = nil }
        if let closedByPress, (0..<Self.sameClick).contains(time - closedByPress) {
            panelLog.notice("icon clicked: closed by the same click, stays closed")
            return
        }
        toggle()
    }
    private func pressedOutside(_ location: NSPoint, at time: TimeInterval, source: String) {
        guard !menuTracking else { return }
        // A little larger than the icon: the system's highlight is, and a press may touch the screen edge.
        if iconFrame?.insetBy(dx: -6, dy: -6).contains(location) == true {
            panelLog.notice("press on the icon (\(source, privacy: .public)): left to the icon")
            return
        }
        panelLog.notice("press outside (\(source, privacy: .public)): closing")
        closedByPress = time
        close()
    }
    private var iconFrame: NSRect? {
        #if ONBOARDING_PREVIEW
        if let previewAnchor { return previewAnchor }
        #endif
        guard let button = item?.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }
    private func showContextMenu() {
        guard let button = item?.button else { return }
        close()
        button.highlight(true)
        contextMenu().popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 6), in: button)
        button.highlight(false)
    }
    private func contextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let language = model?.preferences.effectiveMenuLanguage ?? .english
        func add(_ title: String, _ action: Selector, enabled: Bool = true) {
            let entry = NSMenuItem(title: AppText.value(title, language), action: action, keyEquivalent: "")
            entry.target = self; entry.isEnabled = enabled; menu.addItem(entry)
        }
        let switching = model?.switchingAccountID != nil
        add("Open QuotaClock", #selector(openWindow))
        add("Settings…", #selector(openSettings))
        add("Refresh", #selector(refreshAll), enabled: model?.refreshing == false && !switching)
        add("Check for Updates…", #selector(checkForUpdates), enabled: AppUpdater.shared.canCheckForUpdates)
        menu.addItem(.separator())
        add("Quit", #selector(quit), enabled: !switching)
        return menu
    }
    @objc private func openWindow() { showWindow() }
    @objc private func openSettings() { showSettings() }
    @objc private func refreshAll() { if let model { Task { await model.refreshAll() } } }
    @objc private func checkForUpdates() { NSApp.activate(ignoringOtherApps: true); AppUpdater.shared.checkForUpdates() }
    @objc private func quit() { NSApp.terminate(nil) }
    private func showWindow(_ destination: AppNavigator.Destination? = nil) {
        close()
        AppNavigator.shared.showMain(destination)
    }
    private func showSettings() {
        close()
        AppNavigator.shared.showSettings(AppUpdater.shared.hasAvailableUpdate ? .about : nil)
    }

    // MARK: Panel

    private func makePanel(_ model: SnapshotController) -> StatusGlassPanel {
        let panel = StatusGlassPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        // Input coverage comes from the content's own fill; the rest of the window stays clear.
        // Leave ignoresMouseEvents unset: assigning even false makes clear pixels take clicks.
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu; panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.setAccessibilityLabel("QuotaClock")
        let view = MenuPanelHostingView(rootView: MenuSnapshotView(model: model, presence: presence, actions: actions(model)).padding(menuShadowMargin))
        view.sizingOptions = []
        view.contentHeight = { [weak self] in self?.contentHeight ?? 0 }
        panel.contentView = view
        return panel
    }
    private func actions(_ model: SnapshotController) -> MenuPanelActions {
        MenuPanelActions(
            toggle: { [weak model] in model?.menuNavigation.toggle($0) },
            refreshAll: { [weak model] in Task { await model?.refreshAll() } },
            refresh: { [weak model] in model?.refresh($0) },
            details: { [weak self] id in self?.showWindow(.source(id)) },
            feature: { [weak model] in model?.featureSource($0) },
            requestSwitch: { [weak model] in model?.menuNavigation.confirm($0) },
            cancelSwitch: { [weak model] in model?.menuNavigation.cancelConfirmation() },
            confirmSwitch: { [weak self, weak model] id in
                guard let model else { return }
                model.menuNavigation.cancelConfirmation()
                guard let account = model.accounts.first(where: { $0.sourceID == id }) else { return }
                #if ONBOARDING_PREVIEW
                if let previewSwitchAccount = self?.previewSwitchAccount { previewSwitchAccount(account.id); return }
                #endif
                // Signing in again continues in the main window.
                if !account.switchOption(currentIdentity: model.currentIdentity(of: account)).canSwitch { self?.showWindow(.source(id)) }
                model.switchCodexAccount(account)
            },
            openMain: { [weak self] in self?.showWindow(.overview) },
            settings: { [weak self] in self?.showSettings() },
            quit: { NSApp.terminate(nil) })
    }
    private var contentHeight: Double {
        guard let model, let panel else { return 0 }
        return MenuPanelLayout(content: MenuPanelContent(snapshot: model.snapshot), navigation: model.menuNavigation,
            detailed: model.platform.menuBarHeroLarge, available: panel.frame.height - menuShadowMargin * 2).height
    }
    @objc private func toggle() {
        guard let model, item != nil else { return }
        if panel?.isVisible == true { panelLog.notice("toggle: closing"); close(); return }
        panelLog.notice("toggle: opening")
        let panel = self.panel ?? makePanel(model)
        self.panel = panel
        model.menuNavigation = .init()
        model.menuPresentationID += 1
        presence.isOpen = true
        model.catchUp()
        position()
        #if ONBOARDING_PREVIEW
        panel.becomesKeyOnlyIfNeeded = true; panel.orderFrontRegardless()
        #else
        panel.makeKeyAndOrderFront(nil)
        #endif
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            // Called on the main thread. The close must not be queued behind the icon's own action.
            MainActor.assumeIsolated { self?.pressedOutside(NSEvent.mouseLocation, at: ProcessInfo.processInfo.systemUptime, source: "global") }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            guard let self, !self.menuTracking, let panel = self.panel else { return event }
            if event.type == .keyDown { return event.window === panel && self.handleKey(event) ? nil : event }
            if event.window === panel {
                guard !panel.containsContent(at: event.locationInWindow) else { return event }
                self.close(); return nil
            }
            // A replayed press on the icon may name another window, so its place decides, not its window.
            if event.window == nil || event.window != self.item?.button?.window {
                self.pressedOutside(NSEvent.mouseLocation, at: ProcessInfo.processInfo.systemUptime, source: "local")
            }
            return event
        }
    }
    private func handleKey(_ event: NSEvent) -> Bool {
        guard let model else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if modifiers == .command {
            switch event.charactersIgnoringModifiers {
            case "r": Task { await model.refreshAll() }
            case ",": showSettings()
            default: return false
            }
            return true
        }
        guard modifiers.isEmpty else { return false }
        let key: MenuPanelNavigation.Key
        switch event.keyCode {
        case 126: key = .up
        case 125: key = .down
        case 124: key = .expand
        case 36, 76: key = .toggle
        case 123: key = .collapse
        case 53: key = .escape
        default: return false
        }
        // Work on a copy, so one key press publishes at most one change.
        var navigation = model.menuNavigation
        let outcome = navigation.press(key, in: MenuPanelContent(snapshot: model.snapshot).sourceIDs)
        if navigation != model.menuNavigation { model.menuNavigation = navigation }
        if outcome == .closePanel { close() }
        return outcome != .ignored
    }
    private func position() {
        guard let anchor = iconFrame, let window = item?.button?.window, let panel, let model else { return }
        guard var screen = (window.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else { return }
        #if ONBOARDING_PREVIEW
        screen = previewScreen ?? screen
        #endif
        let frame = MenuPanelLayout.frame(anchor: anchor, screen: screen, alignment: model.platform.menuBarAlignment)
            .insetBy(dx: -menuShadowMargin, dy: -menuShadowMargin)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }
    #if ONBOARDING_PREVIEW
    var previewPanel: NSPanel? { panel }
    /// The content rectangle in screen coordinates, without shadows or the empty part of the window.
    var previewContentFrame: NSRect? {
        guard let panel, panel.isVisible else { return nil }
        let height = contentHeight
        return NSRect(x: panel.frame.minX + menuShadowMargin, y: panel.frame.maxY - menuShadowMargin - height,
                      width: MenuPanelMetrics.outerWidth, height: height)
    }
    var previewContextMenu: NSMenu { contextMenu() }
    func previewToggle() { toggle() }
    func previewPress(_ location: NSPoint, at time: TimeInterval) { pressedOutside(location, at: time, source: "check") }
    func previewIconAction(at time: TimeInterval) { iconClicked(at: time) }
    #endif
    private func close() {
        panel?.orderOut(nil)
        presence.isOpen = false
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor); self.outsideMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
    }
}
