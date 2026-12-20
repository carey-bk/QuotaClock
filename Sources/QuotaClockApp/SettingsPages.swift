import ServiceManagement
import SwiftUI
import QuotaCore

/// Embedded settings sub-page inside the unified main window.
/// Everything that belongs to one source lives with that source in the sidebar.
struct SettingsView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject var navigator = AppNavigator.shared
    @ObservedObject private var updater = AppUpdater.shared
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private static let tabs: [(page: SettingsPage, title: String, symbol: String)] = [
        (.general, "General", "gearshape"),
        (.menuBar, "Menu Bar", "menubar.rectangle"),
        (.alerts, "Alerts", "bell"),
        (.surfaces, "Widgets and Screen Saver", "display"),
        (.about, "About", "info.circle")
    ]
    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider().opacity(0.6)
            Form {
                if let error = model.error {
                    Section {
                        HStack(alignment: .firstTextBaseline) {
                            Label(t(error), systemImage: "exclamationmark.triangle").textSelection(.enabled)
                            Spacer()
                            Button(t("Done")) { model.error = nil }
                        }
                    }
                }
                switch navigator.settingsPage {
                case .general: GeneralSettings(model: model)
                case .menuBar: MenuBarSettings(model: model)
                case .alerts: AlertSettings(model: model)
                case .surfaces: SurfaceSettings(model: model)
                case .about: AboutSettings(model: model)
                }
            }
            .formStyle(.grouped)
            .id(navigator.settingsPage)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Self.tabs, id: \.page) { item in
                    let selected = navigator.settingsPage == item.page
                    Button { navigator.settingsPage = item.page } label: {
                        HStack(spacing: 6) {
                            Image(systemName: item.symbol).font(.system(size: 12, weight: .medium))
                            Text(t(item.title)).font(.system(size: 12, weight: selected ? .semibold : .regular))
                            if item.page == .about, updater.hasAvailableUpdate {
                                Circle().fill(Color.red).frame(width: 6, height: 6)
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .foregroundStyle(selected ? .primary : .secondary)
                        .background(selected ? QuotaClockColors.accentSelectedBackground : Color.primary.opacity(0.04),
                                    in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(selected ? QuotaClockColors.accentBorder : Color.clear, lineWidth: 1))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 10)
        }
    }
}

private func footnote(_ text: String) -> some View {
    Text(text).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
}

// MARK: General

