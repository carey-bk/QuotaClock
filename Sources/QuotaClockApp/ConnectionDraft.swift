import SwiftUI
import QuotaCore

/// What it takes to read one product: a key, a tool's login, or a choice between two local apps.
/// Shared by the add-service dialog and a source's details.
@MainActor final class ConnectionDraft: ObservableObject, Identifiable {
    enum Kind { case key, engine(ProviderEngineDefinition), cli, claude, local, web }
    let product: ProductDescriptor
    let kind: Kind
    @Published var key = ""
    @Published var engine = ProviderEngineSettings()
    @Published var profile: String
    @Published var claudeSource: String
    @Published private(set) var hasSavedKey = false
    /// The stored engine settings. Nil while they could not be read, so they are never overwritten by accident.
    @Published private(set) var savedEngine: ProviderEngineSettings?
    nonisolated var id: String { product.id }
    private var keychain: ProductKeychain { ProductKeychain(.init(providerID: product.providerID, productID: product.id)) }

    init(_ product: ProductDescriptor) {
        self.product = product
        if let definition = ProviderEngineCatalog.all.first(where: { $0.productID == product.id }) { kind = .engine(definition) }
        else if product.connection == "key" { kind = .key }
        else if product.connection == "cli" { kind = .cli }
        else if product.connection == "web" { kind = .web }
        else if product.providerID == "claude-code" { kind = .claude }
        else { kind = .local }
        profile = UserDefaults.standard.string(forKey: "profile.\(product.id)") ?? "default"
        claudeSource = UserDefaults.standard.string(forKey: "claude.loginSource") ?? "code"
    }
    func load() {
        if case .key = kind { hasSavedKey = keychain.read() != nil }
        if case .engine(let definition) = kind, savedEngine == nil, let saved = try? ProviderEngineConfiguration.load(definition.id) { savedEngine = saved; engine = saved }
    }
    private var trimmedKey: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Enough is filled in to try a connection.
    var isComplete: Bool {
        switch kind {
        case .key: !trimmedKey.isEmpty || hasSavedKey
        case .engine: savedEngine != nil
        case .cli: !profile.trimmingCharacters(in: .whitespaces).isEmpty
        case .claude, .local: true
        case .web: GeminiWebSession.shared.signedIn
        }
    }
    /// Something differs from what is stored.
    var isChanged: Bool {
        switch kind {
        case .key: !trimmedKey.isEmpty
        case .engine: savedEngine != nil && savedEngine != engine
        case .cli: profile != UserDefaults.standard.string(forKey: profileKey) ?? "default"
        case .claude: claudeSource != UserDefaults.standard.string(forKey: "claude.loginSource") ?? "code"
        case .local, .web: false
        }
    }
    func save() throws {
        guard isChanged else { return }
        switch kind {
        case .key: try keychain.save(trimmedKey); key = ""; hasSavedKey = true
        case .engine(let definition): try ProviderEngineConfiguration.save(engine, provider: definition.id); savedEngine = engine
        case .cli: UserDefaults.standard.set(profile.trimmingCharacters(in: .whitespaces), forKey: profileKey)
        case .claude: UserDefaults.standard.set(claudeSource, forKey: "claude.loginSource")
        case .local, .web: break
        }
        objectWillChange.send()
    }

    // MARK: Trying a connection

    private struct Stored { let key: String?, engine: ProviderEngineSettings?, profile: String?, claudeSource: String? }
    private var stored: Stored?
    private var profileKey: String { "profile.\(product.id)" }
    var wasTried: Bool { stored != nil }
    /// Notes what is stored before the first attempt, so that cancelling can put it back.
    func remember() {
        guard stored == nil else { return }
        var key: String?
        if case .key = kind { key = keychain.read() }
        stored = Stored(key: key, engine: savedEngine, profile: UserDefaults.standard.string(forKey: profileKey), claudeSource: UserDefaults.standard.string(forKey: "claude.loginSource"))
    }
    /// Puts back what was stored before the first attempt. A key or cookie entered for it does not stay on this Mac.
    func restore() throws {
        guard let stored else { return }
        switch kind {
        case .key:
            if keychain.read() != stored.key { if let old = stored.key { try keychain.save(old) } else { try keychain.delete() } }
            key = ""; hasSavedKey = stored.key != nil
        case .engine(let definition):
            if let old = stored.engine, old != savedEngine { try ProviderEngineConfiguration.save(old, provider: definition.id); savedEngine = old }
        case .cli: UserDefaults.standard.set(stored.profile, forKey: profileKey)
        case .claude: UserDefaults.standard.set(stored.claudeSource, forKey: "claude.loginSource")
        case .local, .web: break
        }
        self.stored = nil
    }
}

