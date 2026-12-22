import ServiceManagement
import SwiftUI
import QuotaCore

/// The settings, on the same cards as the overview and the pages of the sources.
/// What belongs to one source alone stays with that source.
struct SettingsView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject var navigator = AppNavigator.shared
    @ObservedObject private var updater = AppUpdater.shared
    private var t: WindowText { WindowText(language: model.preferences.language) }
    /// Rows get hard to follow from end to end in a very wide window.
    private static let widest: CGFloat = 900
    private func title(_ page: SettingsPage) -> String {
        switch page {
        case .general: "General"
        case .menuBar: "Menu Bar"
        case .surfaces: "Widgets and Screen Saver"
        case .alerts: "Sources and Alerts"
        case .about: "About"
        }
    }
    var body: some View {
        SteadyPage { room in
            // The pages learn no more than this about the width, so that moving the sidebar does not build their controls anew.
            let width = min(Self.widest, max(320, room - 44)), narrow = width < 640
            VStack(spacing: 0) {
                tabs.frame(width: width, alignment: .leading).padding(.vertical, 9).padding(.trailing, ThinScrollers.taken)
                Divider().opacity(0.6)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let error = model.error { failure(error) }
                        switch navigator.settingsPage {
                        case .general: GeneralSettings(model: model, narrow: narrow)
                        case .menuBar: MenuBarSettings(model: model)
                        case .surfaces: SurfaceSettings(model: model, narrow: narrow)
                        case .alerts: SourceSettings(model: model, narrow: narrow)
                        case .about: AboutSettings(model: model, narrow: narrow)
                        }
                    }.frame(width: width).padding(.vertical, 16).frame(maxWidth: .infinity).background(ThinScrollers.Finest())
                }.id(navigator.settingsPage)
            }
        }
    }
    private var tabs: some View {
        // Long names give way in size before they are cut off.
        ViewThatFits(in: .horizontal) { tabs(12.5, padding: 11); tabs(12, padding: 7); tabs(11.5, padding: 5); ScrollView(.horizontal, showsIndicators: false) { tabs(11.5, padding: 5) } }
    }
    private func tabs(_ size: CGFloat, padding: CGFloat) -> some View {
        HStack(spacing: 2) {
            ForEach(SettingsPage.allCases, id: \.self) { page in
                let chosen = navigator.settingsPage == page
                Button { navigator.settingsPage = page } label: {
                    HStack(spacing: 5) {
                        Text(t(title(page))).font(.system(size: size, weight: chosen ? .semibold : .regular)).foregroundStyle(chosen ? .primary : .secondary)
                        if page == .about, updater.hasAvailableUpdate { Circle().fill(Color.red).frame(width: 6, height: 6) }
                    }.padding(.horizontal, padding).padding(.vertical, 5).background(Color.primary.opacity(chosen ? 0.08 : 0), in: Capsule()).contentShape(Capsule())
                }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }.fixedSize().padding(.leading, -padding + 2)
    }
    private func failure(_ error: String) -> some View {
        OverviewCard {
            HStack(alignment: .firstTextBaseline) {
                Label(t(error), systemImage: "exclamationmark.triangle").textSelection(.enabled)
                Spacer()
                Button(t("Done")) { model.error = nil }
            }.font(.system(size: 12))
        }
    }
}

// MARK: Pieces

