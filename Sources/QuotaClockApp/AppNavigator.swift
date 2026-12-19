import AppKit
import SwiftUI
import QuotaCore

enum SettingsPage: String, CaseIterable { case general, menuBar, alerts, surfaces, about }

/// The one way to open a window. The panel, the menus, notifications and the account flow all come through
/// here, so a window also comes to the front when there is no Dock icon or when it was closed long ago.
@MainActor final class AppNavigator: ObservableObject {
    enum Destination: Hashable { case overview, source(String) }
    static let shared = AppNavigator()
    static let mainWindow = "main"
    @Published var destination = Destination.overview
    @Published var settingsPage = SettingsPage.general
    /// The dialog for adding a service, shown on the main window.
    @Published var addingService = false
    /// Off in automated checks, which must not take the keyboard from whoever is using the Mac.
    var comesForward = true
    private var openWindow: OpenWindowAction?
    private var openSettings: OpenSettingsAction?

    /// Called by the menu commands, which exist from launch on, before any window does.
    func connect(openWindow: OpenWindowAction, openSettings: OpenSettingsAction) {
        self.openWindow = openWindow; self.openSettings = openSettings
    }
    func showMain(_ destination: Destination? = nil) {
        if let destination { self.destination = destination }
        if comesForward { NSApp.activate(ignoringOtherApps: true) }
        openWindow?(id: Self.mainWindow)
        bringForward { $0.identifier?.rawValue.hasPrefix(Self.mainWindow) == true }
    }
    func showSettings(_ page: SettingsPage? = nil) {
        if let page { settingsPage = page }
        if comesForward { NSApp.activate(ignoringOtherApps: true) }
        openSettings?()
        bringForward { $0.identifier?.rawValue.localizedCaseInsensitiveContains("settings") == true }
    }
    func addService() {
        showMain()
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
    @Environment(\.openSettings) private var openSettings
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some Commands {
        let _ = AppNavigator.shared.connect(openWindow: openWindow, openSettings: openSettings)
        AppUpdateCommands(language: model.preferences.language)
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
