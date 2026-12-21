import SwiftUI
import QuotaCore

/// One source: its figures, their course, and everything that can be set for it.
struct SourceDetailView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject private var alerts = QuotaNotifications.shared
    let source: SourcePresentation
    let now: Date
    @State private var history: QuotaHistory?
    /// The turns of this source and of the others of its service, which the logs may not tell apart.
    @State private var turns: [String: [String: [QuotaCycle]]] = [:]
    @State private var interval: (seconds: TimeInterval, longest: TimeInterval, limitedByService: Bool)?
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
    private var productID: String { model.productID(source.id) }
    private var enabled: Bool { model.enabled(source.id) }
    private var family: [SourcePresentation] { model.sources(now: now).filter { $0.familyID == source.familyID } }
    /// A key or a login choice fits among the other settings. Several products or an engine's many fields need room of their own.
    private var inlineDraft: ConnectionDraft? {
        guard drafts.count == 1, let draft = drafts.first else { return nil }
        switch draft.kind { case .engine: return nil; default: return draft }
    }
    var body: some View {
        GeometryReader { area in
            let width = max(320, area.size.width - 44)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    OverviewCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 16) {
                            header.zIndex(1)
                            if let account, model.signingIn, model.signingInSourceID == account.sourceID { CodexSignInProgress(model: model).font(.system(size: 12)) }
                            if let note { status(note) }
                            if !source.windows.isEmpty || source.headline != nil { figures.opacity(source.isStale ? 0.6 : 1) }
                        }
                    }.zIndex(1) // The list of its resets reaches over what follows.
                    if enabled, QuotaTrendView.available(source, provider) {
                        OverviewCard {
                            VStack(alignment: .leading, spacing: 10) { CardTitle(title: t("Trend")); QuotaTrendView(source: source, provider: provider, history: history, now: now, text: t) }
                        }
                    }
                    if enabled { cycles(width); usage(width) }
                    settings
                }.frame(width: width).padding(.horizontal, 22).padding(.vertical, 16)
            }
        }
        .task(id: model.snapshot?.revision) {
            guard let coordinator = model.coordinator else { history = history ?? QuotaHistory(); return }
            history = await coordinator.history(productID)
            interval = await coordinator.refreshInterval(productID)
            let next = await model.turns(of: family, now: now)
            if !Task.isCancelled, next != turns { turns = next }
        }
        .onAppear { if drafts.isEmpty { drafts = products.map(ConnectionDraft.init); drafts.forEach { $0.load() } } }
        .confirmationDialog(t("Switch to %@?", account?.signature ?? ""), isPresented: $confirmingSwitch) {
            if let account { Button(t("Switch")) { model.switchCodexAccount(account) } }
            Button(t("Cancel"), role: .cancel) { }
        } message: { Text(t(switchNote)) }
        .confirmationDialog(removal.title, isPresented: $confirmingRemoval) {
            Button(t("Remove"), role: .destructive, action: remove)
            Button(t("Cancel"), role: .cancel) { }
        } message: { Text(removal.message) }
    }

    // MARK: Settings

    @ViewBuilder private var settings: some View {
        SettingsCard(title: t("Settings")) {
            connection
            if enabled {
                CardRow {
                    ViewThatFits(in: .horizontal) {
                        HStack { Text(t("Show in")); Spacer(minLength: 12); places }
                        VStack(alignment: .leading, spacing: 8) { Text(t("Show in")); places }.padding(.vertical, 4)
                    }
                }
                if alerts.anyEnabled { Toggle(t("Alerts for this source"), isOn: alerts.binding(source: source.id)) }
                else {
                    // A switch that is on and does nothing would only confuse.
                    LabeledContent(t("Alerts")) { Text(t("All alerts are off")).foregroundStyle(.secondary); Button(t("Choose…")) { AppNavigator.shared.showSettings(.alerts) } }
                }
            }
            CardRow {
                HStack {
                    if enabled { Text([source.updatedAt.map { t("Updated %@", t.ago($0, now: now)) }, pace].compactMap { $0 }.joined(separator: " · ")).font(.system(size: 11)).foregroundStyle(.secondary) }
                    Spacer()
                    if source.isRememberedLogin {
                        // Its history and last figures only; the login itself stays with the service.
                        Button(t("Forget This Account"), role: .destructive) { model.forgetLogin(source.id) }
                    } else {
                        Button(t(account != nil ? "Remove Account…" : "Remove Service…"), role: .destructive) { confirmingRemoval = true }.disabled(model.signingIn || model.switchingAccountID != nil || model.validatingAPI)
                    }
                }
            }
        }
        if inlineDraft == nil, let first = drafts.first {
            SettingsCard(title: t("Connection"), info: drafts.count == 1 ? ConnectionFields.explanation(first, t) : nil) {
                ForEach(drafts) { ProductConnectionRows(model: model, draft: $0, single: drafts.count == 1) }
            }
        }
    }
    private var places: some View {
        HStack(spacing: 14) {
            Toggle(t("Menu bar panel"), isOn: model.binding(source: source.id, \.menuBarVisible))
            Toggle(t("Widgets"), isOn: model.binding(source: source.id, \.availableInWidgets))
            Toggle(t("Screen Saver"), isOn: model.binding(source: source.id, \.screenSaverVisible))
        }.toggleStyle(.checkbox).labeledContentStyle(.automatic).fixedSize() // A checkbox would take on the look of a row.
    }
    private var pace: String? {
        guard let interval, api == nil else { return nil }
        let length = interval.longest > interval.seconds ? t("%1$@ to %2$@", t.duration(interval.seconds), t.duration(interval.longest)) : t.duration(interval.seconds)
        return t("Refresh every") + " " + (interval.limitedByService ? t("%@ (service limit)", length) : length)
    }

    // MARK: Header

    /// Long names and labels put the buttons on a line of their own.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { name.zIndex(1); Spacer(minLength: 10); actions }
            VStack(alignment: .leading, spacing: 10) { name.zIndex(1); HStack(spacing: 10) { actions } }
        }
    }
    private var name: some View {
        let details = [source.accountLabel, source.logins, source.plan].compactMap { $0 }
        return HStack(spacing: 14) {
            ServiceMark(familyID: source.familyID, size: 30).frame(width: 34)
            SourceTitle(source: source, label: details.isEmpty ? nil : details.joined(separator: " · "), size: 24)
            if enabled, let resets = source.resets { ResetBadge(resets: resets, now: now, text: t) }
            if source.isCurrentLogin == true {
                Label(t("Signed in"), systemImage: "checkmark").font(.system(size: 10, weight: .medium)).padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Color.primary.opacity(0.07), in: Capsule()).fixedSize()
            }
        }
    }
    @ViewBuilder private var actions: some View {
        if model.snapshot?.hero?.id == source.id { Label(t("Featured"), systemImage: "star.fill").font(.system(size: 12)).foregroundStyle(.secondary).fixedSize() }
        else { Button { model.featureSource(source.id) } label: { Label(t("Feature"), systemImage: "star") }.disabled(!enabled).fixedSize() }
        if let account, source.isCurrentLogin == false { switcher(account).fixedSize() }
    }
    @ViewBuilder private func switcher(_ account: ProviderAccount) -> some View {
        if model.switchingAccountID == account.id {
            HStack(spacing: 6) { ProgressView().controlSize(.small); Text(t(model.accountSwitchStage ?? "Switching…")).font(.system(size: 11)).foregroundStyle(.secondary) }
        } else {
            let direct = account.switchOption(currentIdentity: model.currentIdentity(of: account)).canSwitch
            Button { if direct { confirmingSwitch = true } else { model.switchCodexAccount(account) } } label: {
                Label(t(direct ? "Switch to This Account" : "Sign In and Switch…"), systemImage: "arrow.left.arrow.right")
            }.disabled(model.signingIn || model.switchingAccountID != nil)
                .help(t(direct ? switchNote : "Sign in to this account before switching to it."))
        }
    }
    private var switchNote: String {
        account?.providerID == ClaudeCodeAccountStore.providerID
            ? "Claude Code in Terminal signs in anew in your browser. Choose this account there. Claude Desktop keeps its own login."
            : "This restarts Codex and interrupts running tasks."
    }

    // MARK: Status and figures

    /// What went wrong, or the outcome of the last account action.
    private var note: (text: String, warning: Bool)? {
        if let feedback = model.accountFeedback, account != nil { return (t(feedback), false) }
        guard enabled else { return (t("Paused. Turn on “Read this source” below to continue."), false) }
        switch source.status {
        case .live: return nil
        case .signInRequired: return (t(provider.health?.reason ?? "Sign In Required"), true)
        case .stale(let date):
            let reason = t(provider.health?.reason ?? "Stale")
            return (date.map { t("%1$@. Showing the figures from %2$@.", reason, t.clock($0)) } ?? reason, false)
        case .empty(let reason): return (t(provider.health?.reason ?? reason), false)
        }
    }
    private func status(_ note: (text: String, warning: Bool)) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Label { Text(note.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) } icon: {
                Image(systemName: note.warning ? "person.crop.circle" : "info.circle").foregroundStyle(.secondary)
            }
            Spacer()
            if let account, note.warning { signInAgain(account) }
            else if enabled, source.status != .live, !source.isRememberedLogin { Button(t("Retry")) { model.refresh(source.id) }.disabled(model.refreshing || model.switchingAccountID != nil) }
        }.font(.system(size: 12))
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
                // Without a gift the balance is all topped up, so one figure says everything.
                if let balance = provider.primaryBalance, (balance.granted ?? 0) > 0 {
                    if let amount = balance.toppedUp { stat(t("Topped up"), balance.formatted(amount)) }
                    if let amount = balance.granted { stat(t("Granted"), balance.formatted(amount)) }
                }
            }
        } else {
            let windows = source.matrix.map { matrix in matrix.families.flatMap { family in matrix.windows.compactMap { matrix.item(family, $0) } } } ?? source.windows
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 28, alignment: .top), count: min(2, windows.count)), spacing: 18) { ForEach(windows) { figure($0) } }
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
                        Text(t("Not started")).font(.system(size: 12)); Text(t("Starts with the first use")).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75).frame(height: 13)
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
    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 20, design: .serif)).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
    /// One turn alone has nothing to be compared with.
    @ViewBuilder private func cycles(_ width: CGFloat) -> some View {
        let lanes = CycleLane.lanes(of: source, turns: turns[source.id] ?? [:]).filter { $0.turns.count > 1 }
        if !lanes.isEmpty {
            CycleHistoryCard(lanes: lanes, usage: { model.usage(of: $0, in: $1, among: family, turns: turns, now: now) },
                             cause: { model.cause(of: $0, in: $1, among: family, turns: turns) }, width: width, text: t)
        }
    }
    @ViewBuilder private func usage(_ width: CGFloat) -> some View {
        let allSources = model.sources(now: now)
        let shared = family.count > 1, services = Array(Set(allSources.map(\.familyID)))
        let year = model.activity.days(last: 365, of: source.id, in: source.familyID, shared: shared, now: now)
        let quotaWeek = model.activity.quotaWindowCost(for: source, provider: provider, among: allSources, now: now)
        let stats = usageStats(year)
        if !stats.isEmpty || quotaWeek != nil {
            let reported = !(model.activity.reports[source.familyID] ?? [:]).isEmpty && source.familyID == "codex"
            let card = SourceUsageCard(days: Array(year.suffix(30)), stats: stats, quotaWeek: quotaWeek, quotaWeekLocalOnlyBadge: reported,
                                       info: usageInfo(year: year, quotaWeek: quotaWeek, reported: reported), text: t)
            // Logs do not tell which account used a model.
            if !shared, !model.activity.models(last: 30, of: [source.familyID], now: now).isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    card
                    ModelsCard(activity: model.activity, services: [source.familyID], connected: services, now: now, text: t).frame(width: ((width - 12) * 0.42).rounded())
                }.fixedSize(horizontal: false, vertical: true)
            } else { card }
        }
    }
    private func usageInfo(year: [ServiceTokens.Day], quotaWeek: QuotaWindowCost?, reported: Bool) -> String? {
        var parts: [String] = []
        if year.contains(where: { $0.tokens > 0 }) {
            parts.append(t(reported ? "Counted for the whole account, other devices included." : "Counted from the logs on this Mac: input, output and cache. Ordinary desktop chats are not included."))
        }
        if quotaWeek != nil || year.contains(where: { $0.cost?.hasValue == true }) {
            parts.append(t(reported && quotaWeek != nil
                ? "Weekly window USD is estimated from logs on this Mac matched to this account's weekly reset time. “+” marks tokens without public pricing."
                : "API-equivalent USD is estimated using public API rates. “+” marks tokens without public pricing."))
        }
        return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
    }
    private func usageStats(_ year: [ServiceTokens.Day]) -> [SourceUsageCard.Stat] {
        let usage = provider.usage, wholeLife = usage?.totalDays == nil ? usage : nil
        func sum(_ days: ArraySlice<ServiceTokens.Day>) -> Int64 { days.reduce(0) { $0 + $1.tokens } }
        func shown(_ tokens: Int64) -> String { tokens > 0 ? t.tokens(tokens) : "—" }
        func costNote(_ days: ArraySlice<ServiceTokens.Day>) -> String? {
            guard let estimate = CostEstimate.sum(days.compactMap(\.cost)), estimate.usd > 0 else { return nil }
            let coverage = ServiceTokens.costCoverage(days).map { " (" + t("This Mac only") + " \($0)%)" } ?? ""
            return t.cost(estimate, compact: true, approx: true) + coverage
        }
        var stats: [SourceUsageCard.Stat] = []
        if year.contains(where: { $0.tokens > 0 }) || usage?.totalTokens != nil {
            let todayCost = costNote(year.suffix(1))
            let weekCost = costNote(year.suffix(7))
            stats = [.init(title: t("Today"), value: shown(year.last?.tokens ?? 0), note: todayCost),
                     .init(title: t("Last %d days", 7), value: shown(sum(year.suffix(7))), note: weekCost),
                     .init(title: t("Peak day"), value: shown(max(wholeLife?.peakDailyTokens ?? 0, year.map(\.tokens).max() ?? 0)))]
            if let total = wholeLife?.totalTokens { stats.append(.init(title: t("All time"), value: t.tokens(total))) }
            else { stats.append(.init(title: t("Past year"), value: shown(sum(year[...])))) }
        }
        if let extra = provider.claudeExtraUsage, extra.enabled { stats.append(.init(title: t("Extra usage"), value: money(extra.used, extra.currency), note: extra.limit.map { t("Limit %@", money($0, extra.currency)) })) }
        if let cny = provider.selectedProduct?.meters.first(where: { $0.id == "local.today.cny" && ($0.resetAt ?? .distantPast) > now }) {
            stats.append(.init(title: t("Estimated CNY"), value: cny.formattedValue))
        }
        return stats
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
        if let account {
            let linked = account.connection == .currentSession || account.credentialsHandedToCodex == true
            LabeledContent { Text(t(linked ? "Codex on this Mac" : "Saved in QuotaClock")).foregroundStyle(.secondary); if case .signInRequired = source.status { } else { signInAgain(account) } } label: {
                InfoLabel(title: t("Login"), info: t("Using the current account does not save credentials. QuotaClock saves credentials for independent accounts, enabling ongoing monitoring and one-click switching."))
            }
        }
        if account != nil || api != nil {
            Toggle(t("Read this source"), isOn: Binding(get: { enabled }, set: { model.setProduct(productID, enabled: $0) }))
        }
        if let api { CustomAPIRows(model: model, api: api) }
        if source.familyID == "antigravity", let draft = drafts.first {
            LabeledContent { Text(t("Antigravity on this Mac")).foregroundStyle(.secondary) } label: { InfoLabel(title: t("Login"), info: ConnectionFields.explanation(draft, t)) }
        } else if let inlineDraft { ProductConnectionRows(model: model, draft: inlineDraft, single: true, explains: true) }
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
private struct ProductConnectionRows: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject var draft: ConnectionDraft
    let single: Bool
    /// Puts the explanation beside the field, where no heading carries it.
    var explains = false
    @State private var connecting = false
    @State private var problem: String?
    @State private var saved = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var enabled: Bool { model.platform.enabledProducts.contains(draft.product.id) }
    var body: some View {
        Group {
            if !single {
                Toggle(isOn: Binding(get: { enabled }, set: { model.setProduct(draft.product.id, enabled: $0) })) { InfoLabel(title: draft.product.displayName, info: ConnectionFields.explanation(draft, t)) }
            }
            if enabled {
                ConnectionFields(draft: draft, text: t, inCard: true, explains: explains).disabled(connecting)
                if draft.isChanged || connecting || problem != nil || saved {
                    CardRow {
                        HStack(spacing: 8) {
                            if connecting { ProgressView().controlSize(.small); Text(t("Validating…")).foregroundStyle(.secondary) }
                            else if let problem { Label(t(problem), systemImage: "info.circle").textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
                            else if saved, !draft.isChanged { Label(t("Connected"), systemImage: "checkmark").foregroundStyle(.secondary) }
                            Spacer()
                            Button(t("Save and Validate"), action: connect).disabled(connecting || !draft.isComplete)
                        }
                    }
                }
                if case .key = draft.kind, draft.hasSavedKey {
                    LabeledContent(t("Saved key")) { Button(t("Remove Key")) { model.removeKey(draft.product); draft.load() } }
                }
            }
        }.onChange(of: draft.isChanged) { _, changed in if changed { saved = false; problem = nil } }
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
        LabeledContent(t("Base URL")) { Text(api.baseURL).textSelection(.enabled).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
        LabeledContent(t("Model")) { Text(api.model).textSelection(.enabled).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
        LabeledContent {
            if model.validatingAPI { ProgressView().controlSize(.small) }
            Button(t("Validate")) { Task { await model.validateAPI(api) } }.disabled(model.validatingAPI)
        } label: {
            InfoLabel(title: t("Connection"), info: t("Only requests made through QuotaClock are counted. Requests from other apps and account quotas are not available here.") + "\n\n" + t("Validation sends a tiny fixed request and may incur a small API charge. Automatic refresh sends no model requests."))
        }
        if let feedback = model.apiFeedback { CardRow { Text(t(feedback)).font(.system(size: 11)).foregroundStyle(.secondary).textSelection(.enabled) } }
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
        Group {
            LabeledContent(text("Nickname")) {
                TextField(text("Nickname"), text: $draft, prompt: Text(text(required ? "Required" : "Optional"))).cardField().focused($focused).onSubmit(commit)
            }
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
