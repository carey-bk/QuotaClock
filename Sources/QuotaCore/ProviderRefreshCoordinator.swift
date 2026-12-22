import Foundation
import os

let refreshLog = Logger(subsystem: "com.quotaclock", category: "refresh")

/// Main-app owner. Scheduling, health, backoff and reconciliation are per Product.
public actor ProviderRefreshCoordinator {
    private var adapters: [String: any ProductAdapter]
    private let publisher: SnapshotPublisher
    private var snapshot: QuotaSnapshot
    private var preferences: PlatformPreferences
    private var products: [String: ProductQuota] = [:]
    private var failures: [String: Int] = [:]
    private var retryAfter: [String: Date] = [:]
    private var inFlight: Set<String> = []
    private var inFlightTasks: [String: Task<Reading, Never>] = [:]
    /// When a read began, also if its outcome could not be published.
    private var attempted: [String: Date] = [:]
    private var loginAtRead: [String: String] = [:]
    /// The login that did not work. A source is read again as soon as its login is another one.
    private var rejectedLogin: [String: String] = [:]
    /// One source must never keep all others from being read, however long a program or a permission dialog behind it takes.
    private let readLimit: Duration
    private struct Reading: Sendable {
        let id: String, version: Int, scope: String?, result: Result<ProductQuota, Error>, attempt: Date
        /// Given up on while it goes on. It must end before the source is read again.
        var overdue = false
    }
    private var generation: [String: Int] = [:]
    private var publishSequence: UInt64 = 0
    private var connectivityFailures: Set<String> = []
    private var lastRecovery: Date?
    private var publicationFailed = false
    private var refreshAfterCredentialChange: Set<String> = []
    private var displaysAsleep = false
    private var history: QuotaHistoryStore?
    /// Names the login behind a product that can switch logins without changing identity.
    private let historyScope: @Sendable (String) -> String?
    public static let freshnessThreshold: TimeInterval = 15 * 60

    public init(adapters: [any ProductAdapter], publisher: SnapshotPublisher, existing: QuotaSnapshot?, preferences: PlatformPreferences,
                history: QuotaHistoryStore? = nil, historyScope: @escaping @Sendable (String) -> String? = { _ in nil },
                readLimit: Duration = .seconds(180)) {
        self.history = history; self.historyScope = historyScope; self.readLimit = readLimit
        self.adapters = Dictionary(uniqueKeysWithValues: adapters.map { ($0.descriptor.id, $0) })
        self.publisher = publisher; self.preferences = preferences
        snapshot = existing ?? QuotaSnapshot(generatedAt: .now, providers: [])
        for provider in snapshot.providers where provider.health != nil {
            for product in provider.activeProducts { products[product.id] = product }
        }
        let activeProviders = Set(products.values.filter { preferences.isProductEnabled($0.id) }.map(\.sourceID))
        snapshot.providers.removeAll { !activeProviders.contains($0.id) || $0.health == nil }
    }
    public init(adapters: [any ProviderAdapter], publisher: SnapshotPublisher, existing: QuotaSnapshot?, enabled: Set<String>) {
        history = nil; historyScope = { _ in nil }; readLimit = .seconds(180)
        let wrapped = adapters.map { LegacyProductAdapter($0) }
        self.adapters = Dictionary(uniqueKeysWithValues: wrapped.map { ($0.descriptor.id, $0) })
        self.publisher = publisher
        var prefs = PlatformPreferences(); prefs.codexMultiAccount = false
        prefs.enabledProducts = Set(enabled.map(ProviderCatalog.legacyProductID))
        preferences = prefs
        snapshot = existing ?? QuotaSnapshot(generatedAt: .now, providers: [])
        for provider in snapshot.providers where provider.health != nil {
            for product in provider.activeProducts { products[product.id] = product }
        }
        snapshot.providers.removeAll { !enabled.contains($0.id) || $0.health == nil }
    }
    public func register(_ adapter: any ProductAdapter) {
        let id = adapter.descriptor.id
        generation[id, default: 0] += 1
        adapters[id] = adapter
        connectivityFailures.remove(id)
        refreshAfterCredentialChange.insert(id)
        retryAfter[id] = nil; failures[id] = nil
        if let account = adapter as? CodexAccountAdapter {
            if products[id] == nil {
                products[id] = ProductQuota(id: id, providerID: adapter.descriptor.providerID,
                    displayName: adapter.descriptor.displayName, meters: [], at: .distantPast)
            }
            products[id]?.account = account.presentation; products[id]?.accountLabel = account.accountLabel
        }
    }
    public func register(_ registrations: [any ProductAdapter]) {
        // Apply every current-account marker in one actor turn, before any refresh can publish.
        for adapter in registrations { register(adapter) }
    }
    public func unregister(_ id: String) {
        generation[id, default: 0] += 1
        inFlightTasks.removeValue(forKey: id)?.cancel()
        inFlight.remove(id)
        adapters[id] = nil; products[id] = nil; retryAfter[id] = nil; attempted[id] = nil; rejectedLogin[id] = nil
        connectivityFailures.remove(id)
        refreshAfterCredentialChange.remove(id)
    }
    public func current() -> QuotaSnapshot { snapshot }
    public func latestSequence() -> UInt64 { publishSequence }
    public func repairDisplay() throws { try publisher.repairDisplay(); publicationFailed = false }
    public func history(_ productID: String) -> QuotaHistory {
        if let remembered = LoginKey.split(productID) { return history?.history(remembered.product, scope: remembered.key) ?? QuotaHistory() }
        // A saved account shown with the readings of the same login read otherwise has that login's history.
        if let plain = mergedPlain(of: productID) { return history?.history(plain.id, scope: scope(of: plain.id)) ?? QuotaHistory() }
        let own = history?.history(productID, scope: scope(of: productID)) ?? QuotaHistory()
        guard let saved = products[productID], saved.account != nil, saved.meters.allSatisfy({ own.points($0.id).isEmpty }),
              let key = saved.accountKey ?? (adapters[productID] as? any AccountProductAdapter)?.loginKey else { return own }
        // After a launch the figures kept from last time may be those of the other reading, which has yet to arrive.
        for other in adapters.values.map(\.descriptor) where other.providerID == saved.providerID && other.id != productID {
            if let theirs = history?.history(other.id, scope: key), saved.meters.contains(where: { !theirs.points($0.id).isEmpty }) { return theirs }
        }
        return own
    }
    private func mergedPlain(of id: String) -> ProductQuota? {
        guard let saved = products[id], saved.account != nil, let key = saved.accountKey else { return nil }
        return products.values.first { $0.account == nil && !$0.isRememberedLogin && $0.providerID == saved.providerID && $0.accountKey == key &&
            $0.health?.state == .healthy && preferences.isProductEnabled($0.id) }
    }
    /// A product that names its login keeps a history for each.
    private func scope(of id: String) -> String? { products[id]?.accountKey ?? historyScope(id) }
    /// Forgets a login that is not signed in, with its history.
    public func forget(_ productID: String) throws -> QuotaSnapshot? {
        guard let remembered = LoginKey.split(productID), products[productID] != nil else { return nil }
        products[productID] = nil
        history?.remove(remembered.product, scope: remembered.key)
        return try publish(at: .now)
    }
    /// How often the product is really read: the chosen interval, or the service's own limit when that is longer.
    /// `longest` applies while its figures stand still.
    public func refreshInterval(_ productID: String) -> (seconds: TimeInterval, longest: TimeInterval, limitedByService: Bool)? {
        guard let adapter = adapters[productID] else { return nil }
        let chosen = preferences.refreshPreference, minimum = adapter.minimumRefreshInterval
        return (max(chosen.interval, minimum), chosen.longestInterval(minimum: minimum), minimum > chosen.interval)
    }
    public func setDisplaysAsleep(_ value: Bool) { displaysAsleep = value }
    /// `catchingUp` stands for someone who just started to look: only the shortest interval counts.
    private func nextRefresh(_ id: String, _ adapter: any ProductAdapter, catchingUp: Bool) -> Date {
        if refreshAfterCredentialChange.contains(id) { return .distantPast }
        if let rejected = rejectedLogin[id], (adapter.loginStamp ?? "") != rejected { return .distantPast }
        let product = products[id], attempt = [product?.health?.lastAttempt, attempted[id]].compactMap { $0 }.max()
        return preferences.refreshPreference.nextRefresh(after: attempt, minimum: adapter.minimumRefreshInterval, retryAfter: retryAfter[id],
            unchangedSince: catchingUp ? nil : product?.metricChangedAt,
            nextReset: attempt.flatMap { attempt in product?.meters.compactMap(\.resetAt).filter { $0 > attempt }.min() },
            displaysAsleep: displaysAsleep && !catchingUp)
    }
    /// For removed accounts, APIs and keys.
    public func removeHistory(_ productID: String) { history?.remove(productID) }
    public func lastPublicationFailed() -> Bool { publicationFailed }
    public func setEnabled(_ ids: Set<String>) throws -> QuotaSnapshot {
        var next = preferences
        next.enabledProducts = Set(adapters.values.filter { ids.contains($0.descriptor.providerID) }.map { $0.descriptor.id })
        return try configure(next)
    }
    public func configure(_ next: PlatformPreferences) throws -> QuotaSnapshot {
        let previous = preferences
        var cancelledIDs: [String] = []
        for id in preferences.enabledProducts.union(next.enabledProducts)
            where preferences.isProductEnabled(id) != next.isProductEnabled(id) {
            generation[id, default: 0] += 1
            retryAfter[id] = nil; failures[id] = 0
            if !next.isProductEnabled(id) { cancelledIDs.append(id) }
        }
        preferences = next
        do {
            let published = try publish(at: .now)
            for id in cancelledIDs {
                inFlightTasks.removeValue(forKey: id)?.cancel()
                inFlight.remove(id)
            }
            return published
        } catch {
            preferences = previous
            publicationFailed = true
            throw error
        }
    }
    public func setHero(_ selection: HeroSelection) throws -> QuotaSnapshot {
        snapshot.heroSelection = selection
        return try publish(at: .now)
    }
    /// Republishes when the counted tokens changed. Nil otherwise.
    public func setTokens(_ tokens: TokenDays) throws -> QuotaSnapshot? {
        guard tokens != snapshot.tokens else { return nil }
        let previous = snapshot.tokens
        snapshot.tokens = tokens
        do { return try publish(at: .now) }
        catch { snapshot.tokens = previous; throw error }
    }
    public func hasAutomaticRefreshDue(at date: Date = .now, catchingUp: Bool = false) -> Bool {
        preferences.enabledProducts.contains { id in
            guard preferences.isProductEnabled(id), let adapter = adapters[id], !inFlight.contains(id) else { return false }
            return nextRefresh(id, adapter, catchingUp: catchingUp) <= date
        }
    }
    /// Only transport failures bypass backoff; authentication and rate limits retain their schedule.
    public func recoverConnectivity(at date: Date = .now) {
        guard lastRecovery.map({ date.timeIntervalSince($0) >= 30 }) ?? true else { return }
        lastRecovery = date
        for id in connectivityFailures where preferences.isProductEnabled(id) {
            retryAfter[id] = nil
            failures[id] = 0
            refreshAfterCredentialChange.insert(id)
        }
    }
    public func retryStatus() -> (reason: String, date: Date)? {
        let pending = retryAfter.filter { preferences.isProductEnabled($0.key) && adapters[$0.key] != nil }
        guard let next = pending.min(by: { $0.value < $1.value }) else { return nil }
        return (products[next.key]?.health?.reason ?? "Request failed", next.value)
    }
    public func refreshAll(manual: Bool = false, catchingUp: Bool = false, onUpdate: @Sendable (QuotaSnapshot) async -> Void) async {
        await refresh(ids: preferences.enabledProducts.sorted(), manual: manual, catchingUp: catchingUp, onUpdate: onUpdate)
    }
    public func refresh(providerID: String, onUpdate: @Sendable (QuotaSnapshot) async -> Void) async {
        await refresh(ids: adapters.values.filter { $0.descriptor.providerID == providerID }.map { $0.descriptor.id }, manual: true, onUpdate: onUpdate)
    }
    public func refresh(productID: String, onUpdate: @Sendable (QuotaSnapshot) async -> Void) async {
        await refresh(ids: [productID], manual: true, onUpdate: onUpdate)
    }
    /// Credential replacement invalidates any response produced using the previous identity.
    public func invalidate(_ productID: String) -> QuotaSnapshot? {
        generation[productID, default: 0] += 1
        inFlightTasks.removeValue(forKey: productID)?.cancel()
        inFlight.remove(productID)
        retryAfter[productID] = nil; attempted[productID] = nil; rejectedLogin[productID] = nil
        refreshAfterCredentialChange.insert(productID)
        // A different credential/profile must not inherit another account's healthy values.
        products[productID] = nil
        do { return try publish(at: .now) }
        catch { publicationFailed = true; return nil }
    }
    private func refresh(ids: [String], manual: Bool, catchingUp: Bool = false, onUpdate: @Sendable (QuotaSnapshot) async -> Void) async {
        await withTaskGroup(of: Reading.self) { group in
            for id in ids {
                guard preferences.isProductEnabled(id), let adapter = adapters[id], !inFlight.contains(id),
                      manual || nextRefresh(id, adapter, catchingUp: catchingUp) <= .now else { continue }
                refreshAfterCredentialChange.remove(id)
                inFlight.insert(id)
                attempted[id] = .now; loginAtRead[id] = adapter.loginStamp ?? ""; rejectedLogin[id] = nil
                let version = generation[id, default: 0], scope = historyScope(id)
                let task = Task<Reading, Never> {
                    let now = Date()
                    do {
                        let product = try await adapter.fetchProduct(at: now).validated()
                        guard product.id == id, product.providerID == adapter.descriptor.providerID else { throw ProviderFetchError.invalidResponse }
                        return Reading(id: id, version: version, scope: scope, result: .success(product), attempt: now)
                    } catch { return Reading(id: id, version: version, scope: scope, result: .failure(error), attempt: now) }
                }
                inFlightTasks[id] = task
                group.addTask { [readLimit] in
                    let late = Reading(id: id, version: version, scope: scope, result: .failure(ProviderFetchError.timeout), attempt: .now, overdue: true)
                    return await Self.outcome(of: task, within: readLimit, otherwise: late) { await self.ended(id, version: version) }
                }
            }
            for await reading in group {
                let id = reading.id, version = reading.version, scope = reading.scope, result = reading.result, attempt = reading.attempt
                if generation[id, default: 0] == version, !reading.overdue { ended(id, version: version) }
                guard preferences.isProductEnabled(id), generation[id, default: 0] == version else { continue }
                if case .failure(let error) = result, error is CancellationError { attempted[id] = nil; continue }
                // Signing in or switching has the account for a moment. That says nothing about its quota.
                if case .failure(let error as AccountError) = result, error == .busy { retryAfter[id] = Date().addingTimeInterval(30); continue }
                let previousProduct = products[id]
                reconcile(id: id, result: result, attemptedAt: attempt)
                // A login switched while the request was in flight leaves its owner unknown.
                if case .success = result, let product = products[id], product.accountKey != nil || scope == historyScope(id) {
                    history?.record(product, scope: product.accountKey ?? scope, at: product.health?.lastSuccess ?? attempt)
                }
                do { await onUpdate(try publish(at: .now)) }
                catch {
                    // Roll back the offending product update so one invalid provider never poisons future publishes.
                    products[id] = previousProduct
                    publicationFailed = true
                    if let canonical = try? publisher.shared.read() { snapshot = canonical; await onUpdate(canonical) }
                }
            }
        }
    }
    private func ended(_ id: String, version: Int) {
        guard generation[id, default: 0] == version else { return }
        inFlight.remove(id)
        inFlightTasks.removeValue(forKey: id)
    }
    /// The task's outcome, or `late` when it takes longer than `limit`. `ended` is called once such a task is over after all.
    private static func outcome(of task: Task<Reading, Never>, within limit: Duration, otherwise late: Reading,
                                ended: @escaping @Sendable () async -> Void) async -> Reading {
        let (stream, answers) = AsyncStream.makeStream(of: Reading.self)
        Task { answers.yield(await task.value); answers.finish() }
        let alarm = Task {
            // Time spent asleep does not count.
            do { try await Task.sleep(for: limit, clock: .suspending) } catch { return }
            answers.yield(late); answers.finish()
        }
        defer { alarm.cancel() }
        let first = await withTaskCancellationHandler { await stream.first { _ in true } } onCancel: { task.cancel() }
        guard let first else { return await task.value }
        if first.overdue {
            task.cancel()
            Task { _ = await task.value; await ended() }
        }
        return first
    }
    private func reconcile(id: String, result: Result<ProductQuota, Error>, attemptedAt: Date) {
        let completedAt = Date()
        switch result {
        case .success(var product):
            if let account = adapters[id] as? any AccountProductAdapter {
                product.account = account.presentation; product.accountLabel = account.accountLabel
            }
            else { adopt(&product, id: id, at: completedAt) }
            connectivityFailures.remove(id)
            failures[id] = 0; retryAfter[id] = nil
            product.health = ProviderHealth(state: .healthy, lastAttempt: attemptedAt, lastSuccess: completedAt)
            if let old = products[id] {
                let changed = preferences.providerDisplay != nil ? Self.quotaValuesChanged(old, product) :
                    Self.productChanged(old, product, choice: preferences.preference(product.sourceID).primaryMeterID)
                product.metricChangedAt = changed ? completedAt : old.metricChangedAt
            } else { product.metricChangedAt = completedAt }
            products[id] = product
        case .failure(let error):
            // Error values carry no credentials; published snapshots keep only the health state.
            refreshLog.error("\(id, privacy: .public) refresh failed: \(String(describing: error), privacy: .public)")
            connectivityFailures.remove(id)
            if let fetchError = error as? ProviderFetchError {
                switch fetchError {
                case .unavailable, .timeout: connectivityFailures.insert(id)
                default: break
                }
            } else if error is URLError { connectivityFailures.insert(id) }
            let state = (error as? ProviderFetchError)?.healthState ?? .error
            let needsLogin = state == .authenticationRequired || (error as? ProviderFetchError) == .loginPaused
            if needsLogin { rejectedLogin[id] = loginAtRead[id] }
            let count = min(6, failures[id, default: 0] + 1); failures[id] = count
            retryAfter[id] = completedAt.addingTimeInterval(needsLogin ? 15 * 60 : min(3600, 300 * pow(2, Double(count - 1))))
            guard let adapter = adapters[id] else { return }
            let descriptor = adapter.descriptor
            var product = products[id] ?? ProductQuota(id: id, providerID: descriptor.providerID,
                displayName: descriptor.displayName, meters: [], at: .distantPast)
            if let accountAdapter = adapter as? CodexAccountAdapter { product.account = accountAdapter.presentation; product.accountLabel = accountAdapter.accountLabel }
            let success = product.health?.lastSuccess
            // A throttled poll on still-fresh data is not news: keep showing it as current
            // and let the normal freshness threshold decide when it goes stale.
            if state == .rateLimited, let success, let health = product.health, health.state == .healthy,
               completedAt.timeIntervalSince(success) < Self.freshnessThreshold {
                product.health = ProviderHealth(state: .healthy, lastAttempt: attemptedAt, lastSuccess: success,
                    reason: nil, usingLastKnownGood: false)
                products[id] = product
                return
            }
            product.health = ProviderHealth(state: success != nil && state != .authenticationRequired ? .stale : state,
                lastAttempt: attemptedAt, lastSuccess: success,
                reason: (error as? ProviderFetchError)?.errorDescription ?? (error as? AccountError)?.errorDescription ?? "Request failed", usingLastKnownGood: success != nil)
            products[id] = product
        }
    }
    private func trend(_ provider: ProviderQuota, at date: Date) -> QuotaTrend? {
        guard let product = provider.selectedProduct, self.history != nil else { return nil }
        let past = history(product.id)
        if let limit = SourcePresentation.primaryLimit(provider) {
            return past.trend(limit.id, window: QuotaPace.window(for: limit), at: date)
        }
        return provider.primaryMeter.flatMap { past.trend($0.id, window: nil, at: date) }
    }
    /// Keeps each login of a product apart. One that is no longer signed in stays as it was last read.
    private func adopt(_ product: inout ProductQuota, id: String, at date: Date) {
        let previous = products[id]
        if product.accountKey == nil, let key = previous?.accountKey {
            product.accountKey = key
            if product.accountLabel == nil { product.accountLabel = previous?.accountLabel }
        }
        guard let key = product.accountKey else { return }
        if let previous, let old = previous.accountKey, old != key {
            if let kept = previous.remembered(at: date) { products[kept.id] = kept }
        } else if previous?.accountKey == nil {
            sortHistory(id, key: key, like: product)
        }
        products[LoginKey.rememberedID(id, key)] = nil
    }
    /// The first reading that names its login takes over the history read before. Antigravity's is sorted by the
    /// account changes the agy-powertools plugin noted, where there are any, and the other accounts are remembered.
    private func sortHistory(_ id: String, key: String, like product: ProductQuota) {
        guard var store = history, !store.exists(id, scope: key) else { return }
        let before = historyScope(id), past = store.history(id, scope: before)
        guard !past.series.isEmpty else { return }
        var parts = [key: past], labels: [String: String] = [:]
        if id == AntigravityProvider.productID {
            let timeline = AntigravitySignIn.timeline()
            let changes = timeline.compactMap { entry in LoginKey.make("antigravity", entry.email).map { (at: entry.since, key: $0) } }
            for entry in timeline { if let other = LoginKey.make("antigravity", entry.email) { labels[other] = AccountLabel.masked(entry.email) } }
            if changes.contains(where: { $0.key == key }) { parts = past.split(by: changes) }
        }
        for (login, part) in parts { store.replace(id, scope: login, with: part) }
        store.remove(id, scope: before)
        history = store
        for (login, part) in parts where login != key {
            if let kept = product.remembered(key: login, label: labels[login], history: part) { products[kept.id] = kept }
        }
        refreshLog.notice("\(id, privacy: .public) history sorted into \(parts.count, privacy: .public) logins")
    }
    private func publish(at date: Date) throws -> QuotaSnapshot {
        // Terminal's Claude Code, or Claude Desktop, as the Claude source is set to read.
        let claudeApp = historyScope("claude-code.subscription") == "desktop" ? "Desktop" : "Code"
        let shown = Self.mergingSavedLogins(apps: { $0.providerID == ClaudeCodeAccountStore.providerID ? claudeApp : nil }, products.values.filter {
            preferences.isProductEnabled($0.id) && ($0.account == nil || adapters[$0.id] != nil || $0.isRememberedLogin)
        }.map { $0.refilled(at: date) })
        let groups = Dictionary(grouping: shown, by: \.sourceID)
        var providers = groups.map { id, values -> ProviderQuota in
            let ordered = values.sorted { a, b in
                let x = ProviderCatalog.products.firstIndex { $0.id == a.id } ?? Int.max
                let y = ProviderCatalog.products.firstIndex { $0.id == b.id } ?? Int.max
                return x == y ? a.id < b.id : x < y
            }
            var provider = ProviderQuota(id: id, displayName: ProviderCatalog.providers.first { $0.id == id }?.displayName ?? ordered.first?.displayName ?? id, planName: nil, limits: [], lastUpdated: date)
            provider.account = ordered.first?.account; provider.accountLabel = ordered.first?.accountLabel
            provider.loginSources = ordered.first?.loginSources
            provider.displayName = ProviderCatalog.providers.first { $0.id == ordered.first?.providerID }?.displayName ?? provider.displayName
            provider.products = ordered
            provider.displayPreference = preferences.preference(id)
            provider = provider.selecting()
            provider.trend = trend(provider, at: date)
            let old = snapshot.providers.first { $0.id == id }
            let selectedChanged = old?.selectedProduct?.id != provider.selectedProduct?.id || old?.primaryMeter?.id != provider.primaryMeter?.id
            if preferences.providerDisplay != nil {
                provider.quotaChangedAt = ordered.filter { $0.meters.contains { $0.kind.drivesAutoHero } }
                    .map(\.metricChangedAt).max() ?? .distantPast
            } else {
                provider.quotaChangedAt = selectedChanged && old != nil && provider.hasMetric ? date :
                    max(provider.selectedProduct?.metricChangedAt ?? .distantPast, old?.quotaChangedAt ?? .distantPast)
            }
            return provider
        }.sorted {
            return ($0.id == "codex" ? "" : $0.id) < ($1.id == "codex" ? "" : $1.id)
        }
        // Beside a remembered login, the one read now is marked as signed in.
        let remembered = Set(providers.filter { $0.products?.contains(where: \.isRememberedLogin) == true }.map(\.baseProviderID))
        providers = providers.map { provider in
            var provider = provider
            if provider.account == nil, provider.accountKey != nil, remembered.contains(provider.baseProviderID) { provider.isSignedIn = true }
            return provider
        }
        var next = QuotaSnapshot(generatedAt: date, providers: providers)
        next.heroSelection = snapshot.heroSelection.followingCodexLogin; next.platformPreferences = preferences; next.tokens = snapshot.tokens
        try publisher.publish(next); snapshot = next; publicationFailed = false; publishSequence &+= 1
        return next
    }
    /// A saved account of the same login as a source read otherwise shows once: as the saved account, with the other
    /// reading while that one works. Claude Desktop's login and a saved Claude Code account of it are one account, one quota.
    static func mergingSavedLogins(apps: (ProductQuota) -> String? = { _ in nil }, _ products: [ProductQuota]) -> [ProductQuota] {
        var result = products
        for plain in products where plain.account == nil && !plain.isRememberedLogin {
            guard let key = plain.accountKey,
                  let index = result.firstIndex(where: { $0.account != nil && $0.providerID == plain.providerID && $0.accountKey == key }) else { continue }
            var saved = result[index]
            // The other reading is read more often and keeps the login's history, so it counts while it works.
            if plain.health?.state == .healthy || saved.meters.isEmpty {
                saved.meters = plain.meters; saved.defaultMeterID = plain.defaultMeterID; saved.health = plain.health
                saved.planName = plain.planName ?? saved.planName; saved.metricChangedAt = plain.metricChangedAt
            }
            if saved.usage == nil { saved.usage = plain.usage }
            // The saved account is a Claude Code login; the other is the app the service is read from.
            if let app = apps(plain) { saved.loginSources = Array(NSOrderedSet(array: [app, "Code"])) as? [String] }
            result[index] = saved
            result.removeAll { $0.id == plain.id && $0.account == nil }
        }
        return result
    }
    public func markStale(now: Date = .now) throws -> QuotaSnapshot? {
        var changed = false
        for id in products.keys {
            guard let health = products[id]?.health, health.state == .healthy,
                  let success = health.lastSuccess, now.timeIntervalSince(success) >= Self.freshnessThreshold else { continue }
            products[id]?.health?.state = .stale; products[id]?.health?.usingLastKnownGood = true
            products[id]?.health?.reason = "Last update is old"; changed = true
        }
        return changed ? try publish(at: now) : nil
    }
    public static func productChanged(_ old: ProductQuota, _ new: ProductQuota, choice: String?) -> Bool {
        let a = old.primary(choice), b = new.primary(choice)
        if a?.id != b?.id || a?.kind != b?.kind || a?.value != b?.value || a?.currency != b?.currency { return true }
        // Preserve subscription window changes; unrelated usage and balance breakdown never steal Hero.
        let oldQuotas = old.meters.filter { $0.kind == .percentageQuota || $0.kind == .absoluteQuota || $0.kind == .credits }
        let newQuotas = new.meters.filter { $0.kind == .percentageQuota || $0.kind == .absoluteQuota || $0.kind == .credits }
        guard oldQuotas.count == newQuotas.count, old.bankResetCount == new.bankResetCount else { return true }
        for meter in newQuotas {
            guard let previous = oldQuotas.first(where: { $0.id == meter.id }), previous.value == meter.value,
                  previous.displayName == meter.displayName, previous.total == meter.total else { return true }
            switch (previous.resetAt, meter.resetAt) {
            case (nil, nil): break
            case let (x?, y?) where abs(x.timeIntervalSince(y)) <= 60: break
            default: return true
            }
        }
        return false
    }
    /// A polling timestamp, health update, reset countdown, usage statistic or
    /// renamed meter must not look like someone used quota on that provider.
    public static func quotaValuesChanged(_ old: ProductQuota, _ new: ProductQuota) -> Bool {
        let before = old.meters.filter { $0.kind.drivesAutoHero }
        let after = new.meters.filter { $0.kind.drivesAutoHero }
        guard before.count == after.count else { return true }
        return after.contains { meter in
            guard let previous = before.first(where: { $0.id == meter.id }) else { return true }
            return previous.kind != meter.kind || previous.value != meter.value || previous.total != meter.total ||
                previous.remaining != meter.remaining || previous.currency != meter.currency
        }
    }
    public static func quotaChanged(_ old: ProviderQuota, _ new: ProviderQuota) -> Bool {
        productChanged(ProductMigration.product(old), ProductMigration.product(new), choice: nil)
    }
}
