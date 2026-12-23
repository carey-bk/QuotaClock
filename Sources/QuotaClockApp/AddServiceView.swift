import SwiftUI
import QuotaCore

/// Find a service, fill in what it needs and see it connect, all in one dialog.
struct AddServiceView: View {
    enum Step: Equatable { case browse, codex, claudeAccount, service(String), custom }
    @ObservedObject var model: SnapshotController
    @State private var step: Step
    @State private var query = ""
    @State private var signedIn: Set<String> = []
    @FocusState private var searching: Bool
    @Environment(\.dismiss) private var dismiss
    private var t: WindowText { WindowText(language: model.preferences.language) }
    init(model: SnapshotController, step: Step? = nil, query: String = "") {
        self.model = model
        _step = State(initialValue: step ?? (model.signingIn ? .codex : .browse)); _query = State(initialValue: query)
    }
    var body: some View {
        Group {
            switch step {
            case .browse: browse
            case .codex: AddCodexView(model: model, back: back, close: close)
            case .claudeAccount: AddClaudeAccountView(model: model, back: back, close: close)
            case .service(let id): AddConnectionView(model: model, providerID: id, back: back, close: close)
            case .custom: AddCustomAPIView(model: model, back: back, close: close)
            }
        }.frame(width: 500)
    }
    private func back() { step = .browse }
    /// Ends the dialog, showing the new source when there is one.
    private func close(_ source: String?) {
        if let source { AppNavigator.shared.destination = .source(source) }
        dismiss()
    }

    // MARK: Browsing

    private static let local = LocalLogins.order, common = ["gemini", "deepseek", "kimi", "glm", "bailian"]
    /// Other names people look for.
    private static let aliases: [String: String] = [
        "codex": "openai chatgpt", "claude-code": "anthropic", "antigravity": "google gemini", "gemini": "google bard app", "glm": "智谱 智譜 bigmodel z.ai", "kimi": "月之暗面 moonshot", "bailian": "百炼 百煉 通义 通義 qwen 阿里云 alibaba dashscope",
        "engine-doubao": "豆包 字节 volcengine", "engine-moonshot": "月之暗面", "engine-mimo": "小米", "engine-stepfun": "阶跃星辰", "engine-alibaba": "阿里云 百炼 通义", "engine-qwencloud": "通义 阿里云", "engine-zai": "智谱", "engine-grok": "xai"
    ]
    private func entry(_ id: String) -> ServiceEntry { ServiceEntry(id, model: model) }
    private var engines: [ServiceEntry] { ProviderEngineCatalog.all.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }.map { entry($0.providerID) } }
    private var results: [ServiceEntry] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return ((Self.local + Self.common).map(entry) + engines).filter { item in
            let text = item.name + " " + item.id + " " + (Self.aliases[item.id] ?? "")
            return words.allSatisfy { text.localizedCaseInsensitiveContains($0) }
        }
    }
    private var browse: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text(t("Add Service")).font(.system(size: 16, weight: .semibold)).accessibilityAddTraits(.isHeader)
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField(t("Search %d services", ProviderCatalog.providers.count), text: $query).textFieldStyle(.plain).focused($searching)
                        .onSubmit { if !query.isEmpty, let first = results.first { choose(first.id) } }
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.plain).accessibilityLabel(t("Clear"))
                    }
                }.font(.system(size: 13)).padding(.horizontal, 10).frame(height: 30).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            }.padding([.horizontal, .top], 20).padding(.bottom, 4)
            Form {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    let found = Self.local.filter(signedIn.contains), rest = Self.local.filter { !signedIn.contains($0) }
                    if !found.isEmpty { Section(t("Signed in on this Mac")) { ForEach(found.map(entry)) { row($0) } } }
                    Section(t("Popular")) { ForEach((rest + Self.common).map(entry)) { row($0) } }
                    Section(t("More services")) { ForEach(engines) { row($0) } }
                } else if results.isEmpty {
                    Section { Text(t("Nothing found. A service with a Responses-compatible API can be added as a custom API.")).foregroundStyle(.secondary) }
                } else { Section(t("Results for “%@”", query)) { ForEach(results) { row($0) } } }
            }.formStyle(.grouped)
            HStack {
                Button(t("Custom API") + "…") { model.apiFeedback = nil; step = .custom }
                Spacer()
                Button(t("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
            }.padding(.horizontal, 20).padding(.vertical, 14)
        }.frame(height: 600)
        .onAppear { searching = true }
        .task { signedIn = model.onboardingPreview ? Set(Self.local) : await Task.detached { LocalLogins.found() }.value }
    }
    private func row(_ item: ServiceEntry) -> some View {
        Button { choose(item.id) } label: {
            ServiceRow(entry: item) {
                if !item.connected { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary) }
                else if Self.first(for: item.id, model) != nil { ServiceRow<EmptyView>.capsule(t("Add another")) }
                else { ServiceRow<EmptyView>.connected(t("Connected")) }
            }
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
    /// The step that connects a service, or another account of it. Nil when nothing is left to connect.
    static func first(for id: String, _ model: SnapshotController) -> Step? {
        if id == "codex" { return .codex }
        let connected = ServiceEntry.isConnected(id, model)
        return connected ? (id == "claude-code" ? .claudeAccount : nil) : .service(id)
    }
    private func choose(_ id: String) {
        guard let next = Self.first(for: id, model) else { return close(id) } // Shows the source instead.
        model.accountFeedback = nil; step = next
    }
}

