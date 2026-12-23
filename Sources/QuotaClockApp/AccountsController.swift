import AppKit
import QuotaCore

extension SnapshotController {
    var connectedSources: [String] {
        let remembered = rememberedLogins
        // Asked for many times with every refresh, so the whole catalog is gone through only once.
        let switchedOn = Set(productDefinitions.filter { platform.isProductEnabled($0.id) }.map(\.providerID))
        // A service whose login shows as a saved account has no row of its own then.
        let shown = Set((snapshot?.providers ?? []).map(\.id)), saved = Set((snapshot?.providers ?? []).filter { $0.account != nil }.map(\.baseProviderID)).intersection(accounts.map(\.providerID))
        let known = accounts.map(\.sourceID) + ProviderCatalog.providers.map(\.id).filter { switchedOn.contains($0) && $0 != "codex" && (shown.contains($0) || !saved.contains($0)) }
            + customAPIs.map(\.providerID) + remembered
        let order = platform.connectionOrder ?? []
        var result: [String] = []
        for id in order + known where known.contains(id) && !result.contains(id) {
            // A login of this Mac that is not signed in goes beside the others of its service, until it is moved.
            let service = DisplaySourceID.provider(of: id)
            if remembered.contains(id), !order.contains(id), let last = result.lastIndex(where: { DisplaySourceID.provider(of: $0) == service }) {
                result.insert(id, at: last + 1)
            } else { result.append(id) }
        }
        return result
    }
    /// Sources of logins that are not signed in, whose last figures are kept. See `LoginKey`.
    var rememberedLogins: [String] {
        (snapshot?.providers ?? []).filter { $0.products?.contains(where: \.isRememberedLogin) == true && enabled(DisplaySourceID.provider(of: $0.id)) }.map(\.id)
    }
    var displaySources: [String] { connectedSources.filter { enabled($0) } }
    /// Upgrade existing connections once. Linking only reads the active Codex session.
    func enableAccountConnections() async throws {
        guard !platform.codexMultiAccount else { return }
        let saved = try await codexAccounts.accounts()
        var next = platform
        if next.enabledProducts.contains("codex.subscription"), let identity = await codexAccounts.currentIdentity() {
            let current: ProviderAccount
            if let existing = saved.first(where: { $0.identityKey == identity }) { current = existing }
            else {
                let names = ["Main", "Personal", "Current", "Default"]
                let name = names.first { candidate in !saved.contains { $0.signature.lowercased() == candidate.lowercased() } } ?? "Codex"
                current = try await codexAccounts.linkCurrent(signature: name)
            }
            next.enabledProducts.insert(current.productID)
            next.display[current.sourceID] = next.display["codex"]
            next.menuOrder = next.menuOrder.map { $0 == "codex" ? current.sourceID : $0 }
            next.saverOrder = next.saverOrder.map { $0 == "codex" ? current.sourceID : $0 }
        }
        next.codexMultiAccount = true
        try next.save(); platform = next
    }
    func initializeDisplayOrdering() throws {
        guard platform.providerDisplay == nil else { return }
        var next = platform
        next.connectionOrder = connectedSources
        next.providerDisplay = ProviderDisplayConfiguration()
        try next.save(); platform = next
    }
    var heroProviderIDs: [String] {
        var result: [String] = []
        for source in connectedSources {
            let family = accounts.first { $0.sourceID == source }?.providerID ?? source
            if !result.contains(family) { result.append(family) }
        }
        return result
    }
    /// Every service, and below it each of its accounts when there are several.
    var heroChoices: [(id: String, title: String)] {
        let connected = connectedSources
        return heroProviderIDs.flatMap { family -> [(id: String, title: String)] in
            let saved = accounts.filter { $0.providerID == family && connected.contains($0.sourceID) }
            guard saved.count > 1 else { return [(family, providerName(saved.first?.sourceID ?? family))] }
            let follow = String(format: AppText.value("%@ (signed-in account)", preferences.language), providerBaseName(family))
            return [(family, follow)] + saved.map { ($0.sourceID, $0.title) }
        }
    }
    var selectedHeroProviderID: String {
        let choices = heroChoices.map(\.id), saved = displayConfiguration.heroProviderID ?? ""
        return [saved, DisplaySourceID.provider(of: saved)].first(where: choices.contains) ?? choices.first ?? ""
    }
    /// Forgets a login of this Mac that is not signed in, with its history.
    func forgetLogin(_ sourceID: String) {
        guard let product = snapshot?.providers.first(where: { $0.id == sourceID })?.products?.first(where: \.isRememberedLogin) else { return }
        Task { if let next = try? await coordinator?.forget(product.id) { show(next) } }
    }
    /// Features exactly this source, so a saved account stays featured when another one signs in.
    func featureSource(_ id: String) {
        var next = platform, configuration = displayConfiguration
        configuration.autoHero = true
        configuration.heroProviderID = id
        next.providerDisplay = configuration
        savePlatform(next)
        menuNavigation = .init()
    }
    var displayConfiguration: ProviderDisplayConfiguration { platform.providerDisplay ?? .init() }
    func observeCurrentCodexAccount() async {
        guard platform.codexMultiAccount, coordinator != nil, switchingAccountID == nil, await codexAccounts.loginMayHaveChanged() else { return }
        let identity = await codexAccounts.currentIdentity()
        let revision = await codexAccounts.currentCredentialRevision()
        guard identity != currentCodexIdentity || revision != currentCodexCredentialRevision else { return }
        await reloadAccounts()
        if let current = accounts.first(where: { $0.identityKey == currentCodexIdentity }), platform.isProductEnabled(current.productID) {
            refreshProduct(current.productID)
        }
    }
    func reloadAccounts() async {
        guard !onboardingPreview else { return }
        if let pending = accountReloadTask {
            await pending.value
            // A login/removal may have completed while the previous read was in flight.
            await reloadAccounts()
            return
        }
        let task = Task {
            defer { accountReloadTask = nil }
            await readAndRegisterAccounts()
        }
        accountReloadTask = task
        await task.value
    }
    private func readAndRegisterAccounts() async {
        do {
            let loaded = try await codexAccounts.accounts()
            let identity = await codexAccounts.currentIdentity()
            let revision = await codexAccounts.currentCredentialRevision()
            let claude = (try? await claudeCodeAccounts.accounts()) ?? []
            let claudeIdentity = claude.isEmpty ? nil : await terminalClaudeIdentity()
            let all = loaded + claude
            let changed = all != accounts || currentCodexIdentity != identity || currentCodexCredentialRevision != revision || currentClaudeIdentity != claudeIdentity
            for old in accounts where !all.contains(where: { $0.id == old.id }) { await coordinator?.unregister(old.productID) }
            var changedAccounts: [any ProductAdapter] = loaded.filter { !accounts.contains($0) || currentCodexIdentity != identity ||
                (($0.connection == .currentSession || $0.credentialsHandedToCodex == true) && currentCodexCredentialRevision != revision)
            }.map { CodexAccountAdapter(account: $0, currentIdentity: identity, store: codexAccounts) }
            changedAccounts += claude.filter { !accounts.contains($0) || currentClaudeIdentity != claudeIdentity }
                .map { ClaudeCodeAccountAdapter(account: $0, currentIdentity: claudeIdentity, folder: claudeCodeAccounts.folder($0.id)) }
            await coordinator?.register(changedAccounts)
            accounts = all; currentCodexIdentity = identity; currentClaudeIdentity = claudeIdentity
            currentCodexCredentialRevision = revision
            // Publish the new identity immediately, even if quota refresh is slow or in backoff.
            if changed, let coordinator { show(try await coordinator.configure(platform)) }
        } catch { accountFeedback = accountMessage(error) }
    }
    /// Asks `claude` again only when its settings have changed, since that starts Claude Code.
    private func terminalClaudeIdentity() async -> String? {
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude.json")
        let stamp = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        if stamp == claudeIdentityStamp { return currentClaudeIdentity }
        claudeIdentityStamp = stamp
        return await claudeCodeAccounts.currentIdentity()
    }
    /// The login an account is compared with to tell whether it is the one in use.
    func currentIdentity(of account: ProviderAccount) -> String? {
        account.providerID == ClaudeCodeAccountStore.providerID ? currentClaudeIdentity : currentCodexIdentity
    }
    /// Saves another Claude Code account: Claude Code's own sign-in runs in a folder of its own, in the browser.
    func signInClaude(signature: String, replacing account: ProviderAccount? = nil) {
        guard !onboardingPreview, !signingIn, switchingAccountID == nil else { return }
        signingIn = true; signingInSourceID = account?.sourceID
        accountFeedback = "Finish signing in to Claude in your browser."
        providerSetup.beginConnection()
        signInTask = Task {
            defer { signingIn = false; signingInSourceID = nil; signInTask = nil }
            do {
                let saved = try await claudeCodeAccounts.signIn(signature: ProviderAccount.normalizedSignature(signature), replacing: account?.id)
                try await accountAdded(saved, isNew: account == nil)
            } catch is CancellationError { accountFeedback = nil }
            catch { accountFeedback = accountMessage(error) }
        }
    }
    /// Signs Terminal's `claude` in anew as the account, through Claude Code's sign-in in the browser.
    private func switchClaude(_ account: ProviderAccount) {
        guard !signingIn, switchingAccountID == nil, account.identityKey != currentClaudeIdentity else { return }
        switchingAccountID = account.id
        accountFeedback = nil; accountSwitchFeedback = nil; accountSwitchStage = "Finish signing in to Claude in your browser."
        Task {
            do {
                try await claudeCodeAccounts.switchTerminal(to: account.id)
                claudeIdentityStamp = nil
                accountFeedback = "Claude Code in Terminal now uses this account."
            } catch { accountFeedback = accountMessage(error); claudeIdentityStamp = nil }
            accountSwitchFeedback = accountFeedback
            switchingAccountID = nil; accountSwitchStage = nil
            await reloadAccounts()
        }
    }
    func accountAdded(_ account: ProviderAccount, isNew: Bool) async throws {
        await reloadAccounts()
        guard accounts.contains(where: { $0.id == account.id }) else { throw AccountError.storage }
        var setup = providerSetup
        let order = setup.connected(account.sourceID, isNew: isNew, order: connectedSources)
        var next = platform
        next.enabledProducts.insert(account.productID)
        next.reorderConnections(order, available: connectedSources)
        if !next.menuOrder.contains(account.sourceID) { next.menuOrder.append(account.sourceID) }
        if !next.saverOrder.contains(account.sourceID) { next.saverOrder.append(account.sourceID) }
        try next.save(); platform = next
        providerSetup = setup
        accountFeedback = nil
        if let coordinator { show(try await coordinator.configure(next)) }
        refreshProduct(account.productID)
    }
    func linkCodex(signature: String) {
        guard !onboardingPreview else { return }
        guard !signingIn, switchingAccountID == nil else { return }
        signingIn = true; accountFeedback = nil
        providerSetup.beginConnection()
        Task {
            defer { signingIn = false }
            do { try await accountAdded(codexAccounts.linkCurrent(signature: ProviderAccount.normalizedSignature(signature)), isNew: true) }
            catch { accountFeedback = accountMessage(error) }
        }
    }
    func signInCodex(signature: String, replacing account: ProviderAccount? = nil, switchAfterSignIn: Bool = false) {
        if let account, account.providerID == ClaudeCodeAccountStore.providerID { signInClaude(signature: signature, replacing: account); return }
        guard !onboardingPreview else { return }
        guard !signingIn, switchingAccountID == nil else { return }
        signingIn = true; signingInSourceID = account?.sourceID; accountFeedback = nil; signInPrompt = nil
        providerSetup.beginConnection()
        let isNew = account == nil
        let requestID = UUID(); signInRequestID = requestID
        signInTask = Task {
            defer { signingIn = false; signingInSourceID = nil; signInPrompt = nil; signInTask = nil; signInRequestID = nil }
            do {
                let account = try await codexAccounts.signIn(signature: ProviderAccount.normalizedSignature(signature), replacing: account?.id) { prompt in
                    Task { @MainActor in
                        guard self.signInRequestID == requestID else { return }
                        self.signInPrompt = prompt
                        if !NSWorkspace.shared.open(prompt.url) {
                            self.accountFeedback = "Could not open your browser. Copy the sign-in link and open it in a browser on this Mac."
                        }
                    }
                }
                try await accountAdded(account, isNew: isNew)
                if switchAfterSignIn {
                    signingIn = false
                    // Switch only when the fresh login is switchable. Otherwise
                    // switchCodexAccount would start another sign-in, looping on the browser.
                    if account.switchOption(currentIdentity: currentCodexIdentity).canSwitch {
                        switchCodexAccount(account)
                    } else if account.identityKey != currentCodexIdentity {
                        accountFeedback = "Signed in, but this account cannot be switched to from QuotaClock."
                    }
                }
            } catch is CancellationError { accountFeedback = nil }
            catch { accountFeedback = accountMessage(error) }
        }
    }
    func cancelCodexSignIn() {
        signInRequestID = nil
        signInTask?.cancel()
    }
    func reorderConnections(_ order: [String]) {
        var next = platform
        next.reorderConnections(order, available: connectedSources)
        savePlatform(next)
    }
    func renameAccount(_ account: ProviderAccount, signature: String) {
        guard !onboardingPreview else { return }
        Task {
            do {
                let name = ProviderAccount.normalizedSignature(signature)
                if account.providerID == ClaudeCodeAccountStore.providerID { try await claudeCodeAccounts.rename(account.id, signature: name) }
                else { try await codexAccounts.rename(account.id, signature: name) }
                await reloadAccounts()
                if let coordinator { show(try await coordinator.configure(platform)) }
                accountFeedback = nil
            } catch { accountFeedback = accountMessage(error) }
        }
    }
    func removeAccount(_ account: ProviderAccount) {
        guard !onboardingPreview else { return }
        Task {
            do {
                // The store refuses removal while its token is being rotated.
                if account.providerID == ClaudeCodeAccountStore.providerID { try await claudeCodeAccounts.remove(account.id) }
                else { try await codexAccounts.remove(account.id) }
                await coordinator?.unregister(account.productID)
                await coordinator?.removeHistory(account.productID)
                forgetActivity(source: account.sourceID, service: account.providerID, isLast: !accounts.contains { $0.id != account.id && $0.providerID == account.providerID })
                var next = platform; next.enabledProducts.remove(account.productID); next.display[account.sourceID] = nil
                next.menuOrder.removeAll { $0 == account.sourceID }; next.saverOrder.removeAll { $0 == account.sourceID }
                try next.save(); platform = next
                await reloadAccounts()
                if let coordinator {
                    if let updated = try? await coordinator.configure(next) { show(updated) }
                }
                accountFeedback = nil
            } catch { accountFeedback = accountMessage(error) }
        }
    }
    func accountMessage(_ error: Error) -> String {
        (error as? CodexSwitchError)?.errorDescription ?? (error as? CodexDesktopSwitchError)?.errorDescription ??
        (error as? ClaudeCodeAccountError)?.errorDescription ??
        (error as? AccountError)?.errorDescription ?? (error as? ProviderFetchError)?.errorDescription ?? "Could not access secure account storage."
    }