/// Two halves side by side and equally high, or one above the other in a narrow window.
private struct SettingsColumns<Left: View, Right: View>: View {
    let narrow: Bool
    @ViewBuilder let left: () -> Left
    @ViewBuilder let right: () -> Right
    var body: some View {
        if narrow { VStack(spacing: 12) { left(); right() } }
        else {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 12, content: left).frame(minWidth: 0, maxWidth: .infinity)
                VStack(spacing: 12, content: right).frame(minWidth: 0, maxWidth: .infinity)
            }.fixedSize(horizontal: false, vertical: true)
        }
    }
}
/// A line with a menu or a few segments at its end.
private struct ChoiceRow<Value: Hashable, Options: View>: View {
    let title: String
    var info: String?
    var segmented = false
    @Binding var selection: Value
    @ViewBuilder let options: () -> Options
    var body: some View {
        LabeledContent {
            let picker = Picker(title, selection: $selection, content: options).labelsHidden().fixedSize()
            if segmented { picker.pickerStyle(.segmented) } else { picker }
        } label: { if let info { InfoLabel(title: title, info: info) } else { Text(title) } }
    }
}
/// Pictures to choose from, below their common name.
private struct PictureRow<Pictures: View>: View {
    let title: String
    @ViewBuilder let pictures: () -> Pictures
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 12)).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 12, content: pictures)
        }.fixedSize()
    }
}
/// Remarks and problems, smaller than the rows.
private struct NoteRow: View {
    let text: String
    var body: some View { CardRow { Text(text).font(.system(size: 11)).foregroundStyle(.secondary).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) } }
}
/// How many sources a surface shows. They are chosen for all surfaces at once.
private struct SourceCountRow: View {
    @ObservedObject var model: SnapshotController
    let place: KeyPath<ProviderDisplayPreference, Bool>
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        let all = model.displaySources
        if !all.isEmpty {
            LabeledContent(t("Sources")) {
                HStack(spacing: 10) {
                    Text(t("%1$d of %2$d shown", all.filter { model.platform.preference($0)[keyPath: place] }.count, all.count)).monospacedDigit().foregroundStyle(.secondary)
                    Button(t("Choose…")) { AppNavigator.shared.settingsPage = .alerts }
                }
            }
        }
    }
}

// MARK: General

private struct GeneralSettings: View {
    @ObservedObject var model: SnapshotController
    let narrow: Bool
    @State private var login = SMAppService.mainApp.status
    @State private var loginError: String?
    /// Choosing a language for each place separately, before they differ.
    @State private var separate = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var surfaces: SurfaceLanguageSelection? { separate ? nil : model.preferences.displayedSurfaceLanguageSelection }
    var body: some View {
        SettingsCard(title: t("Appearance")) {
            CardRow {
                let theme = PictureRow(title: t("Theme")) { AppearanceSelection(model: model, size: .medium) }
                let logo = PictureRow(title: t("App logo")) { LogoSelection(model: model) }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 30) { theme; logo }
                    VStack(alignment: .leading, spacing: 16) { theme; logo }
                }.padding(.top, 8).padding(.bottom, 6)
            }
        }
        SettingsColumns(narrow: narrow) {
            SettingsCard(title: t("Startup and refresh")) {
                Toggle(t("Launch at login"), isOn: Binding(get: { login == .enabled || login == .requiresApproval }, set: setLogin))
                if login == .requiresApproval { LabeledContent(t("macOS is waiting for your approval.")) { Button(t("Approve in System Settings")) { SMAppService.openSystemSettingsLoginItems() } } }
                if let loginError { NoteRow(text: loginError) }
                Toggle(t("Show QuotaClock in Dock"), isOn: model.binding(platform: \.showDockIcon))
                ChoiceRow(title: t("Refresh Interval"), info: t("Automatic reads a source every minute while its figures move, and less often the longer they stand still. Opening the panel or the window brings everything up to date.") + " " + t("Claude and Antigravity are read no more often than every 5 minutes. Each source's page shows its real interval."),
                          selection: model.binding(platform: \.refreshPreference)) { ForEach(RefreshPreference.allCases, id: \.self) { Text(t($0.title)).tag($0) } }
            }
        } right: {
            SettingsCard(title: t("Language")) {
                ChoiceRow(title: t("App language"), selection: model.binding(preferences: \.language)) { ForEach(AppLanguage.allCases, id: \.self) { Text($0.nativeName).tag($0) } }
                ChoiceRow(title: t("Menu bar, widgets and screen saver"), selection: Binding(get: { surfaces }, set: select)) {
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
        }.onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in login = SMAppService.mainApp.status }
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
        LabeledContent {
            Picker(t(title), selection: Binding(get: { value }, set: { var next = model.preferences; next.setLanguage($0, for: surface); model.savePreferences(next) })) {
                ForEach(AppLanguage.allCases, id: \.self) { Text($0.nativeName).tag($0) }
            }.labelsHidden().fixedSize()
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
        SettingsCard(title: t("Icon")) {
            Toggle(isOn: model.binding(platform: \.showMenuBar)) {
                InfoLabel(title: t("Show QuotaClock in Menu Bar"), info: t("Hiding the menu bar does not stop refresh, widgets or the screen saver."))
            }
            if model.platform.showMenuBar {
                CardRow {
                    let styles = PictureRow(title: t("Style")) {
                        tile("Gauge icon", style: .clock, selected: icon == .clock) { model.binding(platform: \.menuBarIconStyle).wrappedValue = .clock }
                        tile("Featured service's logo", style: .provider, selected: icon == .provider) { model.binding(platform: \.menuBarIconStyle).wrappedValue = .provider }
                        tile("Quota and reset", style: .detailed, selected: icon == .detailed) { model.binding(platform: \.menuBarIconStyle).wrappedValue = .detailed }
                    }.disabled(!hasSources)
                    let colors = PictureRow(title: t("Icon color")) {
                        ForEach(MenuBarGaugeColor.allCases, id: \.self) { color in
                            tile(color == .color ? "Color" : "Monochrome", style: .clock, color: color, selected: model.platform.menuBarGaugeColor == color) { model.binding(platform: \.menuBarGaugeColor).wrappedValue = color }
                        }
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 30) { styles; if icon == .clock { colors } }
                        VStack(alignment: .leading, spacing: 16) { styles; if icon == .clock { colors } }
                    }.padding(.top, 8).padding(.bottom, 6)
                }
                if icon != .detailed { Toggle(t("Show percentage or balance"), isOn: model.binding(platform: \.menuBarShowValue)) }
            }
        }
        SettingsCard(title: t("Panel")) {
            ChoiceRow(title: t("Featured card"), info: t("The featured card comes first in the panel, widgets and the screen saver. Pick a service to follow its signed-in account, or one account to keep it there."), selection: featured) {
                Text(t("Follow the sidebar order")).tag("")
                ForEach(model.heroChoices, id: \.id) { Text($0.title).tag($0.id) }
            }.disabled(!hasSources)
            ChoiceRow(title: t("Card size"), segmented: true, selection: model.binding(platform: \.menuBarHeroLarge)) { Text(t("Standard")).tag(false); Text(t("Detailed")).tag(true) }
            if model.platform.showMenuBar {
                ChoiceRow(title: t("Position under the icon"), segmented: true, selection: model.binding(platform: \.menuBarAlignment)) {
                    Text(t("Left")).tag(MenuBarAlignment.left); Text(t("Center")).tag(MenuBarAlignment.center); Text(t("Right")).tag(MenuBarAlignment.right)
                }
                GlobalShortcutRecorder(language: model.preferences.language, preview: model.onboardingPreview)
            }
            SourceCountRow(model: model, place: \.menuBarVisible)
        }
    }
    private func tile(_ title: String, style: MenuBarIconStyle, color: MenuBarGaugeColor? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        MenuBarIconTile(title: t(title), selected: selected, action: action) { appearance in
            MenuBarStatusLabel(snapshot: hasSources ? model.snapshot : nil, language: model.preferences.effectiveMenuLanguage, iconStyle: style,
                               showValue: model.platform.menuBarShowValue, gaugeColor: color ?? model.platform.menuBarGaugeColor, appearance: appearance).statusImage
        }
    }
}