private struct GeneralSettings: View {
    @ObservedObject var model: SnapshotController
    @State private var login = SMAppService.mainApp.status
    @State private var loginError: String?
    /// Choosing a language for each place separately, before they differ.
    @State private var separate = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var surfaces: SurfaceLanguageSelection? { separate ? nil : model.preferences.displayedSurfaceLanguageSelection }
    var body: some View {
        Section {
            Toggle(t("Launch at login"), isOn: Binding(get: { login == .enabled || login == .requiresApproval }, set: setLogin))
            if login == .requiresApproval { LabeledContent(t("macOS is waiting for your approval.")) { Button(t("Approve in System Settings")) { SMAppService.openSystemSettingsLoginItems() } } }
            if let loginError { Text(loginError).font(.system(size: 11)).foregroundStyle(.secondary).textSelection(.enabled) }
            Toggle(t("Show QuotaClock in Dock"), isOn: model.binding(platform: \.showDockIcon))
            Picker(selection: model.binding(platform: \.refreshPreference)) { ForEach(RefreshPreference.allCases, id: \.self) { Text(t($0.title)).tag($0) } } label: {
                InfoLabel(title: t("Refresh Interval"), info: t("Automatic reads a source every minute while its figures move, and less often the longer they stand still. Opening the panel or the window brings everything up to date.") + " " + t("Claude and Antigravity are read no more often than every 5 minutes. Each source's page shows its real interval."))
            }
        }
        Section(t("Language")) {
            Picker(t("App language"), selection: model.binding(preferences: \.language)) { ForEach(AppLanguage.allCases, id: \.self) { Text($0.nativeName).tag($0) } }
            Picker(t("Menu bar, widgets and screen saver"), selection: Binding(get: { surfaces }, set: select)) {
                ForEach(SurfaceLanguageSelection.allCases, id: \.self) { Text(title($0)).tag(SurfaceLanguageSelection?.some($0)) }
                Divider()
                Text(t("Set separately")).tag(SurfaceLanguageSelection?.none)
            }
            if surfaces == nil {
                surface("Menu Bar", .menuBar, model.preferences.effectiveMenuLanguage)
                surface("Widgets", .widget, model.preferences.effectiveWidgetLanguage)
                surface("Screen Saver", .screenSaver, model.preferences.effectiveSaverLanguage)
            }
        }
        Section(t("Appearance")) {
            VStack(alignment: .leading, spacing: SettingsTokens.sectionTitleSpacing) {
                Text(t("Theme")).font(.system(size: 13, weight: .medium))
                AppearanceSelection(model: model)
            }.padding(.vertical, 4)
            LogoSelection(model: model).padding(.vertical, 4)
        }
        Section { LabeledContent(t("Welcome guide")) { Button(t("Open Again…")) { OnboardingController.shared.reopen(); AppNavigator.shared.showMain() } } }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in login = SMAppService.mainApp.status }
    }
    private func setLogin(_ enabled: Bool) {
        guard !model.onboardingPreview else { return }
        do { if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; loginError = nil }
        catch { loginError = error.localizedDescription }
        login = SMAppService.mainApp.status
    }
    private func title(_ choice: SurfaceLanguageSelection) -> String {
        switch choice {
        case .defaultEnglish: t("Default (English)")
        case .appLanguage: t("Same as App Language")
        default: choice.fixedLanguage?.nativeName ?? ""
        }
    }
    private func select(_ choice: SurfaceLanguageSelection?) {
        separate = choice == nil
        guard let choice else { return }
        var next = model.preferences; next.selectSurfaceLanguage(choice); model.savePreferences(next)
    }
    private func surface(_ title: String, _ surface: DisplaySurface, _ value: AppLanguage) -> some View {
        Picker(selection: Binding(get: { value }, set: { var next = model.preferences; next.setLanguage($0, for: surface); model.savePreferences(next) })) {
            ForEach(AppLanguage.allCases, id: \.self) { Text($0.nativeName).tag($0) }
        } label: { Text(t(title)).foregroundStyle(.secondary).padding(.leading, 12) }
    }
}

// MARK: Menu bar

