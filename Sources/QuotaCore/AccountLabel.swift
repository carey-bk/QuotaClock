import Foundation

/// Shortened sign-in names for display. Full addresses never leave the account registry.
public enum AccountLabel {
    /// "person@example.com" becomes "p***n@example.com".
    public static func masked(_ email: String?) -> String? {
        guard let email = email?.trimmingCharacters(in: .whitespacesAndNewlines), email.count <= 254,
              !email.contains(where: \.isWhitespace), let at = email.lastIndex(of: "@") else { return nil }
        let name = email[..<at], domain = email[email.index(after: at)...]
        guard let first = name.first, domain.contains("."), domain.first != ".", domain.last != "." else { return nil }
        return String(first) + "***" + (name.count > 2 ? String(name.last!) : "") + "@" + domain
    }

    /// Claude Code keeps the signed-in address in its own settings. For the Desktop login it only
    /// counts when both apps report the same account.
    static func claude(desktop: Bool, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String? {
        func object(_ path: String) -> [String: Any]? {
            let url = home.appendingPathComponent(path)
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 32 * 1_048_576,
                  let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        }
        guard let account = object(".claude.json")?["oauthAccount"] as? [String: Any] else { return nil }
        if desktop {
            guard let active = object("Library/Application Support/Claude/config.json")?["lastKnownAccountUuid"] as? String,
                  active == account["accountUuid"] as? String else { return nil }
        }
        return masked(account["emailAddress"] as? String)
    }
    /// The ID of the Claude account signed in for that login: Claude Code's, or the one the Desktop app used last.
    static func claudeAccountID(desktop: Bool, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String? {
        func object(_ path: String) -> [String: Any]? {
            let url = home.appendingPathComponent(path)
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 32 * 1_048_576,
                  let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        }
        let id = desktop ? object("Library/Application Support/Claude/config.json")?["lastKnownAccountUuid"] as? String
            : (object(".claude.json")?["oauthAccount"] as? [String: Any])?["accountUuid"] as? String
        return id.flatMap { UUID(uuidString: $0) == nil ? nil : $0 }
    }
}