// MARK: Widgets and screen saver

private struct SurfaceSettings: View {
    @ObservedObject var model: SnapshotController
    let narrow: Bool
    @ObservedObject private var updater = AppUpdater.shared
    @StateObject private var system: ScreenSaverSystemController
    @State private var showingWidgetHelp = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    init(model: SnapshotController, narrow: Bool) {
        self.model = model; self.narrow = narrow
        _system = StateObject(wrappedValue: ScreenSaverSystemController(preview: model.onboardingPreview))
    }
    var body: some View {
        SettingsColumns(narrow: narrow) {
            SettingsCard(title: t("Screen Saver"), action: (t("Full-Screen Preview"), { SaverPreview.show(model) })) {
                preview.padding(.bottom, 10)
                LabeledContent {
                    if system.selected != true { Button(t("Choose in macOS…"), action: system.openSettings) }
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
                if let error = system.error { NoteRow(text: t(error)) }
                LabeledContent { Button(t("Install or Update…")) { updater.installScreenSaver() }.disabled(updater.bundledScreenSaver == nil) } label: {
                    InfoLabel(title: t("Screen saver file"), info: t("App updates include the widget. Update the screen saver separately using this button."))
                }
                SourceCountRow(model: model, place: \.screenSaverVisible)
            }
        } right: {
            SettingsCard(title: t("Clock")) {
                Toggle(t("Show Clock"), isOn: model.binding(preferences: \.showClock)); Toggle(t("Show Date"), isOn: model.binding(preferences: \.showDate))
                ChoiceRow(title: t("Time Format"), selection: model.binding(preferences: \.timeFormat)) {
                    Text(t("Auto")).tag(AmbientTimeFormat.automatic); Text(t("24-hour")).tag(AmbientTimeFormat.twentyFourHour); Text(t("12-hour")).tag(AmbientTimeFormat.twelveHour)
                }
                if model.preferences.timeFormat == .twelveHour { Toggle(t("Show AM/PM"), isOn: model.binding(preferences: \.showAMPM)) }
                Toggle(isOn: model.binding(preferences: \.burnInProtection)) {
                    InfoLabel(title: t("Burn-in Protection"), info: t("Moves everything by a few points every few minutes, so nothing stays on the same pixels."))
                }
            }
            SettingsCard(title: t("Widgets")) {
                LabeledContent(t("Added to this Mac")) { Text(model.widgetInstances.map { t("%d widgets", $0) } ?? "—").foregroundStyle(.secondary) }
                LabeledContent(t("Add a widget")) {
                    Button(t("Show How")) { showingWidgetHelp.toggle() }.popover(isPresented: $showingWidgetHelp, arrowEdge: .bottom) {
                        Text(t("Control-click the desktop, choose Edit Widgets, then search for QuotaClock and drag a size to the desktop or Notification Center."))
                            .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true).frame(width: 260, alignment: .leading).padding(14)
                    }
                }
                SourceCountRow(model: model, place: \.availableInWidgets)
            }
        }
        .onAppear { system.refresh(); model.inspectWidgets() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in system.refresh(); model.inspectWidgets() }
    }
    /// The screen saver in small. A click shows it over the whole screen.
    private var preview: some View {
        Button { SaverPreview.show(model) } label: {
            GeometryReader { area in
                AmbientDisplay(snapshot: SaverPreview.snapshot(model), preferences: model.preferences, now: .now, page: 0, preview: false, accelerated: false, allowsMotion: false)
                    .frame(width: 1600, height: 900).scaleEffect(area.size.width / 1600, anchor: .topLeading)
                    .frame(width: area.size.width, height: area.size.height, alignment: .topLeading)
            }.aspectRatio(16 / 9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 8)).environment(\.colorScheme, .dark).contentShape(Rectangle())
        }.buttonStyle(.plain).help(t("Full-Screen Preview")).accessibilityLabel(t("Full-Screen Preview"))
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

// MARK: Sources and alerts

/// Where every source is shown and whether it may alert, in one table, and what there is to be alerted about.
private struct SourceSettings: View {
    @ObservedObject var model: SnapshotController
    let narrow: Bool
    @ObservedObject private var notifications = QuotaNotifications.shared
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private func alert<Value>(_ path: WritableKeyPath<QuotaAlertSettings, Value>) -> Binding<Value> {
        Binding(get: { notifications.alerts[keyPath: path] }, set: { value in notifications.updateAlerts { $0[keyPath: path] = value } })
    }
    private func threshold(_ value: String, _ binding: Binding<Double>, in range: ClosedRange<Double>, step: Double) -> some View {
        LabeledContent { HStack(spacing: 6) { Text(value).monospacedDigit(); Stepper(t("Below"), value: binding, in: range, step: step).labelsHidden() } } label: { Text(t("Below")).foregroundStyle(.secondary).padding(.leading, 12) }
    }
    var body: some View {
        table
        if notifications.anyEnabled, !notifications.authorized { permission }
        SettingsColumns(narrow: narrow) {
            SettingsCard(title: t("When something runs out")) {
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
        } right: {
            SettingsCard(title: t("When a quota resets")) {
                Toggle(t("Codex quotas"), isOn: Binding(get: { notifications.enabled }, set: notifications.setEnabled)).disabled(notifications.requesting)
                Toggle(t("Quotas of other services"), isOn: alert(\.reset))
                if notifications.failed { NoteRow(text: t("Notification request failed. Please try again.")) }
            }
        }
        .task { await notifications.refreshPermission() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await notifications.refreshPermission() } }
    }
    private var permission: some View {
        OverviewCard {
            HStack(spacing: 12) {
                Label(t(notifications.permissionDenied ? "Notifications are disabled in System Settings." : "QuotaClock may not send notifications yet."), systemImage: "bell.slash").fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if notifications.permissionDenied {
                    Button(t("Open Notification Settings")) {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
                    }.fixedSize()
                } else { Button(t("Allow Notifications…")) { Task { await notifications.requestPermission() } }.disabled(notifications.requesting).fixedSize() }
            }.font(.system(size: 13))
        }
    }