private struct MenuBarSettings: View {
    @ObservedObject var model: SnapshotController
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var hasSources: Bool { !model.connectedSources.isEmpty }
    private var icon: MenuBarIconStyle { model.platform.effectiveMenuBarIconStyle(hasConfiguredProviders: hasSources) }
    /// Empty follows the sidebar order.
    private var featured: Binding<String> {
        Binding(get: { model.displayConfiguration.autoHero ? model.selectedHeroProviderID : "" }, set: { id in
            var next = model.platform, configuration = model.displayConfiguration
            configuration.autoHero = !id.isEmpty
            if !id.isEmpty { configuration.heroProviderID = id }
            next.providerDisplay = configuration; model.savePlatform(next)
        })
    }
    var body: some View {
        Section {
            Toggle(isOn: model.binding(platform: \.showMenuBar)) {
                InfoLabel(title: t("Show QuotaClock in Menu Bar"), info: t("Hiding the menu bar does not stop refresh, widgets or the screen saver."))
            }
        }
        if model.platform.showMenuBar {
            Section(t("Icon")) {
                choices(t("Style")) {
                    tile("Gauge icon", style: .clock, selected: icon == .clock) { model.binding(platform: \.menuBarIconStyle).wrappedValue = .clock }
                    tile("Featured service's logo", style: .provider, selected: icon == .provider) { model.binding(platform: \.menuBarIconStyle).wrappedValue = .provider }
                    tile("Quota and reset", style: .detailed, selected: icon == .detailed) { model.binding(platform: \.menuBarIconStyle).wrappedValue = .detailed }
                }.disabled(!hasSources)
                if icon == .clock {
                    choices(t("Icon color")) {
                        ForEach(MenuBarGaugeColor.allCases, id: \.self) { color in
                            tile(color == .color ? "Color" : "Monochrome", style: .clock, color: color, selected: model.platform.menuBarGaugeColor == color) { model.binding(platform: \.menuBarGaugeColor).wrappedValue = color }
                        }
                    }
                }
                if icon != .detailed { Toggle(t("Show percentage or balance"), isOn: model.binding(platform: \.menuBarShowValue)) }
            }
        }
        Section(t("Panel")) {
            Picker(selection: featured) {
                Text(t("Follow the sidebar order")).tag("")
                ForEach(model.heroChoices, id: \.id) { Text($0.title).tag($0.id) }
            } label: {
                InfoLabel(title: t("Featured card"), info: t("The featured card comes first in the panel, widgets and the screen saver. Pick a service to follow its signed-in account, or one account to keep it there."))
            }.disabled(!hasSources)
            Picker(t("Card size"), selection: model.binding(platform: \.menuBarHeroLarge)) { Text(t("Standard")).tag(false); Text(t("Detailed")).tag(true) }.pickerStyle(.segmented)
            if model.platform.showMenuBar {
                Picker(t("Position under the icon"), selection: model.binding(platform: \.menuBarAlignment)) {
                    Text(t("Left")).tag(MenuBarAlignment.left); Text(t("Center")).tag(MenuBarAlignment.center); Text(t("Right")).tag(MenuBarAlignment.right)
                }.pickerStyle(.segmented)
                GlobalShortcutRecorder(language: model.preferences.language, preview: model.onboardingPreview)
            }
        }
        SourceToggles(model: model, title: "Sources in the panel") { model.binding(source: $0, \.menuBarVisible) }
    }
    private func choices<Tiles: View>(_ title: String, @ViewBuilder tiles: () -> Tiles) -> some View {
        VStack(alignment: .leading, spacing: SettingsTokens.sectionTitleSpacing) {
            Text(title).font(.system(size: 13, weight: .medium))
            HStack(alignment: .top, spacing: 14) { tiles() }
        }.padding(.vertical, 4)
    }
    private func tile(_ title: String, style: MenuBarIconStyle, color: MenuBarGaugeColor? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        MenuBarIconTile(title: t(title), selected: selected, action: action) { appearance in
            MenuBarStatusLabel(snapshot: hasSources ? model.snapshot : nil, language: model.preferences.effectiveMenuLanguage, iconStyle: style,
                               showValue: model.platform.menuBarShowValue, gaugeColor: color ?? model.platform.menuBarGaugeColor, appearance: appearance).statusImage
        }
    }
}
private struct SourceToggles: View {
    @ObservedObject var model: SnapshotController
    let title: String
    var footer: String?
    let binding: (String) -> Binding<Bool>
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        let shown = model.displaySources
        if !shown.isEmpty {
            Section {
                ForEach(shown, id: \.self) { id in
                    let source = SourcePresentation(model.quota(id))
                    Toggle(isOn: binding(id)) { HStack(spacing: 8) { ServiceMark(familyID: source.familyID).frame(width: 16); SourceTitle(source: source) } }
                }
            } header: { Text(t(title)) } footer: { if let footer { footnote(footer) } }
        }
    }
}

// MARK: Alerts