extension SnapshotController {
    /// Saves the draft, switches its product on and reads it once. Returns why that failed, or nil once figures are in.
    func connect(_ draft: ConnectionDraft) async -> String? {
        guard !onboardingPreview, let coordinator else { return "Request failed" }
        let product = draft.product, started = Date()
        do {
            let changed = draft.isChanged
            try draft.save()
            if changed, let next = await coordinator.invalidate(product.id) { show(next) }
            var next = platform
            next.enabledProducts.insert(product.id)
            if !(next.connectionOrder ?? []).contains(product.providerID) { next.connectionOrder = (next.connectionOrder ?? []) + [product.providerID] }
            savePlatform(next)
            show(try await coordinator.configure(next))
        } catch { return "Could not save the connection. Check the fields and try again." }
        let controller = self
        await coordinator.refresh(productID: product.id) { next in await MainActor.run { controller.show(next) } }
        // The periodic refresh may have been first; then its answer counts.
        while !Task.isCancelled, Date().timeIntervalSince(started) < 60 {
            let health = await coordinator.current().providers.flatMap(\.activeProducts).first { $0.id == product.id }?.health
            if let health, let attempt = health.lastAttempt, attempt >= started.addingTimeInterval(-1) {
                return health.state == .healthy ? nil : health.reason ?? health.state.displayName
            }
            try? await Task.sleep(for: .milliseconds(300))
        }
        return Task.isCancelled ? nil : "Request timed out"
    }
    /// Takes back a connection that was only tried: the product is off again and its stored settings are as before.
    func abandon(_ draft: ConnectionDraft) {
        guard !onboardingPreview, draft.wasTried else { return }
        setProduct(draft.product.id, enabled: false)
        do { try draft.restore() } catch { self.error = "Could not save the connection. Check the fields and try again." }
    }
}

