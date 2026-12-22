import SwiftUI
import Combine
import WidgetKit
import QuotaCore
import OSLog
import Network

@MainActor final class SnapshotController: ObservableObject {
    @Published var snapshot: QuotaSnapshot?
    @Published var status = "Starting…"
    @Published var widgetStatus = "Widget configuration not checked."
    @Published var error: String?
    @Published var refreshing = false
    @Published var retryReason: String?
    @Published var retryDate: Date?
    @Published var customAPIs: [GenericAPIConfiguration] = []
    @Published var validatingAPI = false
    @Published var apiFeedback: String?
    @Published var widgetRegistered: Bool?
    @Published var widgetInstances: Int?
    let usageStore = ObservedUsageStore()
    let apiRegistry = GenericAPIRegistry()
    let codexAccounts = CodexAccountStore()
    let claudeCodeAccounts = ClaudeCodeAccountStore()
    /// Who Terminal's `claude` is signed in as, while Claude Code accounts are saved.
    @Published var currentClaudeIdentity: String?
    /// When Claude Code's settings last changed, as `currentClaudeIdentity` was read.
    var claudeIdentityStamp: Date?
    @Published var accounts: [ProviderAccount] = []
    @Published var currentCodexIdentity: String?
    var currentCodexCredentialRevision: String?
    var accountReloadTask: Task<Void, Never>?
    @Published var accountFeedback: String?
    @Published var providerSetup = ProviderSetupState()
    @Published var signingIn = false
    /// The saved account that is being signed in again, or nil while a new one is added.
    @Published var signingInSourceID: String?
    @Published var switchingAccountID: UUID?
    @Published var accountSwitchStage: String?
    @Published var accountSwitchFeedback: String? {
        didSet {
            feedbackDismissTask?.cancel()
            guard accountSwitchFeedback != nil else { return }
            feedbackDismissTask = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                self?.accountSwitchFeedback = nil
            }
        }
    }
    private var feedbackDismissTask: Task<Void, Never>?
    @Published var menuNavigation = MenuPanelNavigation()
    /// Set while one source is refreshed on request, so only its row shows progress.
    @Published var refreshingSourceID: String?
    @Published var menuPresentationID = 0
    var signInRequestID: UUID?
    @Published var signInPrompt: CodexSignInPrompt?
    var signInTask: Task<Void, Never>?

    var productDefinitions: [ProductDescriptor] { ProviderCatalog.products + customAPIs.map(\.descriptor) + accounts.map(\.descriptor) }
    func providerBaseName(_ id: String) -> String {
        if let account = accounts.first(where: { $0.sourceID == id }) { return ProviderCatalog.name(account.providerID) }
        return customAPIs.first { $0.providerID == id }?.name ?? ProviderCatalog.name(id)
    }
    func providerNickname(_ id: String) -> String? {
        let value = accounts.first { $0.sourceID == id }?.signature ?? platform.preference(id).nickname
        return value.flatMap { $0.isEmpty ? nil : $0 }
    }
    func providerName(_ id: String) -> String {
        providerBaseName(id) + (providerNickname(id).map { " " + $0 } ?? "")
    }
    func saveNickname(_ raw: String, for id: String) {
        let value = ProviderAccount.normalizedSignature(raw)
        guard value.isEmpty || ProviderAccount.validSignature(value) else { return }
        var next = platform, preference = next.preference(id)
        preference.nickname = value.isEmpty ? nil : value; next.display[id] = preference; savePlatform(next)
    }
    @Published var platform: PlatformPreferences
    @Published var preferences: AmbientPreferences
    let onboardingPreview: Bool
    var previewReduceMotion = false
    var coordinator: ProviderRefreshCoordinator?
    /// Tokens by day, service and model, for the overview.
    @Published var activity = TokenActivity()
    private let activityStore = TokenActivityStore()
    private var readingTokenLogs = false
    private var statusPanel: StatusPanelController?
    private let pathMonitor = NWPathMonitor()
    private var wasNetworkAvailable: Bool?
    private var systemObservers: [AnyCancellable] = []
    private var recoveryTask: Task<Void, Never>?
    private var periodicTask: Task<Void, Never>?
    private var catchingUp = false
    /// From the moment the Mac goes to sleep until someone wakes it. In between it wakes by itself for a few seconds,
    /// dozens of times a night. Whatever is begun then is cut off by the next sleep, and a Codex login that was just
    /// being renewed is lost with it.
    private var asleep = false
    private var sleepObserver: SleepObserver?
    /// The controller of the running app, for the app delegate.
    private(set) static weak var running: SnapshotController?
    private var widgetReloadTask: Task<Void, Never>?
    private var lastWidgetFingerprint: [String]?
    private var lastWidgetReload = Date.distantPast
    private let logger = Logger(subsystem: "com.quotaclock", category: "publisher")
    init(onboardingPreview: Bool = false) {
        self.onboardingPreview = onboardingPreview
        let loaded = onboardingPreview ? PlatformPreferences.LoadResult(preferences: PlatformPreferences(), recoveredFromCorruption: false) : PlatformPreferences.loadChecked()
        platform = loaded.preferences
        preferences = onboardingPreview ? AmbientPreferences() : AmbientPreferences.read()
        if onboardingPreview { return } // No storage, Keychain, networking, timers or status item in previews.
        applyAppearance()
        applyLogo()
        // English is the default even when macOS itself uses Chinese.
        if (try? SnapshotLocations.saverPreferences()).map({ FileManager.default.fileExists(atPath: $0.path) }) != true {
            try? preferences.write()
        }
        UserDefaults(suiteName: SnapshotLocations.appGroup)?.set(preferences.effectiveWidgetLanguage.rawValue, forKey: "ui.widgetLanguage")
        if loaded.recoveredFromCorruption {
            self.error = "Could not read saved display settings. Existing data was backed up."
        } else {
            try? platform.save()
        }
        do { customAPIs = try apiRegistry.read() }
        catch { self.error = "Could not load custom API settings. Existing data was preserved." }
        load()
        inspectWidgets()
        statusPanel = StatusPanelController(model: self)
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let available = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                let previous = self.wasNetworkAvailable
                self.wasNetworkAvailable = available
                if available && previous == false { self.scheduleRecovery() }
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "com.quotaclock.connectivity"))
        Self.running = self
        sleepObserver = SleepObserver(prepare: { [weak self] in await self?.pause(for: "sleep", within: .seconds(10)) },
                                      staysAwake: { [weak self] in self?.wokeUp() })
        let system = NSWorkspace.shared.notificationCenter
        systemObservers = [
            system.publisher(for: NSWorkspace.didWakeNotification).sink { [weak self] _ in self?.wokeUp(); self?.scheduleRecovery() },
            system.publisher(for: NSWorkspace.screensDidSleepNotification).sink { [weak self] _ in self?.displaysChanged(asleep: true) },
            system.publisher(for: NSWorkspace.screensDidWakeNotification).sink { [weak self] _ in self?.displaysChanged(asleep: false) },
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification).sink { [weak self] _ in
                if Self.showsMainWindow { self?.catchUp(); self?.readTokenLogs(olderThan: 60) }
            }
        ]
        // The one clock of the app. It mostly finds nothing to do, so the system may let it ring along with other work.
        periodicTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5), tolerance: .seconds(2)) } catch { break }
                guard let self else { break }
                guard !self.asleep else { continue }
                await self.observeCurrentCodexAccount()
                if let stale = try? await self.coordinator?.markStale() { self.show(stale) }
                await self.refreshIfDue()
            }
        }
    }
    deinit {
        periodicTask?.cancel(); recoveryTask?.cancel()
        feedbackDismissTask?.cancel(); accountReloadTask?.cancel(); signInTask?.cancel(); widgetReloadTask?.cancel()
        pathMonitor.cancel()
    }
    #if ONBOARDING_PREVIEW
    /// Pictures are also taken of windows that others cover.
    static let showsMainWindow = true
    #else
    static var showsMainWindow: Bool { NSApp.windows.contains { $0.canBecomeMain && $0.occlusionState.contains(.visible) } }
    #endif
    /// Someone started to look. Whatever was left alone longer than the shortest interval is read now,
    /// or a few seconds after a refresh that is already running.
    func catchUp() {
        wokeUp()
        catchingUp = true
        Task { await refreshIfDue() }
    }
    private func refreshIfDue() async {
        guard let coordinator, !asleep, !refreshing, switchingAccountID == nil else { return }
        let looking = catchingUp
        catchingUp = false
        if await coordinator.hasAutomaticRefreshDue(catchingUp: looking) { await refreshAll(manual: false, catchingUp: looking) }
    }
    private func displaysChanged(asleep: Bool) {
        Task { await coordinator?.setDisplaysAsleep(asleep) }
        if !asleep { wokeUp(); scheduleRecovery() }
    }
    private func wokeUp() {
        guard asleep else { return }
        asleep = false
        logger.notice("Awake: reading goes on")
    }
    /// Begins no more reads, and waits for those that must not be cut off.
    private func pause(for reason: String, within limit: Duration) async {
        asleep = true
        recoveryTask?.cancel()
        let start = ContinuousClock.now
        await codexAccounts.settle(within: limit)
        logger.notice("Paused for \(reason, privacy: .public) after \(Int((ContinuousClock.now - start) / .milliseconds(1))) ms")
    }
    /// Nil when the app can quit at once.
    func prepareToQuit() -> Task<Void, Never>? {
        guard refreshing || switchingAccountID != nil else { return nil }
        return Task { await pause(for: "quitting", within: .seconds(8)) }
    }
    private func scheduleRecovery() {
        // The network comes and goes during the short wakes as well.
        guard !asleep else { return }
        recoveryTask?.cancel()
        recoveryTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            guard let self, !self.asleep, let coordinator = self.coordinator else { return }
            await coordinator.recoverConnectivity()
            self.logger.notice("Connectivity/wake recovery scheduled")
            // If another refresh or account switch is active, the periodic loop picks up the pending work.
            self.catchUp()
        }
    }
    private func updateRetryStatus() async {
        let retry = await coordinator?.retryStatus()
        retryReason = retry?.reason; retryDate = retry?.date
    }
    private func applyAppearance() {
        switch preferences.appearance {
        case .system: NSApp.appearance = nil
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        }
        // Remove window-level overrides left by SwiftUI's preferredColorScheme.
        for window in NSApp.windows { window.appearance = nil }
    }
    func savePreferences(_ next: AmbientPreferences) {
        guard preferences != next else { return }
        if onboardingPreview { preferences = next; applyAppearance(); return }
        do { try next.write() }
        catch { self.error = "Could not save screen saver settings: \(error.localizedDescription)"; return }
        preferences = next
        applyAppearance()
        UserDefaults(suiteName: SnapshotLocations.appGroup)?.set(next.effectiveWidgetLanguage.rawValue, forKey: "ui.widgetLanguage")
        WidgetCenter.shared.reloadAllTimelines()
    }
    func enabled(_ providerID: String) -> Bool {
        if let account = accounts.first(where: { $0.sourceID == providerID }) { return platform.isProductEnabled(account.productID) }
        if snapshot?.providers.first(where: { $0.id == providerID })?.products?.contains(where: \.isRememberedLogin) == true {
            return enabled(DisplaySourceID.provider(of: providerID))
        }
        return productDefinitions.contains { $0.providerID == providerID && platform.isProductEnabled($0.id) }
    }
    /// As large as the Dock shows it.
    func applyLogo() { NSApp.applicationIconImage = AppLogoView.image(platform.appLogo, size: 128, scale: 2) }
    func savePlatform(_ next: PlatformPreferences) {
        // SwiftUI can write the existing MenuBarExtra insertion value during reconciliation.
        // Publishing an unchanged value here creates a scene update feedback loop.
        guard next != platform else { return }
        if onboardingPreview { platform = next; applyLogo(); return }
        do {
            try next.save(); platform = next; applyLogo()
            let policy: NSApplication.ActivationPolicy = next.showDockIcon ? .regular : .accessory
            if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
        }
        catch { self.error = "Could not save display settings"; return }
        Task {
            guard let coordinator else { return }
            do { show(try await coordinator.configure(next)) }
            catch { self.error = "Could not publish display settings" }
        }
    }
    func setProduct(_ id: String, enabled: Bool) {
        guard let definition = productDefinitions.first(where: { $0.id == id }), definition.supported else { return }
        var next = platform
        if enabled {
            next.enabledProducts.insert(id)
            if !(next.connectionOrder ?? []).contains(definition.providerID) {
                next.connectionOrder = (next.connectionOrder ?? []) + [definition.providerID]
            }
        } else { next.enabledProducts.remove(id) }
        guard next != platform else { return }
        if onboardingPreview { platform = next; applyLogo(); return }
        do {
            try next.save(); platform = next; applyLogo()
            let policy: NSApplication.ActivationPolicy = next.showDockIcon ? .regular : .accessory
            if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
        } catch { self.error = "Could not save display settings"; return }
        Task { [weak self] in
            guard let self, let coordinator = self.coordinator else { return }
            do { self.show(try await coordinator.configure(next)) }
            catch { self.error = "Could not publish display settings"; return }
            if enabled, self.switchingAccountID == nil {
                await coordinator.refresh(productID: id) { updated in await MainActor.run { self.show(updated) } }
            }
        }
    }
    func refreshProduct(_ id: String) {
        guard switchingAccountID == nil else { return }
        Task {
            guard let coordinator else { return }
            let controller = self
            await coordinator.refresh(productID: id) { next in await MainActor.run { controller.show(next) } }
        }
    }
    func removeKey(_ product: ProductDescriptor) {
        guard !onboardingPreview else { return }
        do {
            try ProductKeychain(.init(providerID: product.providerID, productID: product.id)).delete()
            status = "API key removed."
            Task {
                if let next = await coordinator?.invalidate(product.id) { show(next) }
                await coordinator?.removeHistory(product.id)
                forgetActivity(source: product.providerID, service: product.providerID, isLast: true)
                refreshProduct(product.id)
            }
        } catch { self.error = "Could not remove API key" }
    }
    private func publisher() throws -> SnapshotPublisher {
        try SnapshotPublisher(shared: SnapshotStore(url: SnapshotLocations.shared()), display: SnapshotStore(url: SnapshotLocations.saverExport()))
    }
    func load() {
        do {
            let writer = try publisher()
            let existing = try? writer.shared.read()
            let safeExisting = existing?.providers.allSatisfy { $0.health != nil } == true ? existing : nil
            let adapters: [any ProductAdapter] = [
                LegacyProductAdapter(CodexProviderAdapter()), LegacyProductAdapter(ClaudeProviderAdapter()),
                DeepSeekProductAdapter(credential: { ProductKeychain(.init(providerID: "deepseek", productID: "deepseek.api")).read() }),
                GLMProvider(), KimiProvider(), KimiAPIProvider(), KimiAPIProvider(international: true),
                BailianProvider(product: "coding-plan", profile: { UserDefaults.standard.string(forKey: "profile.bailian.coding-plan") ?? "default" }),
                BailianProvider(product: "token-plan", profile: { UserDefaults.standard.string(forKey: "profile.bailian.token-plan") ?? "default" }),
                AntigravityProvider(), GeminiWebSession.shared.adapter()] + ProviderEngineCatalog.all.map { ProviderEngineAdapter(definition: $0) } + customAPIs.map { GenericAPIProduct(configuration: $0, store: usageStore) }
            coordinator = ProviderRefreshCoordinator(adapters: adapters, publisher: writer, existing: safeExisting, preferences: platform,
                history: QuotaHistoryStore(), historyScope: { $0 == "claude-code.subscription" ? UserDefaults.standard.string(forKey: "claude.loginSource") ?? "code" : nil })
            Task {
                guard let coordinator else { return }
                do {
                    try await enableAccountConnections()
                    await reloadAccounts()
                    try initializeDisplayOrdering()
                    show(try await coordinator.configure(platform))
                    status = safeExisting == nil ? "Real providers ready; Phase 0 mock data removed." : "Last-known snapshot loaded."
                    // Respect per-service cooldowns (e.g. Claude 5-min limit) on restart when a valid snapshot already exists.
                    await refreshAll(manual: safeExisting == nil)
                } catch { self.error = "Snapshot publication failed: \(error.localizedDescription)" }
            }
        } catch { self.error = "Storage unavailable: \(error.localizedDescription)" }
    }
    func show(_ next: QuotaSnapshot) {
        if let current = snapshot, next.generatedAt < current.generatedAt { return }
        if !onboardingPreview { QuotaNotifications.shared.consume(next, language: preferences.language) }
        snapshot = next
        if !onboardingPreview { followLogins(next) }
        if !onboardingPreview { updateActivity { await $0.record(next.providers) } }
        scheduleWidgetReload(for: next)
        logger.notice("Published revision=\(next.revision.uuidString, privacy: .public) providers=\(next.providers.count)")
    }
    /// A nickname and the other choices for a source belong to its login. When another login of the product is read,
    /// the two change places: the source read now keeps its ID, a remembered one has an ID of its own.
    private func followLogins(_ next: QuotaSnapshot) {
        var preferences = platform
        for source in next.providers where source.account == nil {
            guard let product = source.products?.first(where: { $0.accountKey != nil && !$0.isRememberedLogin }), let key = product.accountKey else { continue }
            let stored = "login.signedIn." + product.id, before = UserDefaults.standard.string(forKey: stored)
            if before != key { UserDefaults.standard.set(key, forKey: stored) }
            guard let before, before != key else { continue }
            let left = DisplaySourceID.make(provider: product.providerID, account: LoginKey.accountID(product.id, before))
            let back = DisplaySourceID.make(provider: product.providerID, account: LoginKey.accountID(product.id, key))
            let mine = preferences.display[source.id]
            preferences.display[source.id] = preferences.display[back]; preferences.display[left] = mine; preferences.display[back] = nil
        }
        savePlatform(preferences)
    }
    private func updateActivity(_ change: @escaping @Sendable (TokenActivityStore) async -> TokenActivity) {
        let store = activityStore
        Task {
            let next = await change(store)
            if next != activity { activity = next }
            shareTokens()
        }
    }
    /// Hands the days counted here to the widgets and the screen saver, so that all of them tell the same figures.
    private func shareTokens() {
        guard let coordinator, let snapshot else { return }
        let next = activity.recent(sources: snapshot.providers.map { ($0.id, $0.baseProviderID) }, now: .now)
        guard next != snapshot.tokens else { return }
        Task {
            do { if let published = try await coordinator.setTokens(next) { show(published) } }
            catch { logger.error("Token days not published: \(String(describing: type(of: error)), privacy: .public)") }
        }
    }
    /// Counts the local logs again, unless that happened within `age`.
    func readTokenLogs(olderThan age: TimeInterval) {
        guard !onboardingPreview, !readingTokenLogs else { return }
        readingTokenLogs = true
        let services = Set(connectedSources.map { quota($0).baseProviderID }), store = activityStore
        Task {
            let next = await store.readLogs(of: services, olderThan: age)
            if next != activity { activity = next }
            readingTokenLogs = false
            shareTokens()
        }
    }
    func forgetActivity(source: String, service: String, isLast: Bool) {
        updateActivity { await $0.remove(source: source, service: service, isLast: isLast) }
    }
    private func scheduleWidgetReload(for next: QuotaSnapshot) {
        guard !onboardingPreview else { return }
        // Reading times change with every refresh without changing a figure. Still, figures must not look old on a widget.
        let fingerprint = Self.widgetFingerprint(next)
        guard fingerprint != lastWidgetFingerprint || Date().timeIntervalSince(lastWidgetReload) >= 600 else { return }
        lastWidgetFingerprint = fingerprint
        widgetReloadTask?.cancel()
        widgetReloadTask = Task {
            do { try await Task.sleep(for: .milliseconds(1500)) } catch { return }
            lastWidgetReload = Date()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
    private static func widgetFingerprint(_ snapshot: QuotaSnapshot) -> [String] {
        let now = Date()
        let sources = snapshot.forSurface(.widget).providers.map { provider in
            let source = SourcePresentation(provider, now: now)
            let windows = source.windows.map { "\($0.id) \(Int($0.remaining.rounded())) \($0.notStarted ? 0 : Int((($0.resetAt?.timeIntervalSince1970 ?? 0) / 120).rounded()))" }
            return ([source.id, source.nickname ?? "", source.plan ?? "", source.headline ?? "", String(source.isOutdated(at: now)), String(provider.bankResetCount ?? -1)] + windows).joined(separator: "|")
        }
        let tokens = snapshot.tokens.map { [$0.end] + ($0.services.merging($0.sources) { $1 }).sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" } } ?? []
        return [snapshot.hero?.id ?? "", snapshot.overviewProviders.map(\.id).joined(separator: "|")] + sources + tokens
    }
    func refreshAll(manual: Bool = true, catchingUp: Bool = false) async {
        guard let coordinator, !refreshing, switchingAccountID == nil else { return }
        refreshing = true
        defer { refreshing = false }
        await reloadAccounts()
        let controller = self
        await coordinator.refreshAll(manual: manual, catchingUp: catchingUp) { next in
            await MainActor.run { controller.show(next) }
        }
        if let stale = try? await coordinator.markStale() { show(stale) }
        await updateRetryStatus()
        refreshing = false
        // Often enough to keep a record of every day. The overview asks more often while it is open.
        readTokenLogs(olderThan: manual ? 30 : 3_600)
        status = await coordinator.lastPublicationFailed() ? "Refresh finished; display export needs repair." : "Refresh finished."
    }
    func refresh(_ id: String) {
        guard let coordinator, !refreshing, switchingAccountID == nil else { return }
        refreshing = true; refreshingSourceID = id
        Task {
            defer { refreshing = false; refreshingSourceID = nil }
            let controller = self
            await coordinator.refresh(providerID: id) { next in
                await MainActor.run { controller.show(next) }
            }
            await updateRetryStatus()
            refreshing = false
        }
    }
    func setEnabled(_ id: String, value: Bool) {
        var next = platform
        let definitions = productDefinitions.filter { $0.providerID == id && $0.supported }
        if value, let first = definitions.first { next.enabledProducts.insert(first.id) }
        else { for product in definitions { next.enabledProducts.remove(product.id) } }
        guard next != platform else { return }
        if onboardingPreview { platform = next; applyLogo(); return }
        do {
            try next.save(); platform = next; applyLogo()
            let policy: NSApplication.ActivationPolicy = next.showDockIcon ? .regular : .accessory
            if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
        } catch { self.error = "Could not save display settings"; return }
        Task { [weak self] in
            guard let self, let coordinator = self.coordinator else { return }
            do { self.show(try await coordinator.configure(next)) }
            catch { self.error = "Could not publish display settings"; return }
            if value { self.refresh(id) }
        }
    }
    func repairExport() {
        guard !onboardingPreview else { return }
        Task { [weak self] in
            guard let self else { return }
            do {
                if let coordinator = self.coordinator { try await coordinator.repairDisplay() }
                else { try self.publisher().repairDisplay() }
                self.status = "Display replica repaired."
            } catch { self.error = error.localizedDescription }
        }
    }
    func copyDiagnostics() {
        let lines = ["QuotaClock diagnostics", "version: \(AppVersion.display())", "build: \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown")", "revision: \(snapshot?.revision.uuidString ?? "none")"] +
            (snapshot?.providers.flatMap { provider in
                provider.activeProducts.map { product in
                    "\(product.id): state=\(product.health?.state.rawValue ?? "unknown") meters=\(product.meters.count) reliability=\(product.meters.first?.reliability.rawValue ?? "unknown") lastSuccess=\(product.health?.lastSuccess?.ISO8601Format() ?? "none")"
                }
            } ?? [])
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        status = "Sanitized diagnostics copied."
    }
    func inspectWidgets() {
        guard !onboardingPreview else { return }
        Task {
            let registered = await Task.detached { () -> Bool? in
                let process = Process(); let output = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
                process.arguments = ["-m", "-i", "com.quotaclock.app.providerwidget"]
                process.standardOutput = output; process.standardError = FileHandle.nullDevice
                do {
                    try process.run()
                    try? output.fileHandleForWriting.close()
                    let deadline = Date().addingTimeInterval(3)
                    let readTask = Task.detached { output.fileHandleForReading.readDataToEndOfFile() }
                    while process.isRunning && Date() < deadline {
                        try await Task.sleep(nanoseconds: 50_000_000)
                    }
                    if process.isRunning {
                        process.terminate()
                        process.waitUntilExit()
                        readTask.cancel()
                        return nil
                    }
                    process.waitUntilExit()
                    guard process.terminationStatus == 0 else { return nil }
                    let text = String(decoding: await readTask.value, as: UTF8.self)
                    return text.contains("com.quotaclock.app.providerwidget")
                } catch { return nil }
            }.value
            widgetRegistered = registered
        }
        WidgetCenter.shared.getCurrentConfigurations { result in
            Task { @MainActor in
                switch result {
                case .success(let widgets):
                    let count = widgets.filter { SnapshotLocations.widgetKinds.contains($0.kind) }.count
                    self.widgetInstances = count
                    self.widgetStatus = "Configured QuotaClock widgets: \(count)."
                case .failure: self.widgetStatus = "Widget configuration check failed."
                }
            }
        }
    }
}

#if !ONBOARDING_PREVIEW
final class QuotaClockAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(PlatformPreferences.load().showDockIcon ? .regular : .accessory)
    }
    /// The menu bar item, refresh and alerts go on without a window.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    /// Quitting ends the programs that read the quotas. One of them may be renewing a Codex login at this moment.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let pending = MainActor.assumeIsolated({ SnapshotController.running?.prepareToQuit() }) else { return .terminateNow }
        Task { @MainActor in await pending.value; sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { AppNavigator.shared.showMain() }
        return !hasVisibleWindows
    }
}