/// A service as the lists of the dialog and the welcome guide show it.
@MainActor struct ServiceEntry: Identifiable {
    let id: String, name: String, detail: String, connected: Bool
    init(_ id: String, model: SnapshotController) {
        let t = WindowText(language: model.preferences.language)
        self.id = id; connected = Self.isConnected(id, model)
        if let engine = ProviderEngineCatalog.all.first(where: { $0.providerID == id }) {
            name = engine.name; detail = engine.sources.filter { $0 != "auto" }.map { ConnectionFields.method($0, t) }.joined(separator: " · ")
            return
        }
        if let api = model.customAPIs.first(where: { $0.providerID == id }) { name = api.name; detail = t("Custom API"); return }
        name = t(ProviderCatalog.name(id))
        switch id {
        case "codex":
            let count = model.accounts.filter { $0.providerID == "codex" }.count
            detail = count == 0 ? t("Codex app or a browser sign-in") : t("%d accounts connected", count)
        case "claude-code": detail = "Claude Code · Claude Desktop"
        case "antigravity": detail = t("Antigravity on this Mac")
        case "gemini": detail = t("Gemini app · Google sign-in in QuotaClock")
        case "glm": detail = t("API key of the coding plan")
        case "bailian": detail = t("Command-line sign-in")
        default: detail = t("API Key")
        }
    }
    static func isConnected(_ id: String, _ model: SnapshotController) -> Bool {
        id == "codex" ? model.accounts.contains { $0.providerID == "codex" }
            : model.productDefinitions.filter { $0.providerID == id && $0.supported }.allSatisfy { model.platform.enabledProducts.contains($0.id) }
    }
}
struct ServiceRow<Trailing: View>: View {
    let entry: ServiceEntry
    @ViewBuilder let trailing: () -> Trailing
    var body: some View {
        HStack(spacing: 10) {
            ServiceLogo(id: entry.id, name: entry.name)
            VStack(alignment: .leading, spacing: 1) { Text(entry.name).font(.system(size: 14, design: .serif)); Text(entry.detail).font(.system(size: 10)).foregroundStyle(.secondary) }.lineLimit(1)
            Spacer()
            trailing()
        }.contentShape(Rectangle())
    }
    static func capsule(_ title: String) -> some View { Text(title).font(.system(size: 11)).padding(.horizontal, 8).padding(.vertical, 3).background(Color.primary.opacity(0.08), in: Capsule()) }
    static func connected(_ title: String) -> some View { Label(title, systemImage: "checkmark").font(.system(size: 11)).foregroundStyle(.secondary) }
}

/// Which of the services that read a local login have one. Only looks at which account files exist, never at credentials.
enum LocalLogins {
    static let order = ["codex", "claude-code", "antigravity"]
    static func found(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Set<String> {
        func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: home.appendingPathComponent(path).path) }
        var result: Set<String> = []
        if exists(".codex/auth.json") { result.insert("codex") }
        if exists(".claude.json") || exists("Library/Application Support/Claude/config.json") { result.insert("claude-code") }
        if exists("Library/Application Support/Antigravity") { result.insert("antigravity") }
        return result
    }
}