/// The rows of a connection, inside a form section.
struct ConnectionFields: View {
    @ObservedObject var draft: ConnectionDraft
    let text: WindowText
    /// A form labels its fields by itself; a card needs them set out as rows.
    var inCard = false
    /// Puts the explanation beside the field, where no heading carries it.
    var explains = false
    /// Puts the cursor into the key, where that is all there is to enter.
    var focus: FocusState<Bool>.Binding?
    @State private var showsAdvanced = false
    static func method(_ source: String, _ t: WindowText) -> String {
        t(["auto": "Automatic", "api": "API Key", "web": "Browser sign-in", "cli": "Command-line sign-in", "oauth": "Account authorization", "statusline": "App on this Mac"][source] ?? source)
    }
    /// Where a service hands out its keys.
    static func keyPage(_ product: String) -> URL? {
        ["deepseek.api": "https://platform.deepseek.com/api_keys", "glm.coding-plan": "https://bigmodel.cn/usercenter/proj-mgmt/apikeys", "kimi.code": "https://www.kimi.com/code/console",
         "kimi.api": "https://platform.kimi.com/console/api-keys", "kimi.api-international": "https://platform.kimi.ai/console/api-keys"][product].flatMap(URL.init)
    }
    /// The long explanation, shown on request.
    static func explanation(_ draft: ConnectionDraft, _ t: WindowText) -> String {
        switch draft.kind {
        case .key: t("Stored in macOS Keychain for this product only.")
        case .engine: t("Read with the CodexBar data engine. Sign in to the service's own tool first, or enter its credentials. They stay in a private file on this Mac that only you can read, and never reach widgets or the screen saver.")
        case .cli: t("Uses your official Bailian CLI login. Sign in with bl auth login --console in Terminal.")
        case .claude: t("Choose the signed-in Claude app on this Mac. Desktop reads its encrypted login through macOS Keychain. Open the selected app to renew an expired session, then refresh. Accounts are never mixed.")
        case .local: draft.product.providerID == "antigravity"
            ? t("Reads model quotas from the Antigravity app signed in on this Mac. Open Antigravity and sign in, then refresh. QuotaClock does not store Antigravity credentials.") : t("Uses your local CLI session.")
        case .web: t("Sign in to Google once in a window of QuotaClock. The sign-in stays in QuotaClock, apart from your browsers and the Gemini app, and is only used to read gemini.google.com/usage. Sign out here to remove it.")
        }
    }
    var body: some View {
        switch draft.kind {
        case .key: field("API Key", prompt: draft.hasSavedKey ? "Saved. Enter a new one to replace it" : "Paste the key here", $draft.key, secure: true).focused(focus)
        case .engine(let definition): engine(definition)
        case .cli: field("CLI profile", prompt: nil, $draft.profile)
        case .claude: picker("Login source", $draft.claudeSource) { Text("Claude Code CLI").tag("code"); Text("Claude Desktop").tag("desktop") }
        case .local: EmptyView()
        case .web: GoogleSignInRow(draft: draft, text: text, inCard: inCard)
        }
    }
    @ViewBuilder private func label(_ key: String) -> some View {
        if explains { InfoLabel(title: text(key), info: Self.explanation(draft, text)) } else { Text(text(key)) }
    }
    @ViewBuilder private func field(_ key: String, prompt: String?, _ value: Binding<String>, secure: Bool = false) -> some View {
        let prompt = prompt.map { Text(text($0)) }
        if inCard {
            LabeledContent { Group { if secure { SecureField(text(key), text: value, prompt: prompt) } else { TextField(text(key), text: value, prompt: prompt) } }.cardField() } label: { label(key) }
        } else if secure { SecureField(text(key), text: value, prompt: prompt) } else { TextField(text(key), text: value, prompt: prompt) }
    }
    @ViewBuilder private func picker(_ key: String, _ value: Binding<String>, @ViewBuilder options: () -> some View) -> some View {
        if inCard { LabeledContent { Picker(text(key), selection: value, content: options).labelsHidden().fixedSize() } label: { label(key) } }
        else { Picker(text(key), selection: value, content: options) }
    }
    @ViewBuilder private func engine(_ definition: ProviderEngineDefinition) -> some View {
        let method = draft.engine.source, sources = Set(definition.sources)
        let usesKey = !sources.isDisjoint(with: ["api", "oauth"]) && ["auto", "api", "oauth"].contains(method), usesBrowser = sources.contains("web") && ["auto", "web"].contains(method)
        if draft.savedEngine == nil {
            let note = Text(text("The saved settings of this service cannot be read. They are left as they are.")).foregroundStyle(.secondary)
            if inCard { CardRow { note } } else { note }
        } else {
            if definition.sources.count > 1 { picker("Read through", $draft.engine.source) { ForEach(definition.sources, id: \.self) { Text(Self.method($0, text)).tag($0) } } }
            if usesKey { secure("API Key", $draft.engine.apiKey) }
            if usesBrowser { browser }
            if inCard { CardRow { advanced(usesKey: usesKey, usesBrowser: usesBrowser) } } else { advanced(usesKey: usesKey, usesBrowser: usesBrowser) }
        }
    }
    private func advanced(usesKey: Bool, usesBrowser: Bool) -> some View {
        DisclosureGroup(text("Advanced: region, endpoint, workspace"), isExpanded: $showsAdvanced) {
            // A form needs the fields one by one to make rows of them.
            if inCard { VStack(spacing: 0) { advancedFields(usesKey: usesKey, usesBrowser: usesBrowser) } } else { advancedFields(usesKey: usesKey, usesBrowser: usesBrowser) }
        }
    }
    @ViewBuilder private func advancedFields(usesKey: Bool, usesBrowser: Bool) -> some View {
        if !usesKey { secure("API Key", $draft.engine.apiKey) }
        if !usesBrowser { browser }
        field("Region", prompt: "Optional", $draft.engine.region)
        field("Endpoint or enterprise host", prompt: "Optional", $draft.engine.enterpriseHost)
        field("Workspace, project or deployment ID", prompt: "Optional", $draft.engine.workspaceID)
    }
    private func secure(_ key: String, _ value: Binding<String>) -> some View { field(key, prompt: "If the service needs one", value, secure: true) }
    @ViewBuilder private var browser: some View {
        Toggle(text("Read this service's sign-in from your browser"), isOn: $draft.engine.automaticCookies)
        if !draft.engine.automaticCookies { secure("Cookie header", $draft.engine.cookieHeader) }
    }
}

extension View {
    @ViewBuilder func focused(_ focus: FocusState<Bool>.Binding?) -> some View { if let focus { focused(focus) } else { self } }
    /// A text field in a settings card looks like the value it holds, at the end of its row.
    func cardField() -> some View { labelsHidden().textFieldStyle(.plain).multilineTextAlignment(.trailing).frame(maxWidth: 260) }
}

/// The Google sign-in that the Gemini app's usage page is read with.
private struct GoogleSignInRow: View {
    @ObservedObject var draft: ConnectionDraft
    @ObservedObject private var session = GeminiWebSession.shared
    let text: WindowText
    let inCard: Bool
    var body: some View {
        LabeledContent {
            HStack(spacing: 8) {
                Text(session.signedIn ? session.label ?? text("Signed in") : text("Not signed in")).foregroundStyle(.secondary).lineLimit(1)
                if session.signedIn {
                    Button(text("Sign Out")) { Task { await session.signOut(); draft.objectWillChange.send() } }
                    Button(text("Sign In Again…"), action: signIn)
                } else { Button(text("Sign In…"), action: signIn) }
            }
        } label: { Text(text("Google account")) }
    }
    private func signIn() {
        session.signIn(title: text("Sign in to Gemini")) { _ in draft.objectWillChange.send() }
    }
}