    // MARK: Table

    private struct Column: Identifiable { let id: String, enabled: Bool, binding: (String) -> Binding<Bool> }
    private var columns: [Column] {
        [Column(id: "Panel", enabled: true) { model.binding(source: $0, \.menuBarVisible) },
         Column(id: "Widgets", enabled: true) { model.binding(source: $0, \.availableInWidgets) },
         Column(id: "Screen Saver", enabled: true) { model.binding(source: $0, \.screenSaverVisible) },
         // Without any kind of alert there is nothing a source could send.
         Column(id: "Alerts", enabled: notifications.anyEnabled) { notifications.binding(source: $0) }]
    }
    @ViewBuilder private var table: some View {
        let shown = model.displaySources, cell: CGFloat = narrow ? 64 : 96
        if !shown.isEmpty {
            SettingsCard(title: t("Where each source is shown"), info: t("The featured card is shown large. Up to %d more sources stand beside it, below it on portrait screens.", AmbientLayoutEngine.maximumRows) + "\n\n" + t("Each quota alerts once per cycle and kind, while QuotaClock is running.")) {
                HStack(alignment: .bottom, spacing: 0) {
                    Spacer(minLength: 0)
                    ForEach(columns) { column in
                        Text(t(column.id)).font(.system(size: 11)).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).frame(width: cell)
                            .help(column.enabled ? "" : t("All alerts are off"))
                    }
                }.padding(.bottom, 6).accessibilityHidden(true)
                ForEach(shown, id: \.self) { id in
                    let source = SourcePresentation(model.quota(id)), name = [source.title, source.nickname].compactMap { $0 }.joined(separator: " ")
                    CardRow {
                        HStack(spacing: 0) {
                            HStack(spacing: 8) { ServiceMark(familyID: source.familyID).frame(width: 16); SourceTitle(source: source) }
                            Spacer(minLength: 8)
                            ForEach(columns) { column in
                                Toggle(name + ", " + t(column.id), isOn: column.binding(id)).toggleStyle(.checkbox).labelsHidden().disabled(!column.enabled).frame(width: cell)
                            }
                        }.labeledContentStyle(.automatic) // A checkbox would take on the look of a row.
                    }
                }
            }
        }
    }
}