    func switchCodexAccount(_ account: ProviderAccount) {
        if account.providerID == ClaudeCodeAccountStore.providerID { if !onboardingPreview { switchClaude(account) }; return }
        guard !onboardingPreview, !signingIn, switchingAccountID == nil,
              account.identityKey != currentCodexIdentity else { return }
        guard account.switchOption(currentIdentity: currentCodexIdentity).canSwitch else {
            signInCodex(signature: account.signature, replacing: account, switchAfterSignIn: true)
            AppNavigator.shared.showMain(.source(account.sourceID))
            return
        }
        switchingAccountID = account.id
        accountFeedback = nil; accountSwitchFeedback = nil; accountSwitchStage = "Checking account…"
        let expectedIdentity = currentCodexIdentity
        Task {
            // Release switching state before quota work below. Do not defer this
            // cleanup across reloadAccounts: a later user switch may already start.
            let desktop = CodexDesktopSwitch(progress: { [weak controller = self] stage in controller?.accountSwitchStage = stage })
            var switched = false
            do {
                _ = try desktop.preflight()
                let before = Set(accounts.map(\.id))
                let saved = try await codexAccounts.switchAccount(to: account.id, expectedCurrentIdentity: expectedIdentity) {
                    try await desktop.stop()
                    await MainActor.run { self.accountSwitchStage = "Saving login…" }
                }
                switched = true
                guard await codexAccounts.currentIdentity() == account.identityKey else { throw CodexSwitchError.loginChanged }
                accounts = saved; currentCodexIdentity = account.identityKey
                var next = platform
                for newAccount in saved where !before.contains(newAccount.id) {
                    next.enabledProducts.insert(newAccount.productID)
                    next.connectionOrder = (next.connectionOrder ?? []) + [newAccount.sourceID]
                }
                try next.save(); platform = next
                // Publish identity before reopening Desktop. Assigning currentCodexIdentity
                // above makes the ordinary change detector miss this update, so explicitly
                // replace every adapter's account marker in one coordinator turn.
                if let coordinator {
                    await coordinator.register(saved.map { CodexAccountAdapter(account: $0, currentIdentity: account.identityKey, store: codexAccounts) })
                    if let updated = try? await coordinator.configure(next) { show(updated) }
                    // Quota I/O overlaps Desktop launch, and each result republishes Widgets.
                    Task {
                        await coordinator.refresh(productID: account.productID) { value in
                            await MainActor.run { self.show(value) }
                        }
                    }
                }
                // Reopen immediately after the credential transaction, before any quota work.
                try await desktop.reopen(launchIfClosed: true)
                accountFeedback = "Codex login saved and app reopened. Verify the signed-in account in Codex."
                accountSwitchFeedback = accountFeedback
            } catch {
                let failure = accountMessage(error)
                if let switchError = error as? CodexSwitchError, case .recoveryRequired = switchError {
                    // Do not restart a credential writer while recovery owns the journal.
                    accountFeedback = failure
                } else if !switched {
                    accountSwitchStage = "Restoring Codex…"
                    do {
                        try await desktop.reopen(launchIfClosed: false)
                        accountFeedback = failure
                    } catch {
                        accountFeedback = "Switch did not complete. Open Codex manually and check the signed-in account."
                    }
                } else {
                    accountFeedback = "The login was switched. Open Codex manually to continue."
                }
                accountSwitchFeedback = accountFeedback
            }
            switchingAccountID = nil; accountSwitchStage = nil
            await reloadAccounts()
            Task { await refreshAll() }
        }
    }
}
