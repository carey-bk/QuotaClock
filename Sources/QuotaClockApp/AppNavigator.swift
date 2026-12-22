import AppKit
import SwiftUI
import QuotaCore

enum SettingsPage: String, CaseIterable { case general, menuBar, surfaces, alerts, about }

/// The one way to open the main window and switch between overview, sources, and settings.
/// The panel, menus, notifications and account flow all come through here, so the window
/// also comes to the front when there is no Dock icon or when it was closed long ago.
@MainActor final class AppNavigator: ObservableObject {
    enum Destination: Hashable {
        case overview
        case source(String)
        case settings(SettingsPage)
        var isSettings: Bool {
            if case .settings = self { return true }
            return false
        }
    }
    static let shared = AppNavigator()
    static let mainWindow = "main"
    @Published var destination = Destination.overview {
        didSet { if editingSource, destination != oldValue { editingSource = false } }
    }
    @Published var settingsPage = SettingsPage.general {
        didSet {
            if case .settings = destination, destination != .settings(settingsPage) {
                destination = .settings(settingsPage)
            }
        }
    }
    /// The dialog for adding a service, shown on the main window or over the welcome guide.
    @Published var addingService = false
    /// Where that dialog begins, when a service was already chosen.
    private(set) var firstStep: AddServiceView.Step?
    /// The settings of the source on show, as a dialog over its page.
    @Published var editingSource = false
    /// Off in automated checks, which must not take the keyboard from whoever is using the Mac.
    var comesForward = true
    private var openWindow: OpenWindowAction?

    /// Called by the menu commands, which exist from launch on, before any window does.
    func connect(openWindow: OpenWindowAction) {
        self.openWindow = openWindow
    }
    func showMain(_ destination: Destination? = nil) {
        if let destination {
            if case .settings(let page) = destination { settingsPage = page }
            self.destination = destination
        }
        if comesForward { NSApp.activate(ignoringOtherApps: true) }
        openWindow?(id: Self.mainWindow)
        bringForward { $0.identifier?.rawValue.hasPrefix(Self.mainWindow) == true }
    }
    func showSettings(_ page: SettingsPage? = nil) {
        let target = page ?? settingsPage
        settingsPage = target
        showMain(.settings(target))
    }
    func addService(_ step: AddServiceView.Step? = nil) {
        showMain(.overview)
        firstStep = step
        addingService = true
    }
    /// SwiftUI shows a window without always ordering it above other apps' windows.
    private func bringForward(_ matches: @escaping (NSWindow) -> Bool) {
        DispatchQueue.main.async {
            guard let window = NSApp.windows.first(where: { $0.canBecomeMain && matches($0) }) else { return }
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        }
    }
}

struct AppCommands: Commands {
    @ObservedObject var model: SnapshotController
    @Environment(\.openWindow) private var openWindow
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some Commands {
        let _ = AppNavigator.shared.connect(openWindow: openWindow)
        AppUpdateCommands(language: model.preferences.language)
        CommandGroup(replacing: .appSettings) {
            Button(t("Settings…")) { AppNavigator.shared.showSettings() }.keyboardShortcut(",", modifiers: .command)
        }
        CommandGroup(replacing: .newItem) {
            Button(t("Add Service") + "…") { AppNavigator.shared.addService() }.keyboardShortcut("n")
                .disabled(model.switchingAccountID != nil)
        }
        CommandGroup(before: .toolbar) {
            Button(t("Overview")) { AppNavigator.shared.showMain(.overview) }.keyboardShortcut("0")
            Button(t("Refresh All")) { Task { await model.refreshAll() } }.keyboardShortcut("r").disabled(model.refreshing)
            Divider()
        }
    }
}
