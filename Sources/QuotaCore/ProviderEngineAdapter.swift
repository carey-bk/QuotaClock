import Foundation
import Darwin

public protocol ProviderEngineTransport: Sendable {
    func usage(provider: String) async throws -> Data
    func cost(provider: String, days: Int) async throws -> Data?
}
public extension ProviderEngineTransport {
    func cost(provider: String, days: Int) async throws -> Data? { nil }
}

public struct ProviderEngineAdapter: ProductAdapter {
    public let definition: ProviderEngineDefinition
    public var descriptor: ProductDescriptor { definition.descriptor }
    public var minimumRefreshInterval: TimeInterval { 300 }
    private let transport: any ProviderEngineTransport
    public init(definition: ProviderEngineDefinition, transport: any ProviderEngineTransport = BundledProviderEngine()) {
        self.definition = definition; self.transport = transport
    }
    public func fetchProduct(at date: Date) async throws -> ProductQuota {
        try Self.parse(await transport.usage(provider: definition.id), definition: definition, at: date)
    }
    public static func parse(_ data: Data, definition: ProviderEngineDefinition, at date: Date) throws -> ProductQuota {
        try parse(data, engineID: definition.id, productID: definition.productID, providerID: definition.providerID,
                  displayName: definition.name, at: date)
    }
    /// Native providers backed by the engine publish under their own product and provider IDs.
    public static func parse(_ data: Data, engineID: String, productID: String, providerID: String,
                             displayName: String, at date: Date) throws -> ProductQuota {
        guard data.count <= 2_097_152,
              let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]], rows.count == 1,
              let row = rows.first, row["provider"] as? String == engineID else { throw ProviderFetchError.invalidResponse }
        if let error = row["error"] as? [String: Any] {
            if (error["code"] as? Int) == 4 { throw ProviderFetchError.timeout }
            throw ProviderFetchError.unavailable
        }
        let usage = row["usage"] as? [String: Any] ?? [:]
        let updated = try MeterJSON.date(usage["updatedAt"]) ?? date
        let labels = row["rateWindowLabels"] as? [String: String] ?? [:]
        var meters: [Meter] = []
        func window(_ raw: Any?, id: String, label: String) throws {
            guard let raw, !(raw is NSNull) else { return }
            guard let w = raw as? [String: Any] else { throw ProviderFetchError.invalidResponse }
            if w["isSyntheticPlaceholder"] as? Bool == true { return }
            let used = try MeterJSON.number(w["usedPercent"])
            guard used >= 0 else { throw ProviderFetchError.invalidResponse }
            let minutes = try w["windowMinutes"].flatMap { $0 is NSNull ? nil : try MeterJSON.number($0) }
            meters.append(Meter(id: id, displayName: label, kind: .percentageQuota, value: max(0, 100 - used),
                resetAt: try MeterJSON.date(w["resetsAt"]), windowDuration: minutes.map { NSDecimalNumber(decimal: $0).doubleValue * 60 },
                updatedAt: updated, reliability: .communityVerified))
        }
        for key in ["primary", "secondary", "tertiary"] { try window(usage[key], id: key, label: labels[key] ?? key.capitalized) }
        if let extras = usage["extraRateWindows"] as? [[String: Any]] {
            for extra in extras where extra["usageKnown"] as? Bool != false {
                guard let id = extra["id"] as? String, let title = extra["title"] as? String else { throw ProviderFetchError.invalidResponse }
                try window(extra["window"], id: "extra." + id, label: title)
            }
        }
        // Only typed numeric detail progress is mapped. Never parse display strings as balances or quota.
        if let sections = usage["details"] as? [[String: Any]] {
            guard sections.count <= 8 else { throw ProviderFetchError.invalidResponse }
            for (sectionIndex, section) in sections.enumerated() {
                let rows = section["rows"] as? [[String: Any]] ?? []
                guard rows.count <= 24 else { throw ProviderFetchError.invalidResponse }
                for (index, detail) in rows.enumerated() {
                    guard let progress = detail["progress"] as? [String: Any],
                          let label = detail["label"] as? String, !label.isEmpty, label.count <= 120 else { continue }
                    let used = try MeterJSON.number(progress["used"]), total = try MeterJSON.number(progress["total"])
                    guard used >= 0, total > 0 else { throw ProviderFetchError.invalidResponse }
                    meters.append(Meter(id: "detail.\(sectionIndex).\(index)", displayName: label, kind: .percentageQuota,
                        value: max(0, (total - used) / total * 100), updatedAt: updated, reliability: .communityVerified))
                }
            }
        }
        if let cost = usage["providerCost"] as? [String: Any], let currency = cost["currencyCode"] as? String {
            let costDate = try MeterJSON.date(cost["updatedAt"]) ?? updated
            if let balance = cost["balance"], !(balance is NSNull) {
                meters.append(Meter(id: "balance", displayName: "Balance", kind: .balance, value: try MeterJSON.number(balance), currency: currency, updatedAt: costDate, reliability: .communityVerified))
            }
            if let used = cost["used"], !(used is NSNull) {
                meters.append(Meter(id: "spend", displayName: "Spent", kind: .spend, value: try MeterJSON.number(used), currency: currency,
                    resetAt: try MeterJSON.date(cost["resetsAt"]), updatedAt: costDate, reliability: .communityVerified))
            }
        }
        if let credits = row["credits"] as? [String: Any], credits["balanceReadSucceeded"] as? Bool != false,
           let remaining = credits["remaining"], !(remaining is NSNull) {
            meters.append(Meter(id: "credits", displayName: "Credits", kind: .credits, value: try MeterJSON.number(remaining),
                updatedAt: try MeterJSON.date(credits["updatedAt"]) ?? updated, reliability: .communityVerified))
        }
        guard !meters.isEmpty, Set(meters.map(\.id)).count == meters.count else { throw ProviderFetchError.invalidResponse }
        let identity = usage["identity"] as? [String: Any]
        var product = ProductQuota(id: productID, providerID: providerID, displayName: displayName,
            meters: meters, at: updated, planName: identity?["loginMethod"] as? String ?? usage["loginMethod"] as? String)
        if let reset = row["resetCredits"] as? [String: Any], let raw = reset["available"] {
            let value = try MeterJSON.number(raw)
            guard let count = Int(exactly: NSDecimalNumber(decimal: value).doubleValue), count >= 0 else { throw ProviderFetchError.invalidResponse }
            product.bankResetCount = count
            product.bankResetExpiresAt = (try? MeterJSON.date(reset["nextExpiresAt"])) ?? nil
            if let dates = reset["expirations"] as? [Any], dates.count <= UnusedResets.most {
                product.resetCards = dates.compactMap { raw in
                    do { return ResetCard(expiresAt: try MeterJSON.date(raw)) } catch { return nil }
                }
            }
        }
        let email = identity?["accountEmail"] as? String ?? usage["accountEmail"] as? String
        product.accountLabel = AccountLabel.masked(email)
        // Keeps the readings of each signed-in account apart. Only a one-way key of the address is kept.
        if product.accountLabel != nil { product.accountKey = LoginKey.make(providerID, email) }
        // Full account emails, diagnostics, cookies, reset IDs and raw detail strings never enter the display snapshot.
        return try product.validated()
    }
}

