import SwiftUI
import QuotaCore

/// One source on one screen: what is left, how each cycle went, and what was used. Its settings are a dialog of their own.
struct SourceDetailView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject private var navigator = AppNavigator.shared
    let source: SourcePresentation
    let now: Date
    /// Tokens or cost, as chosen at the top of the window.
    let unit: UsageUnit
    @Bindable private var choices = DisplayChoices.shared
    private var range: UsageRange { choices.sourceRange }
    @State private var history: QuotaHistory?
    /// What went out of a balance and what was paid in.
    @State private var course: BalanceCourse?
    /// What DeepSeek Harness puts down in yuan for the past year.
    @State private var harnessCost: Double?
    /// The turns of every window of this source, those of five hours included.
    @State private var courses: [String: [QuotaCycle]] = [:]
    /// The turns of this source and of the others of its service, which the logs may not tell apart.
    @State private var turns: [String: [String: [QuotaCycle]]] = [:]
    @State private var interval: (seconds: TimeInterval, longest: TimeInterval, limitedByService: Bool)?
    @State private var confirmingSwitch = false
    @Environment(\.colorScheme) private var scheme
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var provider: ProviderQuota { model.quota(source.id) }
    private var account: ProviderAccount? { model.accounts.first { $0.sourceID == source.id } }
    private var api: GenericAPIConfiguration? { model.customAPIs.first { $0.providerID == source.id } }
    /// The product whose figures are shown.
    private var productID: String { model.productID(source.id) }
    private var enabled: Bool { model.enabled(source.id) }
    /// The balance or the credits of a source without quotas.
    private var balance: Meter? { source.windows.isEmpty ? provider.primaryMeter.flatMap { [.balance, .credits].contains($0.kind) ? $0 : nil } : nil }
    private var family: [SourcePresentation] { model.sources(now: now).filter { $0.familyID == source.familyID } }
    var body: some View {
        SteadyPage { room in
            let width = max(320, room - 44)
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
                    if enabled { cycles(width); consumption(width) }
                    footer
                }.frame(width: width).padding(.horizontal, 22).padding(.vertical, 16).background(ThinScrollers.Finest())
            }
        }
        .task(id: model.snapshot?.revision) {
            guard let coordinator = model.coordinator else { history = history ?? QuotaHistory(); return }
            let known = await coordinator.history(productID), spending = balance.map {
                BalanceCourse(history: known, meterID: $0.id, value: NSDecimalNumber(decimal: $0.value).doubleValue, readAt: source.updatedAt ?? now, now: now)
            }
            if balance != nil, source.familyID == "deepseek" { harnessCost = DeepSeekLocalUsage.spent(last: 365, now: now) }
            let all = await model.turns(of: family, now: now), own = QuotaCycle.turns(of: source, history: known, now: now, withShort: true)
            interval = await coordinator.refreshInterval(productID)
            guard !Task.isCancelled else { return }
            // Together, so that the page does not change twice.
            if all != turns { turns = all }
            if own != courses { courses = own }
            if spending != course { course = spending }
            history = known
        }
        .sheet(isPresented: $navigator.editingSource) { SourceSettingsView(model: model, source: source) }
        .confirmationDialog(t("Switch to %@?", account?.signature ?? ""), isPresented: $confirmingSwitch) {
            if let account { Button(t("Switch")) { model.switchCodexAccount(account) } }
            Button(t("Cancel"), role: .cancel) { }
        } message: { Text(t(switchNote)) }
    }

    // MARK: Last line

    private var footer: some View {
        HStack(spacing: 12) {
            if enabled { Text([source.updatedAt.map { t.updated($0, now: now) }, pace].compactMap { $0 }.joined(separator: " · ")).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2) }
            Spacer(minLength: 0)
            Button { navigator.editingSource = true } label: { Label(t("Source Settings"), systemImage: "slider.horizontal.3") }.fixedSize()
        }.padding(.horizontal, 2)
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
            // Of a single account there is nothing to tell apart.
            if source.isCurrentLogin == true, family.count > 1 {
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
        // The progress of a sign-in says the same.
        if let feedback = model.accountFeedback, account != nil, feedback != CodexSignInProgress.claude || !model.signingIn { return (t(feedback), false) }
        guard enabled else { return (t("Paused. Nothing is being read for this source."), false) }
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
            if !enabled {
                if account != nil || api != nil { Button(t("Resume")) { model.setProduct(productID, enabled: true) } }
            } else if let account, note.warning { signInAgain(account) }
            else if source.status != .live, !source.isRememberedLogin {
                Button(t("Retry")) { model.refresh(source.id) }.disabled(model.refreshing || model.switchingAccountID != nil)
            }
        }.font(.system(size: 12))
    }
    private func signInAgain(_ account: ProviderAccount) -> some View {
        Button(t(account.connection == .currentSession ? "Sign In" : "Sign In Again")) { model.signInCodex(signature: account.signature, replacing: account) }
            .disabled(model.signingIn || model.switchingAccountID != nil)
    }
    @ViewBuilder private var figures: some View {
        if source.windows.isEmpty {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t(source.headlineLabel)).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                    Text(source.headline ?? "—").font(.system(size: 40, design: .serif)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                    if let details = balanceDetails { Text(details).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(2) }
                }.frame(minWidth: 150, maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                if let balance {
                    HStack(alignment: .top, spacing: 16) {
                        stat(t("Spent today"), course?.spent(last: 1).map(balance.formatted) ?? "—")
                        stat(t("Spent in 7 days"), course?.spent(last: 7).map(balance.formatted) ?? "—")
                        if let days = course?.lasts(NSDecimalNumber(decimal: balance.value).doubleValue) {
                            stat(t("Lasts about"), days > 365 ? t("Over a year") : t.days(max(1, Int(days.rounded())))).help(t("At the pace of the last 7 days"))
                        } else if let last = course?.lastSpent { stat(t("Last spent"), t.date(last, "MM/dd")) }
                    }.frame(maxWidth: 360).layoutPriority(1) // The balance needs less than half.
                }
            }
        } else {
            let windows = source.matrix.map { matrix in matrix.families.flatMap { family in matrix.windows.compactMap { matrix.item(family, $0) } } } ?? source.windows
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 28, alignment: .top), count: min(2, windows.count)), spacing: 14) { ForEach(windows) { figure($0, size: windows.count > 2 ? 28 : 40) } }
        }
    }
    /// Without a gift the balance is all topped up, so one figure says everything.
    private var balanceDetails: String? {
        var parts: [String] = []
        if let split = provider.primaryBalance, let gift = split.granted, gift > 0 {
            if let paid = split.toppedUp { parts.append(t("Topped up") + " " + split.formatted(paid)) }
            parts.append(t("Granted") + " " + split.formatted(gift))
        }
        // Accounts may hold several currencies.
        parts += (provider.selectedProduct?.meters ?? []).filter { $0.kind == .balance && $0.id != balance?.id }.map(\.formattedValue)
        if provider.balanceAvailable == false { parts.append(t("Not enough for API calls")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    private func figure(_ window: QuotaWindowPresentation, size: CGFloat) -> some View {
        let tint = window.tone.color(scheme)
        return VStack(alignment: .leading, spacing: size < 40 ? 4 : 6) {
            Text(t.window(window, of: source)).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline) {
                Text(QuotaFormat.percentage(window.remaining)).font(.system(size: size, design: .serif)).monospacedDigit().foregroundStyle(tint ?? .primary).contentTransition(.numericText())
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
            Text(value).font(.system(size: 20, design: .serif)).monospacedDigit().contentTransition(.numericText())
        }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }

    // MARK: Cycles and use

    @ViewBuilder private func cycles(_ width: CGFloat) -> some View {
        if let balance {
            SourceBalanceCard(meter: balance, history: history, course: course, readAt: source.updatedAt ?? now, width: width, text: t)
        } else if !source.windows.isEmpty {
            SourceCyclesCard(source: source, history: history, turns: courses,
                             usage: { model.usage(of: $0, in: $1, among: family, turns: turns, now: now) }, cause: { model.cause(of: $0, in: $1, among: family, turns: turns) },
                             unit: unit, width: width, now: now, text: t)
        }
    }
    @ViewBuilder private func consumption(_ width: CGFloat) -> some View {
        let shared = family.count > 1 && TokenActivity.countsPerAccount(source.familyID), year = model.activity.days(last: 365, of: source.id, in: source.familyID, shared: shared, now: now)
        // Without any price there is only one unit to speak of.
        let used = year.contains { $0.tokens > 0 }, unit = year.contains { $0.cost?.hasValue == true } ? unit : .tokens
        let facts = facts(year, unit), quiet = balance != nil && !year.suffix(30).contains { $0.tokens > 0 }, topUps = course?.topUps ?? []
        if quiet, used || !topUps.isEmpty {
            if !topUps.isEmpty, let balance { TopUpsCard(topUps: topUps, meter: balance, text: t) }
            if used { past(year, width - 28) }
        } else if used || !facts.isEmpty {
            // Logs do not tell which account used a model.
            let models = used && !shared && !model.activity.models(last: 30, of: [source.familyID], now: now).isEmpty, half = models ? ((width - 12) / 2).rounded(.down) : width
            let usage = UsageFacts(range: range, days: used ? Array(year.suffix(60)) : [], first: year.first { $0.tokens > 0 }?.date)
            HStack(alignment: .top, spacing: 12) {
                SourceUsageCard(usage: usage, facts: facts, info: info(year), range: $choices.sourceRange, unit: unit, width: half - 28, text: t).frame(width: half)
                if models { ModelsCard(activity: model.activity, services: [source.familyID], connected: Array(Set(model.sources(now: now).map(\.familyID))), now: now, unit: unit, range: range, text: t) }
            }.fixedSize(horizontal: false, vertical: true)
            if !topUps.isEmpty, let balance { TopUpsCard(topUps: topUps, meter: balance, text: t) }
        }
    }
    /// A service that was not used for a month still has a year to tell of.
    private func past(_ year: [ServiceTokens.Day], _ room: CGFloat) -> some View {
        let days = year.filter { $0.tokens > 0 }, total = days.reduce(0) { $0 + $1.tokens }
        let facts: [SourceUsageCard.Fact] = [days.last.map { .init(title: t("Last recorded"), value: t.date($0.date, "MM/dd")) }, .init(title: t("Active days"), value: t.days(days.count)),
            days.max { $0.tokens < $1.tokens }.map { .init(title: t("Busiest day"), value: t.date($0.date, "MM/dd") + " · " + t.tokens($0.tokens)) },
            model.activity.cacheShare(of: [source.familyID], last: 365, now: now).map { .init(title: t("Read from cache"), value: QuotaFormat.percentage($0)) },
            harnessCost.flatMap { cost in cost > 0 ? .init(title: t("Estimated spending"), value: BalanceAmount(currency: "CNY", total: Decimal(cost)).formatted(Decimal(cost))) : nil }].compactMap { $0 }
        return PastUseCard(title: t("Used on this Mac"), detail: t("Past year"), info: info(year) ?? "", total: t.tokens(total), facts: facts,
                           models: Array(model.activity.models(last: 365, of: [source.familyID], now: now).prefix(5)), width: room, text: t)
    }
    private func info(_ year: [ServiceTokens.Day]) -> String? {
        guard year.contains(where: { $0.tokens > 0 }) else { return nil }
        if source.familyID == "deepseek" { return t("Counted by DeepSeek Harness on this Mac: input, output and cache. Its newer versions may no longer keep this count. Whatever uses your API key still shows in the balance.") }
        let reported = source.familyID == "codex" && !(model.activity.reports[source.familyID] ?? [:]).isEmpty
        let several = !reported && family.count > 1
        return [t(reported ? "Counted for the whole account, other devices included." : "Counted from the logs on this Mac: input, output and cache. Ordinary desktop chats are not included."),
                several ? t("The logs name no account, so every account of this service is included.") : nil,
                year.contains { $0.cost?.hasValue == true } ? t("API-equivalent USD is estimated using public API rates. “+” marks tokens without public pricing.") : nil].compactMap { $0 }.joined(separator: "\n\n")
    }
    private func facts(_ year: [ServiceTokens.Day], _ unit: UsageUnit) -> [SourceUsageCard.Fact] {
        let usage = provider.usage, wholeLife = usage?.totalDays == nil ? usage : nil
        var facts: [SourceUsageCard.Fact] = []
        if let extra = provider.claudeExtraUsage, extra.enabled {
            facts.append(.init(title: t("Extra usage"), value: [money(extra.used, extra.currency), extra.limit.map { t("Limit %@", money($0, extra.currency)) }].compactMap { $0 }.joined(separator: " · ")))
        }
        if let cny = provider.selectedProduct?.meters.first(where: { $0.id == "local.today.cny" && ($0.resetAt ?? .distantPast) > now }) { facts.append(.init(title: t("Estimated CNY"), value: cny.formattedValue)) }
        // What the service itself counted reaches back further, but only in tokens.
        if let total = wholeLife?.totalTokens, unit == .tokens { facts.append(.init(title: t("All time"), value: t.tokens(total))) }
        else if let sum = ServiceTokens.sum(year), sum.tokens > 0 { facts.append(.init(title: t("Past year"), value: t.figures(sum.tokens, sum.cost, unit, compact: true).main)) }
        let busiest = year.filter { $0.value(unit) > 0 }.max { $0.value(unit) < $1.value(unit) }
        if let peak = wholeLife?.peakDailyTokens, unit == .tokens, peak > busiest?.tokens ?? 0 { facts.append(.init(title: t("Peak day"), value: t.tokens(peak))) }
        else if let busiest { facts.append(.init(title: t("Busiest day"), value: t.date(busiest.date, "MM/dd") + " · " + t.figures(busiest.tokens, busiest.cost, unit, compact: true).main)) }
        if !(family.count > 1 && TokenActivity.countsPerAccount(source.familyID)), let cached = model.activity.cacheShare(of: [source.familyID], last: range.rawValue, now: now) { facts.append(.init(title: t("Read from cache"), value: QuotaFormat.percentage(cached))) }
        return facts
    }
    private func money(_ value: Double?, _ currency: String?) -> String {
        guard let value, let currency else { return "—" }
        return value.formatted(.currency(code: currency).locale(t.locale).precision(.fractionLength(0...2)))
    }
}

/// The browser round trip of a sign-in. Claude Code opens the page of a Claude account by itself.
struct CodexSignInProgress: View {
    static let claude = "Finish signing in to Claude in your browser."
    @ObservedObject var model: SnapshotController
    var cancels = true
    @State private var copied = false
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(t(model.accountFeedback == Self.claude ? Self.claude : model.signInPrompt == nil ? "Preparing sign-in…" : "Finish signing in in your browser, then return here. No device code is needed."))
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
                if cancels { Button(t("Cancel")) { model.cancelCodexSignIn() } }
            }
        }.onChange(of: model.signInPrompt?.url) { _, _ in copied = false }
    }
}