private struct AlertSettings: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject private var notifications = QuotaNotifications.shared
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private func alert<Value>(_ path: WritableKeyPath<QuotaAlertSettings, Value>) -> Binding<Value> {
        Binding(get: { notifications.alerts[keyPath: path] }, set: { value in notifications.updateAlerts { $0[keyPath: path] = value } })
    }
    private func threshold(_ value: String, _ binding: Binding<Double>, in range: ClosedRange<Double>, step: Double) -> some View {
        LabeledContent(t("Below")) { HStack(spacing: 6) { Text(value).monospacedDigit(); Stepper(t("Below"), value: binding, in: range, step: step).labelsHidden() } }.padding(.leading, 12)
    }
    var body: some View {
        if notifications.anyEnabled, !notifications.authorized {
            Section {
                LabeledContent {
                    if notifications.permissionDenied {
                        Button(t("Open Notification Settings")) {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
                        }
                    } else { Button(t("Allow Notifications…")) { Task { await notifications.requestPermission() } }.disabled(notifications.requesting) }
                } label: {
                    Label(t(notifications.permissionDenied ? "Notifications are disabled in System Settings." : "QuotaClock may not send notifications yet."), systemImage: "bell.slash")
                }
            }
        }
        if notifications.failed { Section { Text(t("Notification request failed. Please try again.")).foregroundStyle(.secondary) } }
        Section(t("When something runs out")) {
            Toggle(t("Quota is low"), isOn: alert(\.low))
            if notifications.alerts.low { threshold(QuotaFormat.percentage(notifications.alerts.lowThreshold), alert(\.lowThreshold), in: 5...90, step: 5) }
            Toggle(isOn: alert(\.runsOutEarly)) {
                InfoLabel(title: t("Will run out before it resets"), info: t("Based on the average pace since the last reset. You are told once, with the time it would run out."))
            }
            Toggle(t("Balance is low"), isOn: alert(\.lowBalance))
            if notifications.alerts.lowBalance {
                threshold(notifications.alerts.balanceThreshold.formatted(.number.precision(.fractionLength(0))), alert(\.balanceThreshold), in: 1...500, step: 1)
            }
        }
        Section(t("When a quota resets")) {
            Toggle(t("Codex quotas"), isOn: Binding(get: { notifications.enabled }, set: notifications.setEnabled)).disabled(notifications.requesting)
            Toggle(t("Quotas of other services"), isOn: alert(\.reset))
        }
        SourceToggles(model: model, title: "Sources that may alert", footer: t("Each quota alerts once per cycle and kind, while QuotaClock is running.")) { notifications.binding(source: $0) }
            .disabled(!notifications.anyEnabled)
            .task { await notifications.refreshPermission() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await notifications.refreshPermission() } }
    }
}

// MARK: Widgets and screen saver

private struct SurfaceSettings: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject private var updater = AppUpdater.shared
    @StateObject private var system: ScreenSaverSystemController
    @State private var showingWidgetHelp = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    init(model: SnapshotController) {
        self.model = model
        _system = StateObject(wrappedValue: ScreenSaverSystemController(preview: model.onboardingPreview))
    }
    var body: some View {
        Section(t("Screen Saver")) {
            preview
            LabeledContent {
                HStack {
                    if system.selected != true { Button(t("Open Screen Saver Settings"), action: system.openSettings) }
                    Button(t("Full-Screen Preview")) { SaverPreview.show(model) }
                }
            } label: {
                if system.selected == true { Text(t("QuotaClock is selected in macOS")) }
                else {
                    InfoLabel(title: t(system.installed ? "Not selected in macOS" : "Not installed"), info: t(system.installed
                        ? "Open Screen Saver in System Settings, choose Custom, then QuotaClock. Installation alone does not select it."
                        : "Double-click QuotaClock.saver in the installer, then select QuotaClock in macOS Screen Saver settings."))
                }
            }
            Toggle(isOn: Binding(get: { system.autoStart }, set: system.setAutoStart)) {
                InfoLabel(title: t("Automatically start screen saver"), info: t("Controls automatic screen saver startup for this Mac. Turning it off saves the waiting time; turning it on restores it (5 minutes if none was saved). Choose QuotaClock separately in System Settings."))
            }.disabled(system.idleSeconds == nil)
            if let error = system.error { Text(t(error)).font(.system(size: 11)).foregroundStyle(.secondary) }
            LabeledContent { Button(t("Install or Update Screen Saver…")) { updater.installScreenSaver() }.disabled(updater.bundledScreenSaver == nil) } label: {
                InfoLabel(title: t("Screen saver file"), info: t("App updates include the widget. Update the screen saver separately using this button."))
            }
        }
        Section(t("Clock")) {
            Toggle(t("Show Clock"), isOn: model.binding(preferences: \.showClock)); Toggle(t("Show Date"), isOn: model.binding(preferences: \.showDate))
            Picker(t("Time Format"), selection: model.binding(preferences: \.timeFormat)) {
                Text(t("Auto")).tag(AmbientTimeFormat.automatic); Text(t("24-hour")).tag(AmbientTimeFormat.twentyFourHour); Text(t("12-hour")).tag(AmbientTimeFormat.twelveHour)
            }.pickerStyle(.segmented)
            if model.preferences.timeFormat == .twelveHour { Toggle(t("Show AM/PM"), isOn: model.binding(preferences: \.showAMPM)) }
            Toggle(isOn: model.binding(preferences: \.burnInProtection)) {
                InfoLabel(title: t("Burn-in Protection"), info: t("Moves everything by a few points every few minutes, so nothing stays on the same pixels."))
            }
        }
        Section(t("Widgets")) {
            LabeledContent(t("Added to this Mac"), value: model.widgetInstances.map { t("%d widgets", $0) } ?? "—")
            LabeledContent(t("Add a widget")) {
                Button(t("Show How")) { showingWidgetHelp.toggle() }.popover(isPresented: $showingWidgetHelp, arrowEdge: .bottom) {
                    Text(t("Control-click the desktop, choose Edit Widgets, then search for QuotaClock and drag a size to the desktop or Notification Center."))
                        .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true).frame(width: 260, alignment: .leading).padding(14)
                }
            }
        }
        SourceToggles(model: model, title: "Sources on the screen saver", footer: t("The featured card is shown large. Up to %d more sources stand beside it, below it on portrait screens.", AmbientLayoutEngine.maximumRows)) { model.binding(source: $0, \.screenSaverVisible) }
            .onAppear { system.refresh(); model.inspectWidgets() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in system.refresh(); model.inspectWidgets() }
    }
    private var preview: some View {
        GeometryReader { area in
            AmbientDisplay(snapshot: SaverPreview.snapshot(model), preferences: model.preferences, now: .now, page: 0, preview: false, accelerated: false, allowsMotion: false)
                .frame(width: 1600, height: 900).scaleEffect(area.size.width / 1600, anchor: .topLeading)
                .frame(width: area.size.width, height: area.size.height, alignment: .topLeading)
        }.aspectRatio(16 / 9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 10)).environment(\.colorScheme, .dark)
            .accessibilityElement(children: .ignore).accessibilityLabel(t("Preview"))
    }
}

