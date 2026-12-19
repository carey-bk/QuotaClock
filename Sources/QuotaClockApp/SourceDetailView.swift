import SwiftUI
import QuotaCore

/// One source: its figures, their course, and everything that can be set for it.
struct SourceDetailView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject private var alerts = QuotaNotifications.shared
    let source: SourcePresentation
    let now: Date
    @State private var history: QuotaHistory?
    @State private var interval: (seconds: TimeInterval, limitedByService: Bool)?
    @State private var drafts: [ConnectionDraft] = []
    @State private var confirmingSwitch = false
    @State private var confirmingRemoval = false
    @Environment(\.colorScheme) private var scheme
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var provider: ProviderQuota { model.quota(source.id) }
    private var account: ProviderAccount? { model.accounts.first { $0.sourceID == source.id } }
    private var api: GenericAPIConfiguration? { model.customAPIs.first { $0.providerID == source.id } }
    private var products: [ProductDescriptor] { account == nil && api == nil ? model.productDefinitions.filter { $0.providerID == source.id && $0.supported } : [] }
    /// The product whose figures are shown.
    private var productID: String { account?.productID ?? provider.selectedProduct?.id ?? api?.productID ?? source.id }
    private var enabled: Bool { model.enabled(source.id) }
    var body: some View {
        Form {
            Section {
                header.padding(.vertical, 4)
                if let account, model.signingIn, model.signingInSourceID == account.sourceID { CodexSignInProgress(model: model) }
                if let note { status(note) }
                if !source.windows.isEmpty || source.headline != nil { figures.padding(.vertical, 6).opacity(source.isStale ? 0.7 : 1) }
            }
            if enabled, QuotaTrendView.available(source, provider) {
                Section(t("Trend")) { QuotaTrendView(source: source, provider: provider, history: history, now: now, text: t).padding(.vertical, 4) }
            }
            activity
            Section(t("Name and connection")) { connection }
            ForEach(drafts.filter { !($0.product.connection == "local" && $0.product.providerID == "antigravity") }) { draft in
                ProductConnectionSection(model: model, draft: draft, single: products.count == 1)
            }
            if enabled {
                Section(t("Show in")) {
                    Toggle(t("Menu bar panel"), isOn: model.binding(source: source.id, \.menuBarVisible))
                    Toggle(t("Widgets"), isOn: model.binding(source: source.id, \.availableInWidgets))
                    Toggle(t("Screen Saver"), isOn: model.binding(source: source.id, \.screenSaverVisible))
                }
                Section {
                    Toggle(t("Alerts for this source"), isOn: alerts.binding(source: source.id)).disabled(!alerts.anyEnabled)
                } header: { Text(t("Alerts")) } footer: {
                    if !alerts.anyEnabled {
                        Button(t("All alerts are off. Choose them in Settings…")) { AppNavigator.shared.showSettings(.alerts) }.buttonStyle(.link).font(.system(size: 11))
                    }
                }
            }
            Section { Button(t(account != nil ? "Remove Account…" : "Remove Service…"), role: .destructive) { confirmingRemoval = true }.disabled(model.signingIn || model.switchingAccountID != nil || model.validatingAPI) }
        }
        .formStyle(.grouped)
        .task(id: model.snapshot?.revision) {
            guard let coordinator = model.coordinator else { history = history ?? QuotaHistory(); return }
            history = await coordinator.history(productID)
            interval = await coordinator.refreshInterval(productID)
        }
        .onAppear { if drafts.isEmpty { drafts = products.map(ConnectionDraft.init); drafts.forEach { $0.load() } } }
        .confirmationDialog(t("Switch to %@?", account?.signature ?? ""), isPresented: $confirmingSwitch) {
            if let account { Button(t("Switch")) { model.switchCodexAccount(account) } }
            Button(t("Cancel"), role: .cancel) { }
        } message: { Text(t("This restarts Codex and interrupts running tasks.")) }
        .confirmationDialog(removal.title, isPresented: $confirmingRemoval) {
            Button(t("Remove"), role: .destructive, action: remove)
            Button(t("Cancel"), role: .cancel) { }
        } message: { Text(removal.message) }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            ServiceMark(familyID: source.familyID, size: 30).frame(width: 34)
            SourceTitle(source: source, label: source.accountLabel ?? (source.matrix == nil ? source.plan : nil), size: 24)
            if source.isCurrentLogin == true {
                Label(t("Signed in"), systemImage: "checkmark").font(.system(size: 10, weight: .medium)).padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Color.primary.opacity(0.07), in: Capsule()).fixedSize()
            }
            Spacer()
            let featured = model.snapshot?.hero?.id == source.id
            Button { model.featureSource(source.id) } label: { Label(t(featured ? "Featured" : "Feature"), systemImage: featured ? "star.fill" : "star") }.disabled(featured || !enabled)
            if let account, source.isCurrentLogin == false { switcher(account) }
        }
    }
    @ViewBuilder private func switcher(_ account: ProviderAccount) -> some View {
        if model.switchingAccountID == account.id {
            HStack(spacing: 6) { ProgressView().controlSize(.small); Text(t(model.accountSwitchStage ?? "Switching…")).font(.system(size: 11)).foregroundStyle(.secondary) }
        } else {
            let direct = account.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch
            Button { if direct { confirmingSwitch = true } else { model.switchCodexAccount(account) } } label: {
                Label(t(direct ? "Switch to This Account" : "Sign In and Switch…"), systemImage: "arrow.left.arrow.right")
            }.disabled(model.signingIn || model.switchingAccountID != nil)
                .help(t(direct ? "This restarts Codex and interrupts running tasks." : "Sign in to this account before switching to it."))
        }
    }

    // MARK: Status and figures

    /// What went wrong, or the outcome of the last account action.
    private var note: (text: String, warning: Bool)? {
        if let feedback = model.accountFeedback, account != nil { return (t(feedback), false) }
        guard enabled else { return (t("Paused. Turn on “Read this source” below to continue."), false) }
        switch source.status {
        case .live: return nil
        case .signInRequired: return (t(provider.health?.reason ?? "Sign In Required"), true)
        case .stale(let date): return (t(provider.health?.reason ?? "Stale") + (date.map { " " + t("These figures are from %@.", t.clock($0)) } ?? ""), false)
        case .empty(let reason): return (t(provider.health?.reason ?? reason), false)
        }
    }
    private func status(_ note: (text: String, warning: Bool)) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Label { Text(note.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) } icon: {
                Image(systemName: note.warning ? "person.crop.circle.badge.exclamationmark" : "info.circle").foregroundStyle(note.warning ? QuotaTone.caution.color(scheme) ?? .primary : .secondary)
            }
            Spacer()
            if let account, note.warning { signInAgain(account) }
        }
    }
    private func signInAgain(_ account: ProviderAccount) -> some View {
        Button(t(account.connection == .currentSession ? "Sign In" : "Sign In Again")) { model.signInCodex(signature: account.signature, replacing: account) }
            .disabled(model.signingIn || model.switchingAccountID != nil)
    }
    @ViewBuilder private var figures: some View {
        if source.windows.isEmpty {
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t(source.headlineLabel)).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                    Text(source.headline ?? "—").font(.system(size: 40, design: .serif)).lineLimit(1).minimumScaleFactor(0.6)
                }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                if let balance = provider.primaryBalance {
                    if let amount = balance.toppedUp { stat(t("Topped up"), balance.formatted(amount)) }
                    if let amount = balance.granted { stat(t("Granted"), balance.formatted(amount)) }
                }
            }
        } else {
            let windows = source.matrix.map { matrix in matrix.families.flatMap { family in matrix.windows.compactMap { matrix.item(family, $0) } } } ?? source.windows
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 28), count: min(2, windows.count)), spacing: 18) { ForEach(windows) { figure($0) } }
        }
    }
    private func figure(_ window: QuotaWindowPresentation) -> some View {
        let tint = window.tone.color(scheme)
        return VStack(alignment: .leading, spacing: 6) {
            Text(t.window(window, of: source)).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline) {
                Text(QuotaFormat.percentage(window.remaining)).font(.system(size: 40, design: .serif)).monospacedDigit().foregroundStyle(tint ?? .primary).contentTransition(.numericText())
                Spacer()
                if window.notStarted {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(t("Not started")).font(.system(size: 12)); Text(t("Starts with the first use")).font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                } else if let reset = window.resetAt {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(t("Resets in %@", QuotaFormat.countdown(to: reset, now: now))).font(.system(size: 12)); Text(t.clock(reset)).font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
            }
            QuotaBar(remaining: window.remaining, tint: tint, height: 6)
        }.accessibilityElement(children: .combine)
    }
    private func stat(_ title: String, _ value: String, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 20, design: .serif)).lineLimit(1).minimumScaleFactor(0.7)
            if let note { Text(note).font(.system(size: 10)).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
    @ViewBuilder private var activity: some View {
        let usage = provider.usage, extra = provider.claudeExtraUsage.flatMap { $0.enabled ? $0 : nil }
        if enabled, usage != nil || provider.bankResetCount != nil || extra != nil {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    if let count = provider.bankResetCount {
                        stat(t("Reset credits"), String(count), note: count > 0 ? provider.bankResetExpiresAt.map { t("Soonest expires %@", t.clock($0)) } : nil)
                    }
                    if let usage {
                        stat(t("Last day"), usage.lastDailyTokens.map(t.tokens) ?? "—"); stat(t("Peak day"), usage.peakDailyTokens.map(t.tokens) ?? "—", note: usage.totalDays.map { t("Last %d days", $0) })
                        stat(usage.totalDays.map { t("Total, last %d days", $0) } ?? t("All time"), usage.totalTokens.map(t.tokens) ?? "—")
                    }
                    if let extra { stat(t("Extra usage"), money(extra.used, extra.currency), note: extra.limit.map { t("Limit %@", money($0, extra.currency)) }) }
                }.padding(.vertical, 4)
            } header: {
                if source.familyID == "claude-code" {
                    InfoLabel(title: t("Activity"), info: t("Token statistics are local Code logs, not account totals. Desktop: embedded Code logs and linked sessions. CLI / Other: remaining shared Code logs; unmarked Desktop sessions cannot be distinguished. Ordinary Desktop chats are excluded. Includes input, output and cache tokens. The chart shows the last 7 completed local days; LAST DAY is yesterday. Missing logs stay unavailable."))
                } else { Text(t("Activity")) }
            }
        }
    }
    private func money(_ value: Double?, _ currency: String?) -> String {
        guard let value, let currency else { return "—" }
        return value.formatted(.currency(code: currency).locale(t.locale).precision(.fractionLength(0...2)))
    }

    // MARK: Name and connection

    @ViewBuilder private var connection: some View {
        NicknameRow(value: source.nickname ?? "", required: account != nil, text: t) { name in
            if let account { model.renameAccount(account, signature: name) } else { model.saveNickname(name, for: source.id) }
        }.disabled(model.switchingAccountID != nil)
        if let label = source.accountLabel { LabeledContent(t("Account"), value: label) }
        if let plan = source.plan { LabeledContent(t("Plan"), value: plan) }
        if let account {
            let linked = account.connection == .currentSession || account.credentialsHandedToCodex == true
            LabeledContent { HStack(spacing: 10) { Text(t(linked ? "Codex on this Mac" : "Saved in QuotaClock")).foregroundStyle(.secondary); if case .signInRequired = source.status { } else { signInAgain(account) } } } label: {
                InfoLabel(title: t("Login"), info: t("Using the current account does not save credentials. QuotaClock saves credentials for independent accounts, enabling ongoing monitoring and one-click switching."))
            }
        }
        if account != nil || api != nil {
            Toggle(t("Read this source"), isOn: Binding(get: { enabled }, set: { model.setProduct(productID, enabled: $0) }))
        }
        if let api { CustomAPIRows(model: model, api: api) }
        if source.familyID == "antigravity", let draft = drafts.first {
            LabeledContent { Text(t("Antigravity on this Mac")).foregroundStyle(.secondary) } label: { InfoLabel(title: t("Login"), info: ConnectionFields.explanation(draft, t)) }
        }
        if enabled {
            if let interval, api == nil {
                LabeledContent(t("Refresh every"), value: interval.limitedByService ? t("%@ (service limit)", t.duration(interval.seconds)) : t.duration(interval.seconds))
            }
            LabeledContent(t("Refreshed"), value: source.updatedAt.map { t.ago($0, now: now) } ?? "—")
        }
    }

    // MARK: Removal

    private var removal: (title: String, message: String) {
        if account != nil { return (t("Remove this account from QuotaClock?"), t("This removes its saved login and its quota history. Codex remains signed in.")) }
        if api != nil { return (t("Remove this API, its key and local usage history?"), "") }
        return (t("Stop reading %@?", source.title), t("Its settings stay on this Mac, so you can add it again at any time."))
    }
    private func remove() {
        AppNavigator.shared.destination = .overview
        if let account { model.removeAccount(account) }
        else if let api { Task { await model.removeAPI(api) } }
        else { model.setEnabled(source.id, value: false) }
    }
}

