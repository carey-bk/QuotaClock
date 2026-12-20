import Foundation
import Darwin

public struct CodexAccountData: Sendable {
    public let rateLimits: Data
    public let usage: Data?
}

/// Uses Codex's own account/rateLimits/read RPC, so QuotaClock never opens Codex auth.json.
public struct CodexAppServerTransport: Sendable {
    public init() {}
    /// Account RPCs do not need plugins. Cold app-server startup otherwise syncs
    /// the curated repository, downloading it again for each disposable home.
    /// Keep this process-local: the user's Codex plugin settings stay untouched.
    /// A disposable home also needs no copy of the 56 files of Codex's own skills. In the user's home they must stay.
    static func accountArguments(isolated: Bool) -> [String] {
        var arguments = ["-c", "features.plugins=false"]
        if isolated { arguments += ["-c", "cli_auth_credentials_store=\"file\"", "-c", "skills.bundled.enabled=false"] }
        return arguments + ["app-server"]
    }
    /// Resolve the launcher shipped by current ChatGPT/Codex builds before
    /// standalone installs. App bundles change layout across updates, so keep
    /// both the current codex-cli/bin path and the older Resources/codex path.
    static func executableCandidates(applications: [URL], home: URL) -> [String] {
        let bundled = applications.flatMap { app in
            [app.appendingPathComponent("Contents/Resources/codex-cli/bin/codex").path,
             app.appendingPathComponent("Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex").path,
             app.appendingPathComponent("Contents/Resources/codex").path]
        }
        return bundled + ["/usr/local/bin/codex", "/opt/homebrew/bin/codex",
                          home.appendingPathComponent(".local/bin/codex").path]
    }
    static func resolveExecutable(applications: [URL], home: URL) -> String? {
        executableCandidates(applications: applications, home: home)
            .first(where: { isSafeExecutable(atPath: $0) })
    }
    private static func isSafeExecutable(atPath path: String) -> Bool {
        guard FileManager.default.isExecutableFile(atPath: path) else { return false }
        var st = stat()
        guard stat(path, &st) == 0, st.st_mode & S_IFMT == S_IFREG else { return false }
        // Reject world-writable binaries; for user-owned standalone installs also reject group-writable.
        if st.st_mode & 0o002 != 0 { return false }
        if st.st_uid != 0 && st.st_uid != getuid() { return false }
        return true
    }
    public func readRateLimits() async throws -> Data { try await readAccountData().rateLimits }
    public func readAccountData() async throws -> CodexAccountData {
        let cancellation = ProcessCancellation()
        return try await withTaskCancellationHandler {
            let result = try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .utility).async {
                    do { continuation.resume(returning: try Self.readSynchronous(cancellation: cancellation)) }
                    catch { continuation.resume(throwing: error) }
                }
            }
            try Task.checkCancellation()
            return result
        } onCancel: {
            cancellation.cancel()
        }
    }
    private static func readSynchronous(cancellation: ProcessCancellation) throws -> CodexAccountData {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let apps = [URL(fileURLWithPath: "/Applications/ChatGPT.app"),
                    URL(fileURLWithPath: "/Applications/Codex.app"),
                    home.appendingPathComponent("Applications/ChatGPT.app"),
                    home.appendingPathComponent("Applications/Codex.app")]
        guard let executable = resolveExecutable(applications: apps, home: home) else { throw ProviderFetchError.unavailable }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = accountArguments(isolated: false)
        let inherited = ProcessInfo.processInfo.environment
        let allowed = ["HOME", "CODEX_HOME", "PATH", "LANG", "LC_ALL", "TMPDIR", "HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "NO_PROXY",
                       "http_proxy", "https_proxy", "all_proxy", "no_proxy", "SSL_CERT_FILE", "SSL_CERT_DIR"]
        process.environment = inherited.filter { allowed.contains($0.key) }
        let input = Pipe(), output = Pipe()
        process.standardInput = input; process.standardOutput = output
        process.standardError = FileHandle.nullDevice // Never retain or deadlock on diagnostic output.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        do { try process.run() } catch { throw ProviderFetchError.unavailable }
        guard cancellation.register(process) else { throw CancellationError() }
        let timeout = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        timeout.schedule(deadline: .now() + 20)
        timeout.setEventHandler { if process.isRunning { process.terminate() } }
        timeout.resume()
        defer {
            timeout.cancel()
            try? input.fileHandleForWriting.close()
            if process.isRunning { process.terminate() }
            let until = Date().addingTimeInterval(1)
            while process.isRunning && Date() < until { Thread.sleep(forTimeInterval: 0.01) }
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
            try? output.fileHandleForReading.close()
        }
        let requests: [[String: Any]] = [
            ["id": 1, "method": "initialize", "params": ["clientInfo": ["name": "QuotaClock", "title": "QuotaClock", "version": "0.10.0"], "capabilities": [:]]],
            ["method": "initialized", "params": [:]],
            ["id": 2, "method": "account/rateLimits/read"]
        ]
        func send(_ request: [String: Any]) throws {
            let data = try JSONSerialization.data(withJSONObject: request)
            do { try input.fileHandleForWriting.write(contentsOf: data + Data([0x0A])) }
            catch { throw ProviderFetchError.unavailable }
        }
        for request in requests { try send(request) }
        var rateLimits: Data?
        var pending = Data()
        while true {
            guard let end = pending.firstIndex(of: 0x0A) else {
                guard pending.count <= 262_144 else { throw ProviderFetchError.invalidResponse }
                let more = output.fileHandleForReading.availableData
                if more.isEmpty {
                    if let rateLimits { return CodexAccountData(rateLimits: rateLimits, usage: nil) }
                    throw cancellation.isCancelled ? CancellationError() : ProviderFetchError.timeout
                }
                pending.append(more)
                continue
            }
            let line = Data(pending[..<end])
            pending.removeSubrange(...end)
            guard let json = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  let id = json["id"] as? Int, id == 2 || id == 3 else { continue }
            if id == 3 {
                guard let rateLimits else { continue }
                return CodexAccountData(rateLimits: rateLimits, usage: json["error"] == nil ? line : nil)
            }
            if let error = json["error"] as? [String: Any] {
                let message = (error["message"] as? String ?? "").lowercased()
                if message.contains("authentication") || message.contains("auth") { throw ProviderFetchError.authenticationRequired }
                throw ProviderFetchError.unavailable
            }
            rateLimits = line
            try send(["id": 3, "method": "account/usage/read"])
            // Usage is optional. Do not delay a valid quota for a long-running
            // or unsupported usage RPC.
            timeout.schedule(deadline: .now() + 5)
        }
    }
}

final class ProcessCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false
    /// Off when the one who runs the process ends it, after letting it finish what must not be cut off.
    private let endsProcess: Bool
    init(endsProcess: Bool = true) { self.endsProcess = endsProcess }
    var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelled
    }
    func register(_ process: Process) -> Bool {
        lock.lock(); defer { lock.unlock() }
        if cancelled {
            if process.isRunning { process.terminate() }
            return false
        }
        self.process = process
        return true
    }
    func cancel() {
        lock.lock(); defer { lock.unlock() }
        cancelled = true
        if endsProcess, let process, process.isRunning { process.terminate() }
    }
}
