import AppKit
import SwiftUI
import Combine
import QuotaCore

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
    private var observation: AnyCancellable?
    private var outsideMonitor: Any?
    private var localMonitor: Any?
    private var menuTracking = false
    /// When the press that closed the panel happened, in seconds since startup.
    private var closingPress: TimeInterval?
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
        GlobalHotKey.shared.action = { [weak self] in self?.toggle() }
        GlobalHotKey.shared.isActive = model.platform.showMenuBar && !model.onboardingPreview
        update()
    }
    private var visibleInMenuBar = true
    private func update() {
        guard let model else { return }
        if visibleInMenuBar != model.platform.showMenuBar {
            visibleInMenuBar = model.platform.showMenuBar
            GlobalHotKey.shared.isActive = visibleInMenuBar && !model.onboardingPreview
        }
        if !model.platform.showMenuBar {
            close()
            if let item { NSStatusBar.system.removeStatusItem(item); self.item = nil }
            return
        }
        if item == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.button?.setAccessibilityLabel("QuotaClock")
            item.button?.target = self; item.button?.action = #selector(statusItemClicked)
            item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
            self.item = item
        }
        let unconfigured = model.connectedSources.isEmpty
        let emptyLabel = AppText.value("No providers configured", model.preferences.effectiveMenuLanguage)
        item?.button?.title = ""
        item?.button?.toolTip = unconfigured ? emptyLabel : "QuotaClock"
        item?.button?.image = MenuBarStatusLabel(snapshot: unconfigured ? nil : model.snapshot, language: model.preferences.effectiveMenuLanguage, iconStyle: model.platform.effectiveMenuBarIconStyle(hasConfiguredProviders: !unconfigured), showValue: model.platform.menuBarShowValue, gaugeColor: model.platform.menuBarGaugeColor).statusImage
        item?.button?.setAccessibilityLabel(unconfigured ? "QuotaClock — \(emptyLabel)" : "QuotaClock")
        if panel?.isVisible == true { position() }
    }

    // MARK: Status item

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true { showContextMenu(); return }
        statusItemReleased(lastPress: ProcessInfo.processInfo.systemUptime
            - CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDown))
    }
    /// The system draws the menu bar, so pressing the icon counts as a press outside and has already
    /// closed an open panel. Releasing that same press must not open it again.
    private func statusItemReleased(lastPress: TimeInterval) {
        defer { closingPress = nil }
        if let closingPress, abs(lastPress - closingPress) < 0.1 { return }
        toggle()
    }
    private func pressedOutside(at time: TimeInterval) {
        guard !menuTracking else { return }
        closingPress = time
        close()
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
        add("Refresh", #selector(refreshAll), enabled: model?.refreshing == false && !switching)
        add("Check for Updates…", #selector(checkForUpdates), enabled: AppUpdater.shared.canCheckForUpdates)
        menu.addItem(.separator())
        add("Quit", #selector(quit), enabled: !switching)
        return menu
    }
    @objc private func openWindow() { showWindow() }
    @objc private func refreshAll() { if let model { Task { await model.refreshAll() } } }
    @objc private func checkForUpdates() { NSApp.activate(ignoringOtherApps: true); AppUpdater.shared.checkForUpdates() }
    @objc private func quit() { NSApp.terminate(nil) }
    private func showWindow(section: String? = nil) {
        close()
        NSApp.activate(ignoringOtherApps: true)
        model?.openSettings?()
        if let section { NotificationCenter.default.post(name: .init(section), object: nil) }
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
        let view = MenuPanelHostingView(rootView: MenuSnapshotView(model: model, actions: actions(model)).padding(menuShadowMargin))
        view.sizingOptions = []
        view.contentHeight = { [weak self] in self?.contentHeight ?? 0 }
        panel.contentView = view
        return panel
    }
    private func actions(_ model: SnapshotController) -> MenuPanelActions {
        MenuPanelActions(
            toggle: { model.menuNavigation.toggle($0) },
            refreshAll: { Task { await model.refreshAll() } },
            refresh: { model.refresh($0) },
            details: { [weak self] id in
                model.providerSetup.expandedID = id
                self?.showWindow(section: "QuotaClockShowProviderSettings")
            },
            feature: { model.featureSource($0) },
            requestSwitch: { model.menuNavigation.confirm($0) },
            cancelSwitch: { model.menuNavigation.cancelConfirmation() },
            confirmSwitch: { [weak self] id in
                model.menuNavigation.cancelConfirmation()
                guard let account = model.accounts.first(where: { $0.sourceID == id }) else { return }
                #if ONBOARDING_PREVIEW
                if let previewSwitchAccount = self?.previewSwitchAccount { previewSwitchAccount(account.id); return }
                #endif
                // Signing in again continues in the settings window.
                if !account.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch { self?.showWindow() }
                model.switchCodexAccount(account)
            },
            settings: { [weak self] in
                self?.showWindow(section: AppUpdater.shared.hasAvailableUpdate ? "QuotaClockShowGeneralSettings" : nil)
            },
            quit: { NSApp.terminate(nil) })
    }
    private var contentHeight: Double {
        guard let model, let panel else { return 0 }
        return MenuPanelLayout(content: MenuPanelContent(snapshot: model.snapshot), navigation: model.menuNavigation,
            detailed: model.platform.menuBarHeroLarge, available: panel.frame.height - menuShadowMargin * 2).height
    }
    @objc private func toggle() {
        guard let model, item != nil else { return }
        if panel?.isVisible == true { close(); return }
        let panel = self.panel ?? makePanel(model)
        self.panel = panel
        model.menuNavigation = .init()
        model.menuPresentationID += 1
        position()
        #if ONBOARDING_PREVIEW
        panel.becomesKeyOnlyIfNeeded = true; panel.orderFrontRegardless()
        #else
        panel.makeKeyAndOrderFront(nil)
        #endif
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            let time = event.timestamp
            Task { @MainActor in self?.pressedOutside(at: time) }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            guard let self, !self.menuTracking, let panel = self.panel else { return event }
            if event.type == .keyDown { return event.window === panel && self.handleKey(event) ? nil : event }
            if event.window === panel {
                guard !panel.containsContent(at: event.locationInWindow) else { return event }
                self.close(); return nil
            }
            if event.window != self.item?.button?.window { self.close() }
            return event
        }
    }
    private func handleKey(_ event: NSEvent) -> Bool {
        guard let model else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if modifiers == .command {
            switch event.charactersIgnoringModifiers {
            case "r": Task { await model.refreshAll() }
            case ",": showWindow()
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
        guard let button = item?.button, let window = button.window, let panel, let model else { return }
        var anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        var screen = window.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
        #if ONBOARDING_PREVIEW
        anchor = previewAnchor ?? anchor; screen = previewScreen ?? screen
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
    func previewPressOutside(at time: TimeInterval) { pressedOutside(at: time) }
    func previewReleaseOnIcon(lastPress: TimeInterval) { statusItemReleased(lastPress: lastPress) }
    #endif
    private func close() {
        panel?.orderOut(nil)
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor); self.outsideMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
    }
}
