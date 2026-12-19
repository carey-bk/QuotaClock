import AppKit
import Combine
import SwiftUI
import QuotaCore
#if !ONBOARDING_PREVIEW
import Sparkle
#endif

/// One updater for the app lifetime. Quota polling never starts update checks.
@MainActor final class AppUpdater: NSObject, ObservableObject {
    static let shared = AppUpdater()
    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var availableVersion: String?
    enum Outcome: Equatable { case found(String), current, failed }
    /// The result of the last check in this session.
    @Published private(set) var outcome: Outcome?
    var lastCheck: Date? {
        #if ONBOARDING_PREVIEW
        nil
        #else
        controller.updater.lastUpdateCheckDate
        #endif
    }
    var hasAvailableUpdate: Bool { availableVersion != nil }
    private static let availableVersionKey = "updater.availableVersion"
    @Published var automaticallyChecks = true {
        didSet {
            #if !ONBOARDING_PREVIEW
            if controller.updater.automaticallyChecksForUpdates != automaticallyChecks {
                controller.updater.automaticallyChecksForUpdates = automaticallyChecks
            }
            #endif
        }
    }
    #if !ONBOARDING_PREVIEW
    private var controller: SPUStandardUpdaterController!
    private let versionComparison = ReleaseVersionComparison()
    private var manualCheck = false
    private var noUpdate = false
    private var foundVersion: String?
    private var pendingManualAlert: (NSAlert, Bool)?
    private var observations: Set<AnyCancellable> = []
    #endif

    private override init() {
        super.init()
        #if !ONBOARDING_PREVIEW
        // Defaults apply only when the user has not already chosen a preference.
        UserDefaults.standard.register(defaults: ["SUEnableAutomaticChecks": true])
        if let saved = UserDefaults.standard.string(forKey: Self.availableVersionKey),
           let remote = AppVersion(saved), let current = AppVersion(AppVersion.display()), remote > current {
            availableVersion = remote.display
        } else {
            UserDefaults.standard.removeObject(forKey: Self.availableVersionKey)
        }
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        controller.updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.canCheckForUpdates = $0 }
            .store(in: &observations)
        controller.updater.publisher(for: \.automaticallyChecksForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.automaticallyChecks = $0 }
            .store(in: &observations)
        controller.updater.publisher(for: \.sessionInProgress)
            .receive(on: RunLoop.main)
            .sink { [weak self] active in
                if !active { self?.presentPendingManualResult() }
            }
            .store(in: &observations)
        controller.startUpdater()
        #endif
    }

    func checkForUpdates() {
        #if !ONBOARDING_PREVIEW
        if controller.updater.sessionInProgress {
            controller.checkForUpdates(nil)
            return
        }
        manualCheck = true
        foundVersion = nil
        noUpdate = false
        controller.updater.checkForUpdateInformation()
        #endif
    }

    func showAvailableUpdate() {
        #if !ONBOARDING_PREVIEW
        controller.checkForUpdates(nil)
        #endif
    }

    var bundledScreenSaver: URL? {
        Bundle.main.url(forResource: "QuotaClock", withExtension: "saver")
    }
    func installScreenSaver() {
        if let url = bundledScreenSaver { NSWorkspace.shared.open(url) }
    }
}

struct AppUpdateCommands: Commands {
    @ObservedObject private var updater = AppUpdater.shared
    let language: AppLanguage
    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button(AppText.value("About QuotaClock", language)) { AppNavigator.shared.showSettings(.about) }
        }
        CommandGroup(after: .appInfo) {
            Button(AppText.value("Check for Updates…", language)) { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
        }
    }
}

#if !ONBOARDING_PREVIEW
extension AppUpdater: SPUUpdaterDelegate, @preconcurrency SPUStandardUserDriverDelegate {
    func versionComparator(for updater: SPUUpdater) -> (any SUVersionComparison)? { versionComparison }
    func updater(_ updater: SPUUpdater, didFinishLoading appcast: SUAppcast) { versionComparison.load(appcast.items) }
    func bestValidUpdate(in appcast: SUAppcast, for updater: SPUUpdater) -> SUAppcastItem? {
        versionComparison.best(in: appcast)
    }
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        foundVersion = AppVersion(item.displayVersionString)?.display
        availableVersion = foundVersion
        UserDefaults.standard.set(availableVersion, forKey: Self.availableVersionKey)
        outcome = foundVersion.map { .found($0) }
    }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        noUpdate = true
        availableVersion = nil
        UserDefaults.standard.removeObject(forKey: Self.availableVersionKey)
        outcome = .current
    }
    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        guard manualCheck else { return }
        manualCheck = false
        let alert = NSAlert(), t = WindowText(language: AmbientPreferences.read().language)
        if let version = foundVersion {
            alert.messageText = t("Version %@ is available", version)
            alert.informativeText = t("Read what is new, then choose whether to download and install it.")
            alert.addButton(withTitle: t("View Update…"))
            alert.addButton(withTitle: t("Later"))
        } else if error != nil, !noUpdate {
            outcome = .failed
            alert.messageText = t("Could not check for updates")
            alert.informativeText = t("See whether you are online, then try again.")
            alert.addButton(withTitle: t("OK"))
        } else {
            alert.messageText = t("You have the latest version.")
            alert.informativeText = AppVersion.display()
            alert.addButton(withTitle: t("OK"))
        }
        // Sparkle calls this delegate before it releases its active session.
        // A nested modal run loop here can otherwise start a second check too early.
        pendingManualAlert = (alert, foundVersion != nil)
        presentPendingManualResult()
    }
    private func presentPendingManualResult() {
        guard !controller.updater.sessionInProgress, pendingManualAlert != nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.controller.updater.sessionInProgress,
                  let (alert, hasUpdate) = self.pendingManualAlert else { return }
            self.pendingManualAlert = nil
            if alert.runModal() == .alertFirstButtonReturn, hasUpdate {
                self.showAvailableUpdate()
            }
        }
    }
    var supportsGentleScheduledUpdateReminders: Bool { true }
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }
    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        self.updater(controller.updater, didFindValidUpdate: update)
    }
}
#endif