/// The screen saver as macOS would show it, on the screen of the settings window. Any key or click ends it.
@MainActor enum SaverPreview {
    private final class Window: NSWindow {
        override var canBecomeKey: Bool { true }
        override func keyDown(with event: NSEvent) { end() }
        override func sendEvent(_ event: NSEvent) {
            if [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) { end() } else { super.sendEvent(event) }
        }
        override func resignKey() { super.resignKey(); end() }
        private func end() { if SaverPreview.window === self { SaverPreview.window = nil; NSCursor.setHiddenUntilMouseMoves(false); orderOut(nil) } }
    }
    private static var window: Window?
    static func snapshot(_ model: SnapshotController) -> QuotaSnapshot? { MenuPreviewProjection.snapshot(model.snapshot?.displayProjection(), platform: model.platform) }
    static func show(_ model: SnapshotController) {
        guard let screen = NSApp.keyWindow?.screen ?? NSScreen.main else { return }
        let next = Window(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        next.isReleasedWhenClosed = false; next.level = .screenSaver; next.backgroundColor = .black
        next.appearance = NSAppearance(named: .darkAqua)
        let view = TimelineView(.periodic(from: .now, by: 15)) { time in
            AmbientDisplay(snapshot: snapshot(model), preferences: model.preferences, now: time.date, page: 0, preview: false, accelerated: false)
        }
        let host = NSHostingView(rootView: view); host.sizingOptions = []
        next.contentView = host; next.setFrame(screen.frame, display: true)
        window = next
        next.makeKeyAndOrderFront(nil)
        NSCursor.setHiddenUntilMouseMoves(true)
    }
}

// MARK: About

private struct AboutSettings: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject private var updater = AppUpdater.shared
    @State private var showingDiagnostics = false
    @State private var showingLicenses = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        Section {
            VStack(spacing: 6) {
                AppLogoView(style: model.platform.appLogo, size: 72); BrandWordmark(size: 22)
                Text(t("Your AI limits, at a glance.")).font(.system(size: 12)).foregroundStyle(.secondary)
                Text(t("Version") + " " + AppVersion.display()).font(.system(size: 11)).foregroundStyle(.secondary).textSelection(.enabled)
            }.frame(maxWidth: .infinity).padding(.vertical, 8)
        }
        Section(t("Software Updates")) {
            Toggle(isOn: $updater.automaticallyChecks) { InfoLabel(title: t("Automatically check for updates"), info: t("Checks once a day. Downloads begin only after you confirm.")) }
            if let version = updater.availableVersion {
                LabeledContent(t("Version %@ is available", version)) { Button(t("View Update…")) { updater.showAvailableUpdate() }.buttonStyle(.borderedProminent) }
            } else {
                LabeledContent(checked) { Button(t("Check Now")) { updater.checkForUpdates() }.disabled(!updater.canCheckForUpdates) }
            }
        }
        Section {
            LabeledContent { Button(t("Open…")) { showingDiagnostics = true } } label: {
                InfoLabel(title: t("Diagnostics"), info: t("The state of every source and of the widgets, without account names, keys or quota figures. Useful when reporting a problem."))
            }
            LabeledContent(t("Licenses")) { Button(t("Show")) { showingLicenses = true } }
        }
        .sheet(isPresented: $showingDiagnostics) { DiagnosticsView(model: model) }
        .sheet(isPresented: $showingLicenses) { LicensesView(text: t) }
    }
    private var checked: String {
        switch updater.outcome {
        case .failed: t("Could not check. See whether you are online.")
        case .current: t("You have the latest version.")
        default: updater.lastCheck.map { t("Last checked: %@", t.clock($0)) } ?? t("Not checked yet")
        }
    }
}
private struct SheetForm<Content: View, Actions: View>: View {
    let title: String
    let done: String
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity, alignment: .leading).padding([.horizontal, .top], 20).accessibilityAddTraits(.isHeader)
            Form { content }.formStyle(.grouped)
            HStack { actions; Spacer(); Button(done) { dismiss() }.keyboardShortcut(.defaultAction) }.padding(.horizontal, 20).padding(.vertical, 14)
        }.frame(width: 520, height: 500)
    }
}
private struct DiagnosticsView: View {
    @ObservedObject var model: SnapshotController
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        SheetForm(title: t("Diagnostics"), done: t("Done")) {
            Section(t("Widgets")) {
                LabeledContent(t("Widget extension registered"), value: model.widgetRegistered.map { t($0 ? "Yes" : "No") } ?? t("Not checked"))
                LabeledContent { Text(model.widgetInstances.map(String.init) ?? "—") } label: {
                    InfoLabel(title: t("Installed widget instances"), info: t("Zero instances means no widgets have been added; it does not mean the extension is missing."))
                }
            }
            ForEach(model.snapshot?.providers ?? []) { provider in
                Section(provider.displayName) {
                    ForEach(provider.activeProducts) { product in
                        LabeledContent(product.displayName, value: t(product.health?.state.displayName ?? "Waiting"))
                        let reliability = product.meters.first?.reliability ?? model.productDefinitions.first { $0.id == product.id }?.reliability ?? .unsupported
                        LabeledContent(t("Source Reliability"), value: t(reliability.displayName))
                        LabeledContent(t("Last attempt"), value: product.health?.lastAttempt.map(t.clock) ?? "—")
                        LabeledContent(t("Last success"), value: product.health?.lastSuccess.map(t.clock) ?? "—")
                    }
                }
            }
            Section(t("Advanced")) {
                LabeledContent(t("Build"), value: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—")
                if let snapshot = model.snapshot { LabeledContent(t("Revision")) { Text(snapshot.revision.uuidString).font(.system(size: 10, design: .monospaced)).textSelection(.enabled) } }
                LabeledContent(t("Status"), value: t(model.status))
            }
        } actions: {
            Button(t("Copy Sanitized Diagnostics"), action: model.copyDiagnostics)
            Button(t("Repair Display Export"), action: model.repairExport)
        }
    }
}
private struct LicensesView: View {
    let text: WindowText
    var body: some View {
        SheetForm(title: text("Licenses"), done: text("Done")) {
            Section {
                LabeledContent("CodexBar data engine · Peter Steinberger") { Link("MIT", destination: URL(string: "https://github.com/steipete/CodexBar")!) }
                LabeledContent("Sparkle") { Link("MIT", destination: URL(string: "https://sparkle-project.org")!) }
            }
            Section("Lobe Icons · MIT · © LobeHub") {
                if let url = Bundle.main.url(forResource: "LobeIcons-LICENSE", withExtension: nil), let license = try? String(contentsOf: url, encoding: .utf8) {
                    Text(license).font(.system(size: 10)).foregroundStyle(.secondary).textSelection(.enabled)
                }
            }
            Section { Text(text("Provider names and logos belong to their respective owners.")).foregroundStyle(.secondary) }
        } actions: { }
    }
}