/// One product of a service with its credentials. Services with a single product need no switch of their own.
private struct ProductConnectionSection: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject var draft: ConnectionDraft
    let single: Bool
    @State private var connecting = false
    @State private var problem: String?
    @State private var saved = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var enabled: Bool { model.platform.enabledProducts.contains(draft.product.id) }
    var body: some View {
        Section {
            if !single { Toggle(draft.product.displayName, isOn: Binding(get: { enabled }, set: { model.setProduct(draft.product.id, enabled: $0) })) }
            if enabled {
                ConnectionFields(draft: draft, text: t).disabled(connecting)
                if draft.isChanged || connecting || problem != nil || saved {
                    HStack(spacing: 8) {
                        if connecting { ProgressView().controlSize(.small); Text(t("Validating…")).foregroundStyle(.secondary) }
                        else if let problem { Label(t(problem), systemImage: "exclamationmark.triangle").textSelection(.enabled) }
                        else if saved, !draft.isChanged { Label(t("Connected"), systemImage: "checkmark").foregroundStyle(.secondary) }
                        Spacer()
                        Button(t("Save and Validate"), action: connect).disabled(connecting || !draft.isComplete)
                    }
                }
                if case .key = draft.kind, draft.hasSavedKey {
                    LabeledContent(t("Saved key")) { Button(t("Remove Key")) { model.removeKey(draft.product); draft.load() } }
                }
            }
        } header: { InfoLabel(title: single ? t("Connection") : "", info: ConnectionFields.explanation(draft, t)) }
            .onChange(of: draft.isChanged) { _, changed in if changed { saved = false; problem = nil } }
    }
    private func connect() {
        connecting = true; problem = nil; saved = false
        Task { problem = await model.connect(draft); connecting = false; saved = problem == nil }
    }
}

