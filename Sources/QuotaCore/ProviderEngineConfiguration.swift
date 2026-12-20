import Foundation
import Darwin

/// Separate from CodexBar's own settings. Provider credentials never enter shared app-group snapshots.
public struct ProviderEngineSettings: Codable, Equatable, Sendable {
    public var source = "auto"
    public var apiKey = ""
    public var cookieHeader = ""
    public var automaticCookies = false
    public var region = ""
    public var enterpriseHost = ""
    public var workspaceID = ""
    public init() {}
}
public enum ProviderEngineConfiguration {
    public static var directory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/QuotaClock/ProviderEngine")
    }
    private static func usesKeychainSecrets(root: URL) -> Bool {
        Bundle.main.bundleIdentifier == "com.quotaclock.app" && root.standardizedFileURL == directory.standardizedFileURL
    }
    private static func secretKeychain(_ provider: String, field: String) -> ProductKeychain {
        ProductKeychain(.init(providerID: "engine." + provider, productID: "engine." + provider, profileID: field))
    }
    private static func validate(_ settings: ProviderEngineSettings) throws {
        let control = CharacterSet.controlCharacters
        for value in [settings.apiKey, settings.cookieHeader, settings.region, settings.workspaceID] {
            guard !value.unicodeScalars.contains(where: control.contains) else { throw ProviderFetchError.invalidResponse }
        }
        let host = settings.enterpriseHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else { return }
        guard host.utf8.count <= 512,
              !host.unicodeScalars.contains(where: { control.contains($0) || CharacterSet.whitespaces.contains($0) }) else {
            throw ProviderFetchError.invalidResponse
        }
        if host.contains("://") {
            guard let parts = URLComponents(string: host), parts.scheme == "https",
                  let name = parts.host, !name.isEmpty, !isLinkLocalHost(name),
                  parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
                  !parts.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }) else {
                throw ProviderFetchError.invalidResponse
            }
        } else {
            guard !host.contains("/"), !host.contains("@"), !host.contains("?"), !host.contains("#"),
                  !isLinkLocalHost(host),
                  host.range(of: #"^[A-Za-z0-9._:-]+$"#, options: .regularExpression) != nil else {
                throw ProviderFetchError.invalidResponse
            }
        }
    }
    private static func isLinkLocalHost(_ raw: String) -> Bool {
        let host = raw.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        return host.hasPrefix("169.254.") || host.hasPrefix("fe80:")
    }
    private static func ensurePrivateDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        var st = stat()
        guard lstat(url.path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR, st.st_uid == getuid() else {
            throw ProviderFetchError.unavailable
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }
    private static func readRegularJSON(_ file: URL) throws -> Data? {
        var st = stat()
        if lstat(file.path, &st) != 0 {
            if errno == ENOENT { return nil }
            throw ProviderFetchError.unavailable
        }
        guard st.st_mode & S_IFMT == S_IFREG, st.st_nlink == 1, st.st_uid == getuid(), st.st_size <= 262_144 else {
            throw ProviderFetchError.invalidResponse
        }
        let fd = open(file.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw ProviderFetchError.unavailable }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        let data = try handle.readToEnd() ?? Data()
        guard data.count <= 262_144 else { throw ProviderFetchError.invalidResponse }
        return data
    }
    private static func writePrivateAtomic(_ data: Data, to file: URL) throws {
        let parent = file.deletingLastPathComponent()
        let staging = parent.appendingPathComponent("." + UUID().uuidString + ".tmp")
        let fd = open(staging.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw ProviderFetchError.unavailable }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        try handle.write(contentsOf: data)
        guard fsync(fd) == 0, rename(staging.path, file.path) == 0 else { throw ProviderFetchError.unavailable }
    }
    public static func url(_ provider: String, root: URL = directory) throws -> URL {
        guard ProviderEngineCatalog.all.contains(where: { $0.id == provider }) else { throw ProviderFetchError.invalidResponse }
        return root.appendingPathComponent(provider, isDirectory: true).appendingPathComponent("config.json")
    }
    public static func load(_ provider: String, root: URL = directory) throws -> ProviderEngineSettings {
        let file = try url(provider, root: root)
        var settings = ProviderEngineSettings()
        if let data = try readRegularJSON(file) {
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rows = json["providers"] as? [[String: Any]], rows.count == 1,
                  let row = rows.first, row["id"] as? String == provider else { throw ProviderFetchError.invalidResponse }
            settings.source = row["source"] as? String ?? "auto"
            settings.apiKey = row["apiKey"] as? String ?? ""
            settings.cookieHeader = row["cookieHeader"] as? String ?? ""
            settings.automaticCookies = row["cookieSource"] as? String == "auto"
            settings.region = row["region"] as? String ?? ""
            settings.enterpriseHost = row["enterpriseHost"] as? String ?? ""
            settings.workspaceID = row["workspaceID"] as? String ?? ""
        }
        if usesKeychainSecrets(root: root) {
            if let storedKey = secretKeychain(provider, field: "apiKey").read() { settings.apiKey = storedKey }
            if let storedCookie = secretKeychain(provider, field: "cookieHeader").read() { settings.cookieHeader = storedCookie }
        }
        return settings
    }
    public static func save(_ settings: ProviderEngineSettings, provider: String, root: URL = directory) throws {
        guard let definition = ProviderEngineCatalog.all.first(where: { $0.id == provider }), definition.sources.contains(settings.source) else { throw ProviderFetchError.invalidResponse }
        try validate(settings)
        let file = try url(provider, root: root)
        let parent = file.deletingLastPathComponent()
        try ensurePrivateDirectory(root)
        try ensurePrivateDirectory(parent)
        let lockFD = open(file.path + ".lock", O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard lockFD >= 0 else { throw ProviderFetchError.unavailable }
        defer { close(lockFD) }
        guard flock(lockFD, LOCK_EX | LOCK_NB) == 0 else { throw ProviderFetchError.unavailable }
        defer { flock(lockFD, LOCK_UN) }
        var row: [String: Any] = [:]
        if let existingData = try readRegularJSON(file) {
            guard let existing = try JSONSerialization.jsonObject(with: existingData) as? [String: Any],
                  let rows = existing["providers"] as? [[String: Any]], rows.count == 1,
                  let existingRow = rows.first, existingRow["id"] as? String == provider else {
                throw ProviderFetchError.invalidResponse
            }
            row = existingRow
        }
        let storeInKeychain = usesKeychainSecrets(root: root)
        if storeInKeychain {
            let keyStore = secretKeychain(provider, field: "apiKey")
            let cookieStore = secretKeychain(provider, field: "cookieHeader")
            if settings.apiKey.isEmpty { try keyStore.delete() } else { try keyStore.save(settings.apiKey) }
            if settings.cookieHeader.isEmpty { try cookieStore.delete() } else { try cookieStore.save(settings.cookieHeader) }
        }
        row["id"] = provider; row["enabled"] = true; row["source"] = settings.source
        row["cookieSource"] = settings.automaticCookies ? "auto" : settings.cookieHeader.isEmpty ? "off" : "manual"
        let diskAPIKey = storeInKeychain ? "" : settings.apiKey
        let diskCookie = storeInKeychain ? "" : settings.cookieHeader
        for (key, value) in [("apiKey", diskAPIKey), ("cookieHeader", diskCookie), ("region", settings.region),
                             ("enterpriseHost", settings.enterpriseHost), ("workspaceID", settings.workspaceID)] {
            row[key] = value.isEmpty ? nil : value
        }
        let data = try JSONSerialization.data(withJSONObject: ["version": 1, "providers": [row]], options: [.prettyPrinted, .sortedKeys])
        guard data.count <= 262_144 else { throw ProviderFetchError.invalidResponse }
        try writePrivateAtomic(data, to: file)
    }
    public static func delete(_ provider: String, root: URL = directory) throws {
        let file = try url(provider, root: root)
        if usesKeychainSecrets(root: root) {
            try secretKeychain(provider, field: "apiKey").delete()
            try secretKeychain(provider, field: "cookieHeader").delete()
        }
        let parent = file.deletingLastPathComponent()
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        let lockPath = file.path + ".lock"
        if FileManager.default.fileExists(atPath: lockPath) { try? FileManager.default.removeItem(atPath: lockPath) }
        if (try? FileManager.default.contentsOfDirectory(atPath: parent.path))?.isEmpty == true {
            try? FileManager.default.removeItem(at: parent)
        }
    }
    public static func ensure(_ provider: String) throws -> URL {
        let file = try url(provider)
        if !FileManager.default.fileExists(atPath: file.path) { try save(.init(), provider: provider) }
        _ = try load(provider)
        return file
    }
    /// A crash in the middle of a run leaves its file with the secrets behind. No run takes ten minutes.
    private static func removeLeftovers(in directory: URL, now: Date = .now) {
        for url in (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            where url.lastPathComponent.hasPrefix(".runtime-") {
            guard let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  now.timeIntervalSince(modified) > 600 else { continue }
            try? FileManager.default.removeItem(at: url)
        }
    }
    /// Materializes Keychain-backed secrets into a private 0600 file only for the duration of one engine run.
    static func withRuntimeConfig<T>(_ provider: String, root: URL = directory, _ body: (URL) throws -> T) throws -> T {
        let file = try url(provider, root: root)
        if !FileManager.default.fileExists(atPath: file.path) { try save(.init(), provider: provider, root: root) }
        let settings = try load(provider, root: root)
        guard usesKeychainSecrets(root: root), !settings.apiKey.isEmpty || !settings.cookieHeader.isEmpty else {
            return try body(file)
        }
        var row: [String: Any] = [:]
        if let existingData = try readRegularJSON(file),
           let existing = try JSONSerialization.jsonObject(with: existingData) as? [String: Any],
           let existingRow = (existing["providers"] as? [[String: Any]])?.first {
            row = existingRow
        }
        row["id"] = provider; row["enabled"] = true; row["source"] = settings.source
        row["cookieSource"] = settings.automaticCookies ? "auto" : settings.cookieHeader.isEmpty ? "off" : "manual"
        for (key, value) in [("apiKey", settings.apiKey), ("cookieHeader", settings.cookieHeader), ("region", settings.region),
                             ("enterpriseHost", settings.enterpriseHost), ("workspaceID", settings.workspaceID)] {
            row[key] = value.isEmpty ? nil : value
        }
        let data = try JSONSerialization.data(withJSONObject: ["version": 1, "providers": [row]], options: [.sortedKeys])
        guard data.count <= 262_144 else { throw ProviderFetchError.invalidResponse }
        let parent = file.deletingLastPathComponent()
        try ensurePrivateDirectory(parent)
        removeLeftovers(in: parent)
        let runtimeFile = parent.appendingPathComponent(".runtime-\(UUID().uuidString).json")
        let fd = open(runtimeFile.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw ProviderFetchError.unavailable }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer {
            if let zeros = try? FileHandle(forWritingTo: runtimeFile) {
                try? zeros.write(contentsOf: Data(repeating: 0, count: data.count))
                try? zeros.close()
            }
            try? FileManager.default.removeItem(at: runtimeFile)
        }
        try handle.write(contentsOf: data)
        try handle.close()
        return try body(runtimeFile)
    }
}