// MARK: Steps

/// One step: whose it is, what will happen, its settings on cards, and the button for it. As tall as it needs to be.
private struct StepPage<Trailing: View, Cards: View, Actions: View>: View {
    let id: String, name: String
    let lead: String
    let text: WindowText
    /// What is under way; nothing can be changed meanwhile.
    var busy: String?
    var locked = false
    let back: () -> Void
    let cancel: () -> Void
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var cards: Cards
    @ViewBuilder var actions: Actions
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button(action: back) { Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).padding(6).contentShape(Rectangle()) }
                    .buttonStyle(.plain).padding(-6).disabled(locked).accessibilityLabel(text("Back"))
                ServiceLogo(id: id, name: name)
                Text(name).font(.system(size: 18, design: .serif)).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                trailing
            }.padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 12)
            FittingScroll(limit: 460) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(lead).font(.system(size: 12)).foregroundStyle(.secondary).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 2)
                    cards
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 8) {
                if let busy { ProgressView().controlSize(.small); Text(busy).foregroundStyle(.secondary) }
                Spacer()
                Button(text("Cancel"), action: cancel).keyboardShortcut(.cancelAction)
                actions
            }.padding(.horizontal, 20).padding(.vertical, 16)
        }
    }
}
private struct OutwardLink: View {
    let title: String, url: URL
    var body: some View { Link(destination: url) { Label(title, systemImage: "arrow.up.forward").font(.system(size: 11)) }.foregroundStyle(QuotaClockColors.accent) }
}
private struct Problem: View {
    let message: String
    var body: some View { OverviewCard(padding: 12) { Label(message, systemImage: "exclamationmark.triangle").font(.system(size: 12)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) } }
}
/// The name a new source goes by.
private struct NewNicknameRow: View {
    @Binding var name: String
    let required: Bool
    let text: WindowText
    var focus: FocusState<Bool>.Binding?
    var body: some View {
        LabeledContent(text("Nickname")) { TextField(text("Nickname"), text: $name, prompt: Text(text(required ? "Required" : "Optional"))).cardField().focused(focus) }
        if !name.isEmpty, !NicknameRow.isValid(name, required: required) { NoteRow(text: text("Use 1–16 letters and spaces for the nickname.")) }
        else if required { NoteRow(text: text("The nickname tells your accounts apart, for example Work or Personal.")) }
    }
}