private struct CustomAPIRows: View {
    @ObservedObject var model: SnapshotController
    let api: GenericAPIConfiguration
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        LabeledContent(t("Base URL")) { Text(api.baseURL).textSelection(.enabled).foregroundStyle(.secondary) }
        LabeledContent(t("Model"), value: api.model)
        LabeledContent {
            if model.validatingAPI { ProgressView().controlSize(.small) }
            Button(t("Validate")) { Task { await model.validateAPI(api) } }.disabled(model.validatingAPI)
        } label: {
            InfoLabel(title: t("Connection"), info: t("Only requests made through QuotaClock are counted. Requests from other apps and account quotas are not available here.") + "\n\n" + t("Validation sends a tiny fixed request and may incur a small API charge. Automatic refresh sends no model requests."))
        }
        if let feedback = model.apiFeedback { Text(t(feedback)).font(.system(size: 11)).foregroundStyle(.secondary).textSelection(.enabled) }
    }
}

/// Saves on Return and when the field is left. An invalid name is explained and never saved.
struct NicknameRow: View {
    let value: String
    let required: Bool
    let text: WindowText
    let save: (String) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool
    static func isValid(_ name: String, required: Bool) -> Bool {
        let name = ProviderAccount.normalizedSignature(name)
        return ProviderAccount.validSignature(name) || (!required && name.isEmpty)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(text("Nickname"), text: $draft, prompt: Text(text(required ? "Required" : "Optional"))).focused($focused).onSubmit(commit)
            if !Self.isValid(draft, required: required) { Text(text("Use 1–16 letters and spaces for the nickname.")).font(.system(size: 11)).foregroundStyle(.secondary) }
        }
        .onAppear { draft = value }
        .onChange(of: value) { _, next in if !focused { draft = next } }
        .onChange(of: focused) { _, active in if !active { commit(); if !Self.isValid(draft, required: required) { draft = value } } }
    }
    private func commit() {
        let name = ProviderAccount.normalizedSignature(draft)
        guard name != value, Self.isValid(name, required: required) else { return }
        save(name)
    }
}

/// The browser round trip of a Codex sign-in.
struct CodexSignInProgress: View {
    @ObservedObject var model: SnapshotController
    @State private var copied = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(t(model.signInPrompt == nil ? "Preparing sign-in…" : "Finish signing in in your browser, then return here. No device code is needed."))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if let prompt = model.signInPrompt {
                    Link(t("Open Sign-in Page"), destination: prompt.url)
                    Button(t(copied ? "Link Copied" : "Copy Sign-in Link")) {
                        NSPasteboard.general.clearContents()
                        copied = NSPasteboard.general.setString(prompt.url.absoluteString, forType: .string)
                    }
                }
                Spacer()
                Button(t("Cancel")) { model.cancelCodexSignIn() }
            }
        }.onChange(of: model.signInPrompt?.url) { _, _ in copied = false }
    }
}
