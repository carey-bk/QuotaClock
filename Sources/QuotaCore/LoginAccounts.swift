import Foundation
import CryptoKit

/// Several logins can stand behind a product that reads whichever one is signed in, like Claude or Antigravity.
/// Each login gets a key, so that its readings and history never join another login's. A login that is no longer
/// signed in stays as a source of its own with its last figures: it is remembered, not read.
public enum LoginKey {
    /// Short and one-way: the address or account ID it is made from never leaves the reader.
    public static func make(_ provider: String, _ identity: String?) -> String? {
        guard let value = identity?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !value.isEmpty else { return nil }
        return SHA256.hash(data: Data("quotaclock.login|\(provider)|\(value)".utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }
    /// The account a remembered login shows under. The same for the same product and login.
    public static func accountID(_ productID: String, _ key: String) -> UUID {
        var b = Array(SHA256.hash(data: Data("\(productID)|\(key)".utf8)).prefix(16))
        b[6] = (b[6] & 0x0F) | 0x50; b[8] = (b[8] & 0x3F) | 0x80
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }
    /// Product ID of a login that is not signed in.
    public static func rememberedID(_ productID: String, _ key: String) -> String { "\(productID)@\(key)" }
    /// The product and login of a remembered product's ID.
    public static func split(_ id: String) -> (product: String, key: String)? {
        guard let at = id.lastIndex(of: "@"), at != id.startIndex, id.index(after: at) != id.endIndex else { return nil }
        return (String(id[..<at]), String(id[id.index(after: at)...]))
    }
    public static func isRemembered(_ id: String) -> Bool { split(id) != nil }
}

public extension ProductQuota {
    /// A login of this Mac that is not signed in now. Its figures are the last ones read.
    var isRememberedLogin: Bool { LoginKey.isRemembered(id) && account?.signature.isEmpty == true }

    /// Keeps a login that was signed out of, as it was last read.
    func remembered(at date: Date) -> ProductQuota? {
        guard let key = accountKey, !LoginKey.isRemembered(id) else { return nil }
        var product = self
        product.id = LoginKey.rememberedID(id, key)
        product.account = AccountPresentation(id: LoginKey.accountID(id, key), signature: "", isCurrent: false)
        // Local tokens and resets belong to whoever is signed in now.
        product.usage = nil; product.resetCards = nil; product.bankResetCount = nil; product.bankResetExpiresAt = nil
        let read = health?.lastSuccess ?? metricChangedAt
        product.health = ProviderHealth(state: .stale, lastAttempt: read, lastSuccess: read, reason: "Signed in to another account", usingLastKnownGood: true)
        return product
    }
    /// A remembered login made from its history, with the windows of `self`, the login signed in now.
    func remembered(key: String, label: String?, history: QuotaHistory) -> ProductQuota? {
        var latest: Date?
        let meters = self.meters.compactMap { meter -> Meter? in
            guard let last = history.points(meter.id).last else { return nil }
            var meter = meter
            meter.value = Decimal(last.value); meter.remaining = nil; meter.resetAt = last.resetAt; meter.updatedAt = last.at
            latest = max(latest ?? last.at, last.at)
            return meter
        }
        guard let latest, !meters.isEmpty else { return nil }
        var product = self
        product.meters = meters; product.accountKey = key; product.accountLabel = label; product.metricChangedAt = latest
        product.health = ProviderHealth(state: .healthy, lastAttempt: latest, lastSuccess: latest)
        return product.remembered(at: latest)
    }
    /// A remembered login after a reset that has passed since: the window is full again, and when it ends is not known.
    func refilled(at now: Date) -> ProductQuota {
        guard isRememberedLogin else { return self }
        var product = self
        product.meters = meters.map { meter in
            guard meter.kind == .percentageQuota, let reset = meter.resetAt, reset <= now else { return meter }
            var meter = meter
            meter.value = 100; meter.remaining = nil; meter.resetAt = nil
            return meter
        }
        return product
    }
}

/// The accounts Antigravity was signed in with before QuotaClock told them apart.
enum AntigravitySignIn {
    /// When each account was signed in, as the agy-powertools plugin noted it. Used once, to sort old readings.
    static func timeline(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [(since: Date, email: String)] {
        let url = home.appendingPathComponent(".gemini/antigravity/plugin_data/agy-powertools/account-timeline.json")
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 1_048_576,
              let data = try? Data(contentsOf: url), let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return rows.compactMap { row in
            guard let email = row["email"] as? String, AccountLabel.masked(email) != nil, let since = (row["sinceMs"] as? NSNumber)?.doubleValue else { return nil }
            return (Date(timeIntervalSince1970: since / 1_000), email)
        }.sorted { $0.since < $1.since }
    }
}

extension QuotaHistory {
    /// Sorts readings by the login they came from, given when each login began. Where the reported reset jumped
    /// in the quarter of an hour before such a time, the change is moved there: the note of it can come late.
    func split(by changes: [(at: Date, key: String)]) -> [String: QuotaHistory] {
        guard let first = changes.first else { return [:] }
        var changes = changes
        for index in changes.indices.dropFirst() {
            let named = changes[index].at
            let jumps = series.values.flatMap { points in
                zip(points, points.dropFirst()).compactMap { before, after -> Date? in
                    guard after.at > named.addingTimeInterval(-900), after.at <= named.addingTimeInterval(120),
                          let a = before.resetAt, let b = after.resetAt, abs(a.timeIntervalSince(b)) > 3_600 else { return nil }
                    return after.at
                }
            }
            if let jump = jumps.min() { changes[index].at = jump }
        }
        func owner(_ date: Date) -> String { changes.last { $0.at <= date }?.key ?? first.key }
        var parts: [String: QuotaHistory] = [:]
        for (meter, points) in series {
            for point in points { parts[owner(point.at), default: QuotaHistory()].append(point, to: meter) }
        }
        return parts
    }
}