private struct AddConnectionView: View {
    @ObservedObject var model: SnapshotController
    let providerID: String
    let back: () -> Void
    let close: (String?) -> Void
    @State private var drafts: [ConnectionDraft] = []
    @State private var selected = ""
    var body: some View {
        VStack(spacing: 0) {
            if let draft = drafts.first(where: { $0.id == selected }) { ConnectionStep(model: model, draft: draft, choices: drafts, selected: $selected, back: back, close: close).id(selected) }
        }.onAppear {
            drafts = model.productDefinitions.filter { $0.providerID == providerID && $0.supported && !model.platform.enabledProducts.contains($0.id) }.map(ConnectionDraft.init)
            drafts.forEach { $0.load() }; selected = drafts.first?.id ?? ""
        }
    }
}
private struct ConnectionStep: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject var draft: ConnectionDraft
    let choices: [ConnectionDraft]
    @Binding var selected: String
    let back: () -> Void
    let close: (String?) -> Void
    @State private var nickname = ""
    @State private var problem: String?
    @State private var work: Task<Void, Never>?
    @FocusState private var typing: Bool
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var name: String {
        if case .engine(let definition) = draft.kind { return definition.name }
        return t(ProviderCatalog.name(draft.product.providerID))
    }
    var body: some View {
        StepPage(id: draft.product.providerID, name: name, lead: ConnectionFields.explanation(draft, t), text: t, busy: work == nil ? nil : t("Validating…"),
                 back: { undo(); back() }, cancel: { undo(); close(nil) }) {
            if case .engine = draft.kind { OutwardLink(title: t("Setup guide"), url: URL(string: "https://github.com/steipete/CodexBar/blob/\(ProviderEngineCatalog.revision)/docs/providers.md")!) }
            else if let page = ConnectionFields.keyPage(draft.product.id) { OutwardLink(title: t("Get an API key"), url: page) }
        } cards: {
            SettingsCard(title: t("Connection")) {
                if choices.count > 1 { LabeledContent(t("Product")) { Picker(t("Product"), selection: $selected) { ForEach(choices) { Text($0.product.displayName).tag($0.id) } }.labelsHidden().fixedSize() } }
                ConnectionFields(draft: draft, text: t, inCard: true, focus: $typing)
                NewNicknameRow(name: $nickname, required: false, text: t)
            }.disabled(work != nil)
            if let problem { Problem(message: t(problem)) }
        } actions: {
            // A service can be down for a moment; its settings are still worth keeping.
            if problem != nil, work == nil { Button(t("Add Anyway"), action: finish) }
            Button(t("Connect"), action: connect).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                .disabled(work != nil || !draft.isComplete || !NicknameRow.isValid(nickname, required: false))
        }.onAppear { if case .key = draft.kind { DispatchQueue.main.async { typing = true } } }
    }
    private func connect() {
        problem = nil
        draft.remember()
        work = Task {
            let outcome = await model.connect(draft)
            guard !Task.isCancelled else { return }
            work = nil; problem = outcome
            if outcome == nil { finish() }
        }
    }
    private func finish() {
        // Only the product that was connected stays; another one tried before it in this dialog does not.
        for other in choices where other !== draft { model.abandon(other) }
        let value = ProviderAccount.normalizedSignature(nickname)
        if !value.isEmpty { model.saveNickname(value, for: draft.product.providerID) }
        close(draft.product.providerID)
    }
    private func undo() {
        work?.cancel(); work = nil
        choices.forEach(model.abandon)
    }
}

