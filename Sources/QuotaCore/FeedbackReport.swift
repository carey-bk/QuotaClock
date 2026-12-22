import Foundation

/// What goes along with feedback: the state of the app, its own log and its crash reports, without anything about the person.
public struct FeedbackReport: Equatable, Sendable {
    public struct File: Equatable, Sendable {
        public let name: String, text: String
        public init(name: String, text: String) { self.name = name; self.text = text }
    }
    public let files: [File]
    public init(files: [File]) { self.files = files.filter { !$0.text.isEmpty } }

    // MARK: Leaving out who it is about

    /// Takes names, addresses, keys and paths out of a text before anyone sees it.
    public struct Scrubber: Sendable {
        /// What stands for a person here: the account and computer names, and what sources are called.
        private let names: [String], home: String
        public init(names: [String], home: String = NSHomeDirectory()) {
            // The longest first, so that no part of one is left standing. Very short ones would hit half of every log.
            self.names = Set(names.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }).filter { $0.count >= 3 }.sorted { $0.count > $1.count }
            self.home = home
        }
        private static let patterns: [(String, String)] = [
            (#"[A-Za-z0-9._%+*-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#, "<email>"),
            (#"(?i)\bbearer\s+\S+"#, "Bearer <key>"),
            (#"\beyJ[A-Za-z0-9_-]{8,}(?:\.[A-Za-z0-9_-]+)*"#, "<key>"),
            (#"\b(?:sk|pk|rk|ghp|gho|xox[a-z]|AIza)[-_]?[A-Za-z0-9_-]{12,}"#, "<key>"),
            // What follows a question mark in an address may be a key as well.
            (#"(https?://[^\s?"',)]+)\?[^\s"',)]+"#, "$1?…"),
            (#"/Users/[^/\s"':,)]+"#, "~"),
            // Long and mixed is a key. Names of functions in a crash report are long too, but begin with a dollar sign or have no digits.
            (#"(?<![\w$])(?=[\w-]*\d)(?=[\w-]*[a-z])(?=[\w-]*[A-Z])[\w-]{40,}"#, "<key>"),
            (#"\b[0-9a-f]{32,}\b"#, "<key>"),
        ]
        private static let id = #"\b[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\b"#
        /// A crash report names the Mac by several numbers. Those of the program's parts stay, as nothing could be looked up without them.
        public func crash(_ text: String) -> String {
            clean(text.replacingOccurrences(of: #""(crashReporterKey|bootSessionUUID|sleepWakeUUID|deviceIdentifierForVendor|incident|incident_id)"\s*:\s*"[^"]*""#, with: #""$1":"""#, options: .regularExpression))
        }
        public func callAsFunction(_ text: String) -> String { clean(text).replacingOccurrences(of: Self.id, with: "<id>", options: .regularExpression) }
        private func clean(_ text: String) -> String {
            var text = home.count > 1 ? text.replacingOccurrences(of: home, with: "~") : text
            for (pattern, new) in Self.patterns { text = text.replacingOccurrences(of: pattern, with: new, options: .regularExpression) }
            for name in names {
                text = text.replacingOccurrences(of: #"(?<![\p{L}\p{N}])"# + NSRegularExpression.escapedPattern(for: name) + #"(?![\p{L}\p{N}])"#, with: "<name>", options: [.regularExpression, .caseInsensitive])
            }
            return text
        }
    }

    // MARK: Log

    /// The lines of a log worth reading: those of the app, its widgets and its screen saver, without the ones that only say that figures were passed on.
    public static func log(_ text: String, most: Int = 400) -> String {
        let lines = text.split(separator: "\n").filter { line in
            line.contains("[com.quotaclock:") && !line.contains(" xctest[") && !line.contains("Published revision=") && !line.contains("ead revision=")
        }
        return lines.suffix(most).joined(separator: "\n")
    }

    // MARK: Issue

    /// A new issue on GitHub with everything filled in. Addresses that are too long are refused, so a long text is cut.
    public static func issue(repository: URL, title: String, body: String) -> URL {
        var parts = URLComponents(url: repository.appendingPathComponent("issues/new"), resolvingAgainstBaseURL: false)!, body = body
        func fill() { parts.queryItems = [URLQueryItem(name: "title", value: title), URLQueryItem(name: "body", value: body)] }
        fill()
        while (parts.percentEncodedQuery?.utf8.count ?? 0) > 7_000, body.count > 200 { body = String(body.prefix(body.count * 4 / 5)) + "\n…"; fill() }
        // A plus sign would arrive as a space.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }
    /// The first line, short enough for a heading.
    public static func title(_ text: String, else fallback: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        return line.isEmpty ? fallback : line.count > 70 ? String(line.prefix(69)) + "…" : line
    }

    // MARK: Archive

    /// Writes the files into a folder of its own and packs it. Returns the archive.
    public func pack(as name: String, in directory: URL) throws -> URL {
        let folder = directory.appendingPathComponent(name, isDirectory: true), archive = directory.appendingPathComponent(name + ".zip")
        try? FileManager.default.removeItem(at: folder); try? FileManager.default.removeItem(at: archive)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        for file in files { try Data(file.text.utf8).write(to: folder.appendingPathComponent(file.name)) }
        let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--norsrc", "--keepParent", folder.path, archive.path]
        process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
        try process.run(); process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
        return archive
    }
}
