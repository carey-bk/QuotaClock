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
        }.frame(width: 420, height: 600)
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
        }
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

private struct StepHeader<Trailing: View>: View {
    let id: String, name: String
    let text: WindowText
    let back: () -> Void
    var backDisabled = false
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(spacing: 10) {
            Button(action: back) { Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).padding(6).contentShape(Rectangle()) }
                .buttonStyle(.plain).padding(-6).disabled(backDisabled).accessibilityLabel(text("Back"))
            ServiceLogo(id: id, name: name); Text(name).font(.system(size: 16, design: .serif)).accessibilityAddTraits(.isHeader); Spacer()
            trailing
        }.padding([.horizontal, .top], 20).padding(.bottom, 4)
    }
}
private struct StepFooter<Actions: View>: View {
    let text: WindowText
    var busy: String?
    let cancel: () -> Void
    @ViewBuilder var actions: Actions
    var body: some View {
        HStack(spacing: 8) {
            if let busy { ProgressView().controlSize(.small); Text(busy).foregroundStyle(.secondary) }
            Spacer()
            Button(text("Cancel"), action: cancel).keyboardShortcut(.cancelAction)
            actions
        }.padding(.horizontal, 20).padding(.vertical, 14)
    }
}
private struct Problem: View {
    let message: String
    var body: some View { Label(message, systemImage: "exclamationmark.triangle").textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
}

private struct AddConnectionView: View {
    @ObservedObject var model: SnapshotController
    let providerID: String
    let back: () -> Void
    let close: (String?) -> Void
    @State private var drafts: [ConnectionDraft] = []
    @State private var selected = ""
    private var t: WindowText { WindowText(language: model.preferences.language) }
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
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var name: String {
        if case .engine(let definition) = draft.kind { return definition.name }
        return t(ProviderCatalog.name(draft.product.providerID))
    }
    var body: some View {
        VStack(spacing: 0) {
            StepHeader(id: draft.product.providerID, name: name, text: t, back: { undo(); back() }) {
                if case .engine = draft.kind {
                    Link(destination: URL(string: "https://github.com/steipete/CodexBar/blob/\(ProviderEngineCatalog.revision)/docs/providers.md")!) { Label(t("Setup guide"), systemImage: "arrow.up.forward").font(.system(size: 11)) }
                }
            }
            Form {
                Section {
                    if choices.count > 1 { Picker(t("Product"), selection: $selected) { ForEach(choices) { Text($0.product.displayName).tag($0.id) } } }
                    ConnectionFields(draft: draft, text: t)
                } footer: {
                    Text(ConnectionFields.explanation(draft, t)).font(.system(size: 11)).foregroundStyle(.secondary).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                Section {
                    TextField(t("Nickname"), text: $nickname, prompt: Text(t("Optional")))
                    if !NicknameRow.isValid(nickname, required: false) { Text(t("Use 1–16 letters and spaces for the nickname.")).font(.system(size: 11)).foregroundStyle(.secondary) }
                }
                if let problem { Section { Problem(message: t(problem)) } }
            }.formStyle(.grouped).disabled(work != nil)
            StepFooter(text: t, busy: work == nil ? nil : t("Validating…"), cancel: { undo(); close(nil) }) {
                // A service can be down for a moment; its settings are still worth keeping.
                if problem != nil, work == nil { Button(t("Add Anyway"), action: finish) }
                Button(t("Connect"), action: connect).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .disabled(work != nil || !draft.isComplete || !NicknameRow.isValid(nickname, required: false))
            }
        }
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
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var valid: Bool { NicknameRow.isValid(nickname, required: true) }
    private var linked: Bool { model.accounts.contains { $0.identityKey == model.currentCodexIdentity } }
    var body: some View {
        VStack(spacing: 0) {
            StepHeader(id: "codex", name: "Codex", text: t, back: back, backDisabled: model.signingIn) { }
            Form {
                Section {
                    TextField(t("Nickname"), text: $nickname, prompt: Text(t("Required"))).disabled(model.signingIn)
                    if !nickname.isEmpty, !valid { Text(t("Use 1–16 letters and spaces for the nickname.")).font(.system(size: 11)).foregroundStyle(.secondary) }
                } footer: { caption(t("The nickname tells your accounts apart, for example Work or Personal.")) }
                if model.signingIn { Section { CodexSignInProgress(model: model) } }
                else if let feedback = model.accountFeedback { Section { Problem(message: t(feedback)) } }
                if !model.signingIn, model.currentCodexIdentity != nil, !linked {
                    Section {
                        LabeledContent(t("Codex on this Mac")) { Button(t("Use Current Account")) { model.linkCodex(signature: nickname) }.disabled(!valid) }
                    } footer: { caption(t("Read your current Codex login without saving credentials. Monitoring stops when you sign out of or switch Codex accounts.")) }
                }
            }.formStyle(.grouped)
            StepFooter(text: t, cancel: { if model.signingIn { model.cancelCodexSignIn() }; close(nil) }) {
                Button(t("Sign In") + "…") { model.signInCodex(signature: nickname) }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(!valid || model.signingIn || model.switchingAccountID != nil)
                    .help(t("Sign in and save credentials in QuotaClock for ongoing monitoring and one-click account switching."))
            }
        }.onChange(of: model.providerSetup.completedSourceID) { _, source in if let source { close(source) } }
    }
    private func caption(_ value: String) -> some View { Text(value).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading) }
}

/// Saves another Claude Code account, for its own row and for switching Terminal's `claude` to it.
private struct AddClaudeAccountView: View {
    @ObservedObject var model: SnapshotController
    let back: () -> Void
    let close: (String?) -> Void
    @State private var nickname = ""
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var valid: Bool { NicknameRow.isValid(nickname, required: true) }
    var body: some View {
        VStack(spacing: 0) {
            StepHeader(id: "claude-code", name: t("Claude Code account"), text: t, back: back, backDisabled: model.signingIn) { }
            Form {
                Section {
                    TextField(t("Nickname"), text: $nickname, prompt: Text(t("Required"))).disabled(model.signingIn)
                    if !nickname.isEmpty, !valid { Text(t("Use 1–16 letters and spaces for the nickname.")).font(.system(size: 11)).foregroundStyle(.secondary) }
                } footer: { caption(t("Claude Code signs this account in, in your browser, and keeps it in a folder of QuotaClock's own. Your Terminal and Claude Desktop logins stay as they are.")) }
                if model.signingIn { Section { HStack(spacing: 8) { ProgressView().controlSize(.small); Text(t("Finish signing in to Claude in your browser.")).foregroundStyle(.secondary) } } }
                else if let feedback = model.accountFeedback { Section { Problem(message: t(feedback)) } }
            }.formStyle(.grouped)
            StepFooter(text: t, cancel: { model.signInTask?.cancel(); close(nil) }) {
                Button(t("Sign In") + "…") { model.signInClaude(signature: nickname) }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .disabled(!valid || model.signingIn || model.switchingAccountID != nil || ClaudeCodeCLI.path() == nil)
            }
        }.onChange(of: model.providerSetup.completedSourceID) { _, source in if let source { close(source) } }
    }
    private func caption(_ value: String) -> some View { Text(value).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading) }
}

private struct AddCustomAPIView: View {
    @ObservedObject var model: SnapshotController
    let back: () -> Void
    let close: (String?) -> Void
    @State private var config = GenericAPIConfiguration(name: "", baseURL: "", model: "")
    @State private var key = ""
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        VStack(spacing: 0) {
            StepHeader(id: "custom", name: t("Custom API"), text: t, back: back, backDisabled: model.validatingAPI) {
                InfoButton(text: t("Only requests made through QuotaClock are counted. Requests from other apps and account quotas are not available here."))
            }
            Form {
                Section {
                    TextField(t("Provider Name"), text: $config.name)
                    TextField(t("Base URL"), text: $config.baseURL, prompt: Text(verbatim: "https://api.example.com/v1"))
                    SecureField(t("API Key"), text: $key)
                    TextField(t("Model"), text: $config.model)
                    LabeledContent(t("Protocol"), value: "Responses")
                } footer: {
                    Text(t("Validation sends a tiny fixed request and may incur a small API charge. Automatic refresh sends no model requests.")).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                }
                if let feedback = model.apiFeedback, !model.validatingAPI { Section { Problem(message: t(feedback)) } }
            }.formStyle(.grouped).disabled(model.validatingAPI)
            StepFooter(text: t, busy: model.validatingAPI ? t("Validating…") : nil, cancel: { close(nil) }) {
                Button(t("Connect")) {
                    let pending = config
                    Task { if await model.validateAndAdd(pending, key: key) { key = ""; close(pending.providerID) } }
                }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .disabled(model.validatingAPI || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (try? config.endpoint()) == nil)
            }.disabled(model.validatingAPI)
        }.interactiveDismissDisabled(model.validatingAPI)
    }
}