private struct AddCodexView: View {
    @ObservedObject var model: SnapshotController
    let back: () -> Void
    let close: (String?) -> Void
    @State private var nickname = ""
    /// Reads the login this Mac already has, for as long as nobody asks for another one.
    @State private var usesLocal = true
    @FocusState private var typing: Bool
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var valid: Bool { NicknameRow.isValid(nickname, required: true) }
    private var offersLocal: Bool { model.currentCodexIdentity != nil && !model.accounts.contains { $0.identityKey == model.currentCodexIdentity } }
    private var local: Bool { offersLocal && usesLocal }
    private static let saving = "Sign in and save credentials in QuotaClock for ongoing monitoring and one-click account switching."
    var body: some View {
        StepPage(id: "codex", name: "Codex", lead: t(offersLocal ? "Choose which Codex login to show." : Self.saving), text: t, locked: model.signingIn, back: back,
                 cancel: { if model.signingIn { model.cancelCodexSignIn() }; close(nil) }) { } cards: {
            if model.signingIn, !local { OverviewCard { CodexSignInProgress(model: model, cancels: false) } }
            else {
                Group {
                    if offersLocal {
                        SettingsCard(title: t("Login")) {
                            choice(true, t("Codex on this Mac"), t("Read your current Codex login without saving credentials. Monitoring stops when you sign out of or switch Codex accounts."))
                            choice(false, t("Browser sign-in"), t(Self.saving))
                        }
                    }
                    SettingsCard(title: t("New account")) { NewNicknameRow(name: $nickname, required: true, text: t, focus: $typing) }
                }.disabled(model.signingIn)
                if let feedback = model.accountFeedback { Problem(message: t(feedback)) }
            }
        } actions: {
            Button(local ? t("Connect") : t("Sign In") + "…") { if local { model.linkCodex(signature: nickname) } else { model.signInCodex(signature: nickname) } }
                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(!valid || model.signingIn || model.switchingAccountID != nil)
        }
        .onAppear { DispatchQueue.main.async { typing = true } }
        .onChange(of: model.providerSetup.completedSourceID) { _, source in if let source { close(source) } }
    }
    private func choice(_ value: Bool, _ title: String, _ detail: String) -> some View {
        CardRow {
            Button { usesLocal = value } label: {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Image(systemName: usesLocal == value ? "largecircle.fill.circle" : "circle").foregroundStyle(usesLocal == value ? AnyShapeStyle(QuotaClockColors.accent) : AnyShapeStyle(.tertiary))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                        Text(detail).font(.system(size: 11)).foregroundStyle(.secondary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }.padding(.vertical, 4).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(usesLocal == value ? .isSelected : [])
        }
    }
}

/// Saves another Claude Code account, for its own row and for switching Terminal's `claude` to it.
private struct AddClaudeAccountView: View {
    @ObservedObject var model: SnapshotController
    let back: () -> Void
    let close: (String?) -> Void
    @State private var nickname = ""
    @State private var installed = true
    @FocusState private var typing: Bool
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var valid: Bool { NicknameRow.isValid(nickname, required: true) }
    var body: some View {
        StepPage(id: "claude-code", name: t("Claude Code account"), lead: t("Claude Code signs this account in, in your browser, and keeps it in a folder of QuotaClock's own. Your Terminal and Claude Desktop logins stay as they are."),
                 text: t, busy: model.signingIn ? t(CodexSignInProgress.claude) : nil, locked: model.signingIn, back: back, cancel: { model.signInTask?.cancel(); close(nil) }) { } cards: {
            SettingsCard(title: t("New account")) { NewNicknameRow(name: $nickname, required: true, text: t, focus: $typing) }.disabled(model.signingIn)
            if !installed { Problem(message: t("Claude Code is not installed in Terminal. Install it, then try again.")) }
            else if !model.signingIn, let feedback = model.accountFeedback { Problem(message: t(feedback)) }
        } actions: {
            Button(t("Sign In") + "…") { model.signInClaude(signature: nickname) }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                .disabled(!valid || !installed || model.signingIn || model.switchingAccountID != nil)
        }
        .onAppear { look(); DispatchQueue.main.async { typing = true } }
        // It may have been installed meanwhile.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in look() }
        .onChange(of: model.providerSetup.completedSourceID) { _, source in if let source { close(source) } }
    }
    private func look() { installed = ClaudeCodeCLI.path() != nil }
}

private struct AddCustomAPIView: View {
    @ObservedObject var model: SnapshotController
    let back: () -> Void
    let close: (String?) -> Void
    @State private var config = GenericAPIConfiguration(name: "", baseURL: "", model: "")
    @State private var key = ""
    @FocusState private var typing: Bool
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        StepPage(id: "custom", name: t("Custom API"), lead: t("Validation sends a tiny fixed request and may incur a small API charge. Automatic refresh sends no model requests."),
                 text: t, busy: model.validatingAPI ? t("Validating…") : nil, locked: model.validatingAPI, back: back, cancel: { close(nil) }) {
            InfoButton(text: t("Only requests made through QuotaClock are counted. Requests from other apps and account quotas are not available here."))
        } cards: {
            SettingsCard(title: t("Connection")) {
                LabeledContent(t("Provider Name")) { TextField(t("Provider Name"), text: $config.name, prompt: Text(t("Required"))).cardField().focused($typing) }
                LabeledContent(t("Base URL")) { TextField(t("Base URL"), text: $config.baseURL, prompt: Text(verbatim: "https://api.example.com/v1")).cardField() }
                LabeledContent(t("API Key")) { SecureField(t("API Key"), text: $key, prompt: Text(t("Paste the key here"))).cardField() }
                LabeledContent(t("Model")) { TextField(t("Model"), text: $config.model, prompt: Text(t("Required"))).cardField() }
                LabeledContent(t("Protocol")) { Text(verbatim: "Responses").foregroundStyle(.secondary) }
            }.disabled(model.validatingAPI)
            if let feedback = model.apiFeedback, !model.validatingAPI { Problem(message: t(feedback)) }
        } actions: {
            Button(t("Connect")) {
                let pending = config
                Task { if await model.validateAndAdd(pending, key: key) { key = ""; close(pending.providerID) } }
            }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                .disabled(model.validatingAPI || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (try? config.endpoint()) == nil)
        }
        .onAppear { DispatchQueue.main.async { typing = true } }
        .interactiveDismissDisabled(model.validatingAPI)
    }
}
