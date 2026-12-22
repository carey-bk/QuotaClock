import SwiftUI
import QuotaCore

/// Everything that can be set for one source, in a dialog over its page.
struct SourceSettingsView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject private var alerts = QuotaNotifications.shared
    let source: SourcePresentation
    @State private var drafts: [ConnectionDraft] = []
    @State private var confirmingRemoval = false
    @State private var height: CGFloat = 240
    @Environment(\.dismiss) private var dismiss
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var account: ProviderAccount? { model.accounts.first { $0.sourceID == source.id } }
    private var api: GenericAPIConfiguration? { model.customAPIs.first { $0.providerID == source.id } }
    private var products: [ProductDescriptor] { account == nil && api == nil ? model.productDefinitions.filter { $0.providerID == source.id && $0.supported } : [] }
    private var enabled: Bool { model.enabled(source.id) }
    private var isClaude: Bool { account?.providerID == ClaudeCodeAccountStore.providerID }
    /// A key or a login choice fits among the other settings. Several products or an engine's many fields need room of their own.
    private var inlineDraft: ConnectionDraft? {
        guard drafts.count == 1, let draft = drafts.first else { return nil }
        switch draft.kind { case .engine: return nil; default: return draft }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ServiceMark(familyID: source.familyID, size: 24).frame(width: 28)
                SourceTitle(source: source, label: source.accountLabel, size: 18)
                Spacer(minLength: 0)
            }.padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 14)
            // As tall as its rows, up to what fits any screen.
            ScrollView {
                cards.padding(.horizontal, 20).padding(.vertical, 2).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }.frame(height: min(height, 520)).scrollBounceBehavior(.basedOnSize)
            HStack {
                if source.isRememberedLogin {
                    // Its history and last figures only; the login itself stays with the service.
                    Button(t("Forget This Account"), role: .destructive) { dismiss(); model.forgetLogin(source.id) }
                } else {
                    Button(t(account != nil ? "Remove Account…" : "Remove Service…"), role: .destructive) { confirmingRemoval = true }.disabled(model.signingIn || model.switchingAccountID != nil || model.validatingAPI)
                }
                Spacer()
                // Return stays with the fields.
                Button(t("Done")) { dismiss() }.keyboardShortcut(.cancelAction)
            }.padding(.horizontal, 20).padding(.vertical, 16)
        }
        .frame(width: 560)
        .onAppear { if drafts.isEmpty { drafts = products.map(ConnectionDraft.init); drafts.forEach { $0.load() } } }
        .confirmationDialog(removal.title, isPresented: $confirmingRemoval) {
            Button(t("Remove"), role: .destructive, action: remove)
            Button(t("Cancel"), role: .cancel) { }
        } message: { Text(removal.message) }
    }
    private var cards: some View {
        VStack(spacing: 12) {
            SettingsCard(title: t("Source Settings")) {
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
            }
            if inlineDraft == nil, let first = drafts.first {
                SettingsCard(title: t("Connection"), info: drafts.count == 1 ? ConnectionFields.explanation(first, t) : nil) {
                    ForEach(drafts) { ProductConnectionRows(model: model, draft: $0, single: drafts.count == 1) }
                }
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

    // MARK: Name and connection

    @ViewBuilder private var connection: some View {
        NicknameRow(value: source.nickname ?? "", required: account != nil, text: t) { name in
            if let account { model.renameAccount(account, signature: name) } else { model.saveNickname(name, for: source.id) }
        }.disabled(model.switchingAccountID != nil)
        if let account {
            let linked = !isClaude && (account.connection == .currentSession || account.credentialsHandedToCodex == true)
            LabeledContent {
                Text(t(linked ? "Codex on this Mac" : "Saved in QuotaClock")).foregroundStyle(.secondary)
                Button(t(account.connection == .currentSession ? "Sign In" : "Sign In Again")) {
                    // The page shows how it goes on.
                    dismiss(); model.signInCodex(signature: account.signature, replacing: account)
                }.disabled(model.signingIn || model.switchingAccountID != nil)
            } label: {
                InfoLabel(title: t("Login"), info: t(isClaude
                    ? "Claude Code signs this account in, in your browser, and keeps it in a folder of QuotaClock's own. Your Terminal and Claude Desktop logins stay as they are."
                    : "Using the current account does not save credentials. QuotaClock saves credentials for independent accounts, enabling ongoing monitoring and one-click switching."))
            }
        }
        if account != nil || api != nil {
            Toggle(t("Read this source"), isOn: Binding(get: { enabled }, set: { model.setProduct(model.productID(source.id), enabled: $0) }))
        }
        if let api { CustomAPIRows(model: model, api: api) }
        if source.familyID == "antigravity", let draft = drafts.first {
            LabeledContent { Text(t("Antigravity on this Mac")).foregroundStyle(.secondary) } label: { InfoLabel(title: t("Login"), info: ConnectionFields.explanation(draft, t)) }
        } else if let inlineDraft { ProductConnectionRows(model: model, draft: inlineDraft, single: true, explains: true) }
    }

    // MARK: Removal

    private var removal: (title: String, message: String) {
        if account != nil {
            return (t("Remove this account from QuotaClock?"), t(isClaude ? "This removes its saved login and its quota history. Claude Code and Claude Desktop stay signed in."
                                                                       : "This removes its saved login and its quota history. Codex remains signed in."))
        }
        if api != nil { return (t("Remove this API, its key and local usage history?"), "") }
        return (t("Stop reading %@?", source.title), t("Its settings stay on this Mac, so you can add it again at any time."))
    }
    private func remove() {
        dismiss(); AppNavigator.shared.destination = .overview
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
        .onAppear {
            draft = value
            // A dialog puts the cursor into its first field, where a stray key would replace the name.
            DispatchQueue.main.async { focused = false }
        }
        .onChange(of: value) { _, next in if !focused { draft = next } }
        .onChange(of: focused) { _, active in if !active { commit(); if !Self.isValid(draft, required: required) { draft = value } } }
        .onDisappear(perform: commit) // The dialog may close while the cursor is still in the field.
    }
    private func commit() {
        let name = ProviderAccount.normalizedSignature(draft)
        guard name != value, Self.isValid(name, required: required) else { return }
        save(name)
    }
}