private actor ProviderEngineGate {
    static let shared = ProviderEngineGate()
    private var running = 0
    private var waiters: [(id: UUID, continuation: CheckedContinuation<Void, Error>)] = []
    func acquire() async throws {
        try Task.checkCancellation()
        if running < 2 {
            running += 1
            return
        }
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                } else if running < 2 {
                    running += 1
                    continuation.resume()
                } else {
                    waiters.append((id, continuation))
                }
            }
        } onCancel: {
            Task { await self.cancelWaiter(id) }
        }
    }
    private func cancelWaiter(_ id: UUID) {
        if let index = waiters.firstIndex(where: { $0.id == id }) {
            let waiter = waiters.remove(at: index)
            waiter.continuation.resume(throwing: CancellationError())
        }
    }
    func release() {
        while !waiters.isEmpty {
            let waiter = waiters.removeFirst()
            waiter.continuation.resume()
            return
        }
        running = max(0, running - 1)
    }
}

public struct BundledProviderEngine: ProviderEngineTransport, ClaudeUsageTransport {
    public init() {}
    public func usage(provider: String) async throws -> Data {
        guard ProviderEngineCatalog.all.contains(where: { $0.id == provider }) else { throw ProviderFetchError.invalidResponse }
        try await ProviderEngineGate.shared.acquire()
        do {
            let cancellation = ProcessCancellation()
            let result = try await withTaskCancellationHandler(operation: {
                try await withCheckedThrowingContinuation { continuation in
                    DispatchQueue.global(qos: .utility).async {
                        do {
                            let data = try ProviderEngineConfiguration.withRuntimeConfig(provider) { config in
                                try Self.run(arguments: Self.arguments(provider: provider), config: config, cancellation: cancellation,
                                             extraEnvironment: Self.environment(provider: provider))
                            }
                            continuation.resume(returning: data)
                        } catch { continuation.resume(throwing: error) }
                    }
                }
            }, onCancel: { cancellation.cancel() })
            await ProviderEngineGate.shared.release()
            return result
        } catch { await ProviderEngineGate.shared.release(); throw error }
    }
    public func cost(provider: String, days: Int = 14) async throws -> Data? {
        guard ProviderEngineCatalog.all.contains(where: { $0.id == provider }) else { throw ProviderFetchError.invalidResponse }
        try await ProviderEngineGate.shared.acquire()
        do {
            let cancellation = ProcessCancellation()
            let boundedDays = max(1, min(365, days))
            let args = ["cost", "--provider", provider, "--format", "json", "--days", String(boundedDays)]
            let result = try await withTaskCancellationHandler(operation: {
                try await withCheckedThrowingContinuation { continuation in
                    DispatchQueue.global(qos: .utility).async {
                        do {
                            let data = try ProviderEngineConfiguration.withRuntimeConfig(provider) { config in
                                try Self.run(arguments: args, config: config, cancellation: cancellation,
                                             timeout: 15, extraEnvironment: ["CODEXBAR_DISABLE_KEYCHAIN_ACCESS": "1"])
                            }
                            continuation.resume(returning: data)
                        } catch { continuation.resume(throwing: error) }
                    }
                }
            }, onCancel: { cancellation.cancel() })
            await ProviderEngineGate.shared.release()
            return result
        } catch { await ProviderEngineGate.shared.release(); throw error }
    }
    /// Claude through the `claude` command only, with a config of its own that names no credential.
    public func claudeUsage(environment: [String: String]) async throws -> Data {
        try await ProviderEngineGate.shared.acquire()
        do {
            let cancellation = ProcessCancellation()
            let result = try await withTaskCancellationHandler(operation: {
                try await withCheckedThrowingContinuation { continuation in
                    DispatchQueue.global(qos: .utility).async {
                        do {
                            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("quotaclock-claude-\(UUID().uuidString)")
                            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                            defer { try? FileManager.default.removeItem(at: folder) }
                            let config = folder.appendingPathComponent("config.json")
                            try Data(#"{"version":1,"providers":[{"id":"claude","enabled":true,"source":"cli"}]}"#.utf8).write(to: config)
                            // Claude Code takes a few seconds to start and show its usage.
                            continuation.resume(returning: try Self.run(arguments: Self.arguments(provider: "claude"), config: config,
                                                                         cancellation: cancellation, timeout: 60, extraEnvironment: environment))
                        } catch { continuation.resume(throwing: error) }
                    }
                }
            }, onCancel: { cancellation.cancel() })
            await ProviderEngineGate.shared.release()
            return result
        } catch { await ProviderEngineGate.shared.release(); throw error }
    }
    /// `usage` has no `--timeout` option (only `guard` does); passing it made every engine
    /// provider fail argument parsing. The watchdog in `run` bounds the process instead.
    static func arguments(provider: String) -> [String] {
        ["usage", "--provider", provider, "--format", "json"]
    }
    /// Names the Antigravity helper in the places where the engine would find it anyway. Otherwise the engine starts two
    /// login shells per read to look for it, with everything the user's shell settings load.
    static func environment(provider: String, home: String = FileManager.default.homeDirectoryForCurrentUser.path,
                            isExecutable: (String) -> Bool = FileManager.default.isExecutableFile) -> [String: String] {
        guard provider == AntigravityProvider.engineID else { return [:] }
        let places = ["/opt/homebrew/bin", "/usr/local/bin", home + "/.local/bin",
                      "/Applications/Gemini.app/Contents/Helpers", home + "/Applications/Gemini.app/Contents/Helpers"]
        return places.map { $0 + "/agy" }.first(where: isExecutable).map { ["ANTIGRAVITY_CLI_PATH": $0] } ?? [:]
    }
    static func run(provider: String, config: URL, cancellation: ProcessCancellation,
                    executableURL: URL? = nil, timeout: TimeInterval = 25) throws -> Data {
        try run(arguments: arguments(provider: provider), config: config, cancellation: cancellation,
                executableURL: executableURL, timeout: timeout)
    }
    static func run(arguments: [String], config: URL, cancellation: ProcessCancellation,
                    executableURL: URL? = nil, timeout: TimeInterval = 25,
                    extraEnvironment: [String: String] = [:]) throws -> Data {
        guard let executable = executableURL ?? Bundle.main.url(forAuxiliaryExecutable: "QuotaClockProviderEngine"),
              FileManager.default.isExecutableFile(atPath: executable.path) else { throw ProviderFetchError.unavailable }
        let output = Pipe()
        let handle = output.fileHandleForReading
        let fd = handle.fileDescriptor
        guard fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK) != -1 else { throw ProviderFetchError.unavailable }
        defer { try? handle.close() }
        let process = Process(); process.executableURL = executable
        process.arguments = arguments
        var environment = ["HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin", "NO_COLOR": "1", "CODEXBAR_CONFIG": config.path]
        for (key, value) in extraEnvironment { environment[key] = value }
        process.environment = environment
        process.standardOutput = output; process.standardError = FileHandle.nullDevice; process.standardInput = FileHandle.nullDevice
        try process.run()
        try? output.fileHandleForWriting.close()
        _ = cancellation.register(process)
        let deadline = Date().addingTimeInterval(timeout)
        var oversized = false
        var data = Data()
        var bytes = [UInt8](repeating: 0, count: 8192)
        while !cancellation.isCancelled && Date() < deadline {
            let count = Darwin.read(fd, &bytes, bytes.count)
            if count > 0 {
                guard data.count + count <= 2_097_152 else { oversized = true; break }
                data.append(contentsOf: bytes.prefix(count))
            } else if count == 0 { break }
            else if errno == EAGAIN || errno == EWOULDBLOCK {
                if !process.isRunning {
                    // Drain any remaining bytes buffered in the pipe until EOF.
                    var drained = 0
                    while drained < 2_097_152 {
                        let tail = Darwin.read(fd, &bytes, bytes.count)
                        if tail > 0 {
                            guard data.count + tail <= 2_097_152 else { oversized = true; break }
                            data.append(contentsOf: bytes.prefix(tail))
                            drained += tail
                        } else { break }
                    }
                    break
                }
                // Returns at once when there is output or the process ends, which cancelling causes as well.
                var waiting = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
                _ = poll(&waiting, 1, Int32(max(1, min(500, deadline.timeIntervalSinceNow * 1000))))
            } else if errno != EINTR { oversized = true; break }
        }
        while process.isRunning && !oversized && !cancellation.isCancelled && Date() < deadline { Thread.sleep(forTimeInterval: 0.01) }
        if process.isRunning {
            process.terminate()
            let grace = Date().addingTimeInterval(1)
            while process.isRunning && Date() < grace { Thread.sleep(forTimeInterval: 0.02) }
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
            if cancellation.isCancelled { throw CancellationError() }
            throw oversized ? ProviderFetchError.invalidResponse : ProviderFetchError.timeout
        }
        if cancellation.isCancelled { throw CancellationError() }
        if oversized { throw ProviderFetchError.invalidResponse }
        if process.terminationStatus == 4 { throw ProviderFetchError.timeout }
        // Never publish successful-looking stdout after a failed process.
        guard process.terminationReason == .exit, process.terminationStatus == 0, !data.isEmpty else { throw ProviderFetchError.unavailable }
        return data
    }
}
