import Foundation

public enum ClaudeCodeAccountError: Error, LocalizedError, Sendable, Equatable {
    case claudeMissing, signInFailed, alreadySaved, otherAccount, storage
    public var errorDescription: String? {
        switch self {
        case .claudeMissing: "Claude Code is not installed in Terminal. Install it, then try again."
        case .signInFailed: "The sign-in did not finish. Try again, and complete it in the browser."
        case .alreadySaved: "This Claude account is already saved."
        case .otherAccount: "Signed in, but with another Claude account. Choose the account named in QuotaClock in the browser."
        case .storage: "Could not save the Claude account."
        }
    }
}

/// Runs the `claude` command of Terminal for a login of its own. Never handles credentials: Claude Code keeps and renews them.
public enum ClaudeCodeCLI {
    public static func path(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String? {
        [home.path + "/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude", home.path + "/.claude/local/claude"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }
    /// The environment a login of its own runs in. Nil is Terminal's own login.
    static func environment(configDirectory: URL?, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String: String] {
        var environment = ["HOME": home.path, "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "TERM": "dumb", "NO_COLOR": "1"]
        if let configDirectory { environment["CLAUDE_CONFIG_DIR"] = configDirectory.path }
        return environment
    }
    /// Exit status and output. The output of `auth` commands names no credential.
    static func run(_ arguments: [String], configDirectory: URL?, timeout: TimeInterval) async throws -> (status: Int32, output: Data) {
        guard let binary = path() else { throw ClaudeCodeAccountError.claudeMissing }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = arguments
        process.environment = environment(configDirectory: configDirectory)
        process.currentDirectoryURL = configDirectory ?? FileManager.default.temporaryDirectory
        let output = Pipe()
        process.standardOutput = output; process.standardError = FileHandle.nullDevice; process.standardInput = FileHandle.nullDevice
        try process.run()
        return try await withTaskCancellationHandler {
            let deadline = Date().addingTimeInterval(timeout)
            while process.isRunning {
                if Task.isCancelled || Date() > deadline { process.terminate(); break }
                try? await Task.sleep(for: .milliseconds(250))
            }
            process.waitUntilExit()
            let data = output.fileHandleForReading.readDataToEndOfFile().prefix(65_536)
            try Task.checkCancellation()
            return (process.terminationStatus, Data(data))
        } onCancel: { process.terminate() }
    }
    /// Whether that login is signed in, and its subscription.
    static func status(configDirectory: URL?) async -> (signedIn: Bool, plan: String?) {
        guard let result = try? await run(["auth", "status", "--json"], configDirectory: configDirectory, timeout: 20),
              let json = try? JSONSerialization.jsonObject(with: result.output) as? [String: Any] else { return (false, nil) }
        return (json["loggedIn"] as? Bool == true, json["subscriptionType"] as? String)
    }
}

/// Claude Code logins saved in QuotaClock. Each is signed in with `claude auth login` in a folder of its own, so it
/// never touches Terminal's login, and Claude Code keeps and renews it there. Switching signs Terminal's login in anew.
public actor ClaudeCodeAccountStore {
    public static let providerID = "claude-code"
    private let root: URL
    private let home: URL
    public init(root: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("QuotaClock/ClaudeAccounts", isDirectory: true),
                home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.root = root; self.home = home
    }
    private var registry: URL { root.appendingPathComponent("accounts.json") }
    public nonisolated func folder(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }

    public func accounts() throws -> [ProviderAccount] {
        guard FileManager.default.fileExists(atPath: registry.path) else { return [] }
        return try JSONDecoder().decode([ProviderAccount].self, from: Data(contentsOf: registry))
    }
    private func save(_ accounts: [ProviderAccount]) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let data = try JSONEncoder().encode(accounts)
        try data.write(to: registry, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: registry.path)
    }

    /// The account of a Claude Code login, as its own settings name it. Read on any thread.
    public nonisolated static func identity(configDirectory: URL?, home: URL = FileManager.default.homeDirectoryForCurrentUser)
        -> (key: String, email: String?)? {
        let file = configDirectory?.appendingPathComponent(".claude.json") ?? home.appendingPathComponent(".claude.json")
        guard let data = try? Data(contentsOf: file), data.count <= 8_388_608,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let account = json["oauthAccount"] as? [String: Any], let id = account["accountUuid"] as? String,
              UUID(uuidString: id) != nil, let key = LoginKey.make("claude", id.lowercased()) else { return nil }
        return (key, account["emailAddress"] as? String)
    }
    /// Who Terminal's `claude` is signed in as, if it is.
    public func currentIdentity() async -> String? {
        guard await ClaudeCodeCLI.status(configDirectory: nil).signedIn else { return nil }
        return Self.identity(configDirectory: nil, home: home)?.key
    }

    /// Signs a new account in, in a folder of its own. The browser opens for it.
    public func signIn(signature: String, replacing id: UUID? = nil) async throws -> ProviderAccount {
        var saved = try accounts()
        let accountID = id ?? UUID()
        let folder = folder(accountID)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let fresh = id == nil
        do {
            let login = try await ClaudeCodeCLI.run(["auth", "login", "--claudeai"], configDirectory: folder, timeout: 600)
            let status = await ClaudeCodeCLI.status(configDirectory: folder)
            guard login.status == 0, status.signedIn, let identity = Self.identity(configDirectory: folder) else { throw ClaudeCodeAccountError.signInFailed }
            if let id, let old = saved.first(where: { $0.id == id }), old.identityKey != identity.key { throw ClaudeCodeAccountError.otherAccount }
            if saved.contains(where: { $0.id != accountID && $0.identityKey == identity.key }) { throw ClaudeCodeAccountError.alreadySaved }
            var account = ProviderAccount(id: accountID, providerID: Self.providerID, signature: signature, identityKey: identity.key,
                                          email: identity.email, plan: status.plan, connection: .independent)
            if let old = saved.first(where: { $0.id == accountID }) { account.signature = old.signature }
            saved.removeAll { $0.id == accountID }; saved.append(account)
            try save(saved)
            return account
        } catch {
            if fresh { await forget(folder) }
            throw error
        }
    }
    public func rename(_ id: UUID, signature: String) throws {
        var saved = try accounts()
        guard let index = saved.firstIndex(where: { $0.id == id }) else { throw ClaudeCodeAccountError.storage }
        saved[index].signature = signature
        try save(saved)
    }
    /// Signs the account's own login out and removes its folder. Terminal's login stays as it is.
    public func remove(_ id: UUID) async throws {
        var saved = try accounts()
        saved.removeAll { $0.id == id }
        try save(saved)
        await forget(folder(id))
    }
    private func forget(_ folder: URL) async {
        _ = try? await ClaudeCodeCLI.run(["auth", "logout"], configDirectory: folder, timeout: 30)
        try? FileManager.default.removeItem(at: folder)
    }
    /// Signs Terminal's `claude` in as this account, through Claude Code's own sign-in in the browser.
    public func switchTerminal(to id: UUID) async throws {
        guard let account = try accounts().first(where: { $0.id == id }) else { throw ClaudeCodeAccountError.storage }
        var arguments = ["auth", "login", "--claudeai"]
        if let email = account.email, email.contains("@") { arguments += ["--email", email] }
        let login = try await ClaudeCodeCLI.run(arguments, configDirectory: nil, timeout: 600)
        guard login.status == 0, await ClaudeCodeCLI.status(configDirectory: nil).signedIn else { throw ClaudeCodeAccountError.signInFailed }
        guard Self.identity(configDirectory: nil, home: home)?.key == account.identityKey else { throw ClaudeCodeAccountError.otherAccount }
    }
}

/// Reads one saved Claude Code account through Claude Code's own `/usage`, in that account's folder.
/// Claude Code reads and renews its login there itself, so no Keychain item of Claude's is opened.
public struct ClaudeCodeAccountAdapter: ProductAdapter, AccountProductAdapter {
    public var loginKey: String? { account.identityKey }
    public let descriptor: ProductDescriptor
    public let presentation: AccountPresentation
    public let accountLabel: String?
    private let account: ProviderAccount
    private let folder: URL
    private let transport: any ClaudeUsageTransport
    /// Each read starts Claude Code for a few seconds.
    public var minimumRefreshInterval: TimeInterval { 600 }
    public init(account: ProviderAccount, currentIdentity: String?, folder: URL, transport: any ClaudeUsageTransport = BundledProviderEngine()) {
        descriptor = account.descriptor; presentation = account.presentation(currentIdentity: currentIdentity)
        accountLabel = AccountLabel.masked(account.email); self.account = account; self.folder = folder; self.transport = transport
    }
    public func fetchProduct(at date: Date) async throws -> ProductQuota {
        guard let claude = ClaudeCodeCLI.path() else { throw ProviderFetchError.unavailable }
        let data = try await transport.claudeUsage(environment: ["CLAUDE_CONFIG_DIR": folder.path, "CLAUDE_CLI_PATH": claude])
        var product = try ProviderEngineAdapter.parse(data, engineID: "claude", productID: account.productID,
                                                      providerID: ClaudeCodeAccountStore.providerID, displayName: "Claude", at: date)
        product.account = presentation; product.accountLabel = accountLabel; product.accountKey = account.identityKey
        if product.planName == nil, let plan = account.plan { product.planName = plan.capitalized }
        return try product.validated()
    }
}

/// An adapter for one saved account; the coordinator stamps its products with it.
public protocol AccountProductAdapter {
    var presentation: AccountPresentation { get }
    var accountLabel: String? { get }
    /// Tells its login apart from others, where another source of the service may read the same one.
    var loginKey: String? { get }
}
public extension AccountProductAdapter { var loginKey: String? { nil } }
extension CodexAccountAdapter: AccountProductAdapter {}

public protocol ClaudeUsageTransport: Sendable {
    /// The engine's reading of Claude through the `claude` command, in the given environment.
    func claudeUsage(environment: [String: String]) async throws -> Data
}