// MARK: About

private struct AboutSettings: View {
    @ObservedObject var model: SnapshotController
    let narrow: Bool
    @ObservedObject private var updater = AppUpdater.shared
    @State private var showingDiagnostics = false
    @State private var showingLicenses = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        OverviewCard(padding: 18) {
            HStack(spacing: 16) {
                AppLogoView(style: model.platform.appLogo, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    BrandWordmark(size: 22)
                    Text(t("Your AI limits, at a glance.")).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Text(t("Version") + " " + AppVersion.display()).font(.system(size: 12)).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
        SettingsColumns(narrow: narrow) {
            SettingsCard(title: t("Software Updates")) {
                Toggle(isOn: $updater.automaticallyChecks) { InfoLabel(title: t("Automatically check for updates"), info: t("Checks once a day. Downloads begin only after you confirm.")) }
                if let version = updater.availableVersion {
                    LabeledContent(t("Version %@ is available", version)) { Button(t("View Update…")) { updater.showAvailableUpdate() }.buttonStyle(.borderedProminent) }
                } else {
                    LabeledContent(checked) { Button(t("Check Now")) { updater.checkForUpdates() }.disabled(!updater.canCheckForUpdates) }
                }
            }
        } right: {
            SettingsCard(title: t("Help")) {
                LabeledContent(t("Welcome guide")) { Button(t("Open Again…")) { OnboardingController.shared.reopen(); AppNavigator.shared.showMain() } }
                LabeledContent { Button(t("Open…")) { showingDiagnostics = true } } label: {
                    InfoLabel(title: t("Diagnostics"), info: t("The state of every source and of the widgets, without account names, keys or quota figures. Useful when reporting a problem."))
                }
                LabeledContent(t("Licenses")) { Button(t("Show")) { showingLicenses = true } }
            }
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