@main struct QuotaClockApp: App {
    @NSApplicationDelegateAdaptor(QuotaClockAppDelegate.self) private var appDelegate
    @StateObject private var model = SnapshotController()
    init() { ThinScrollers.use() }
    var body: some Scene {
        Window("QuotaClock", id: AppNavigator.mainWindow) { QuotaClockRootView(model: model) }
            .defaultSize(MainWindowView.defaultSize)
            .windowResizability(.contentMinSize)
            .commands { AppCommands(model: model) }
    }
}

#endif

/// Feeds the panel from the live model. Navigation lives in the model because keyboard events
/// arrive through the panel's event monitor.
/// Whether the panel can be seen. A closed one shows nothing: its "updated … ago" would otherwise go on counting every second.
@MainActor @Observable final class MenuPanelPresence { var isOpen = false }

struct MenuSnapshotView: View {
    @ObservedObject private var updater = AppUpdater.shared
    @ObservedObject var model: SnapshotController
    let presence: MenuPanelPresence
    let actions: MenuPanelActions
    var body: some View { if presence.isOpen { panel } }
    @ViewBuilder private var panel: some View {
        let others = model.accounts.filter { $0.providerID == "codex" && $0.identityKey != model.currentCodexIdentity }
        let busy = model.signingIn || model.switchingAccountID != nil
        MenuPanelView(snapshot: model.connectedSources.isEmpty ? nil : model.snapshot, language: model.preferences.effectiveMenuLanguage, navigation: model.menuNavigation,
            status: MenuPanelStatus(refreshing: model.refreshing, refreshingSourceID: model.refreshingSourceID,
                retryReason: model.retryReason, retryDate: model.retryDate,
                hasConfiguredProviders: !model.connectedSources.isEmpty, hasAvailableUpdate: updater.hasAvailableUpdate,
                switchableIDs: busy ? [] : Set(others.map(\.sourceID)),
                signInIDs: Set(others.filter { !$0.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch }.map(\.sourceID)),
                switchingSourceID: model.accounts.first { $0.id == model.switchingAccountID }?.sourceID,
                switchingStage: model.accountSwitchStage, feedback: model.accountSwitchFeedback),
            actions: actions, detailedFeature: model.platform.menuBarHeroLarge,
            presentationID: model.menuPresentationID, forceReducedMotion: model.previewReduceMotion)
            // Reopening starts hidden, without a frame of the previous fully revealed cards.
            .id(model.menuPresentationID)
    }
}
