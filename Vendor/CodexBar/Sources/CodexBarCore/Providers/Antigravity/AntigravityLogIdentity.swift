import Foundation

/// QuotaClock patch: the Google account an agy run used, from the one line of its log that names it.
final class AntigravityLogIdentity: @unchecked Sendable {
    private let lock = NSLock()
    private var found: String?
    var email: String? { self.lock.withLock { self.found } }

    func read(_ log: URL) {
        guard let size = try? log.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 8 * 1_048_576,
              let text = try? String(contentsOf: log, encoding: .utf8), let email = Self.email(in: text) else { return }
        self.lock.withLock { self.found = email }
    }

    static func email(in log: String) -> String? {
        guard let line = log.range(of: "applyAuthResult: email=", options: .backwards) else { return nil }
        let value = String(log[line.upperBound...].prefix { !",\n\r\t ".contains($0) })
        guard value.count <= 254, let at = value.firstIndex(of: "@"), at != value.startIndex,
              value[value.index(after: at)...].contains(".") else { return nil }
        return value
    }
}
