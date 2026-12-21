import Foundation

/// The 5-hour and weekly limits of the Gemini app, as gemini.google.com/usage shows them.
///
/// Read with the Google sign-in made in QuotaClock's own sign-in window, whose cookies stay in QuotaClock's
/// private web storage. Only the masked address and a one-way key of the account enter snapshots.
public struct GeminiAppProvider: ProductAdapter {
    public static let productID = "gemini.app"
    public static let providerID = "gemini"
    public var descriptor: ProductDescriptor { ProviderCatalog.product(Self.productID) }
    /// The usage page itself is read rarely by people; a few minutes keep it current without drawing attention.
    public var minimumRefreshInterval: TimeInterval { 180 }
    public var loginStamp: String? { stamp() }

    /// The account signed in in QuotaClock's window, as it was noted at sign-in.
    public struct Account: Sendable, Equatable {
        public var key: String?, label: String?
        public init(key: String?, label: String?) { self.key = key; self.label = label }
    }
    private let cookies: @Sendable () async -> [HTTPCookie]
    private let account: @Sendable () -> Account?
    private let stamp: @Sendable () -> String?
    private let client: any ProviderHTTPClient
    public init(cookies: @escaping @Sendable () async -> [HTTPCookie], account: @escaping @Sendable () -> Account?,
                stamp: @escaping @Sendable () -> String? = { nil }, client: any ProviderHTTPClient = LiveProviderHTTPClient()) {
        self.cookies = cookies; self.account = account; self.stamp = stamp; self.client = client
    }

    static let host = "gemini.google.com"
    /// UsagePageQuery of the usage page's public bundle, as the CodexBar engine's gemini-web plugin sends it.
    static let signature = "2/5lDNmBrHIZkSoin7wYb4bP/STTnKMgWgTsrorauoKeg="
    static let variables = #"{"g1Request":{"entrypoints":["GEMINI_USAGE_SETTINGS_UPGRADE_BANNER"]},"workspaceRequest":{"recommendationsForSurfaceRequests":[]},"includeUsageLimits":true}"#
    public static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"

    static func url(prefix: String) -> URL {
        // As encodeURIComponent does: `+`, `/` and `=` of the signature are encoded too.
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
        func encoded(_ value: String) -> String { value.addingPercentEncoding(withAllowedCharacters: allowed)! }
        return URL(string: "https://\(host)\(prefix)/_/BardChatUi/graphql/schemas/GEMINI_WEB_GRAPHQL/executeQuery"
            + "?query_signature=\(encoded(signature))&variables=\(encoded(variables))")!
    }

    public func fetchProduct(at date: Date) async throws -> ProductQuota {
        let jar = await cookies()
        guard jar.contains(where: { $0.domain.hasSuffix("google.com") && Self.signedInNames.contains($0.name) }) else {
            throw ProviderFetchError.authenticationRequired
        }
        // A Google sign-in can hold several accounts. The first one that may see usage limits counts.
        for prefix in ["", "/u/1", "/u/2", "/u/3"] {
            let url = Self.url(prefix: prefix)
            var request = URLRequest(url: url, timeoutInterval: 20)
            request.httpShouldHandleCookies = false
            for (field, value) in HTTPCookie.requestHeaderFields(with: jar.filter { Self.matches($0, url) }) { request.setValue(value, forHTTPHeaderField: field) }
            request.setValue("https://\(Self.host)/usage", forHTTPHeaderField: "Referer")
            request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
            let (data, response) = try await client.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ProviderFetchError.invalidResponse }
            switch try Self.outcome(data, response: http) {
            case .usage(let usage):
                var product = try Self.product(usage, at: date)
                if let account = account() { product.accountKey = account.key; product.accountLabel = account.label }
                return try product.validated()
            case .notThisAccount: continue
            case .signedOut: throw ProviderFetchError.authenticationRequired
            }
        }
        throw ProviderFetchError.authenticationRequired
    }

    /// Cookies that show a Google sign-in.
    public static let signedInNames: Set<String> = ["__Secure-1PSID", "__Secure-3PSID", "SID"]
    static func matches(_ cookie: HTTPCookie, _ url: URL) -> Bool {
        guard let host = url.host, cookie.expiresDate.map({ $0 > Date() }) ?? true else { return false }
        let domain = cookie.domain.hasPrefix(".") ? String(cookie.domain.dropFirst()) : cookie.domain
        guard host == domain || host.hasSuffix("." + domain) else { return false }
        return url.path.hasPrefix(cookie.path) && (cookie.isSecure || url.scheme == "https")
    }

    enum Outcome { case usage([String: Any]), notThisAccount, signedOut }
    static func outcome(_ data: Data, response: HTTPURLResponse) throws -> Outcome {
        let location = response.value(forHTTPHeaderField: "Location") ?? ""
        if (300..<400).contains(response.statusCode) {
            if location.range(of: #"^https://(www\.)?google\.com/sorry"#, options: [.regularExpression, .caseInsensitive]) != nil { throw ProviderFetchError.unavailable }
            return .signedOut
        }
        switch response.statusCode {
        case 401, 403: return .signedOut
        case 429: throw ProviderFetchError.rateLimited
        case 500...: throw ProviderFetchError.unavailable
        case 200: break
        default: throw ProviderFetchError.unavailable
        }
        guard var text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) else { throw ProviderFetchError.invalidResponse }
        if text.hasPrefix("<") { return .signedOut }
        if text.hasPrefix(")]}'") { text = String(text.dropFirst(4)) }
        guard let results = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [Any] else { throw ProviderFetchError.invalidResponse }
        let entries = results.compactMap { $0 as? [String: Any] }.filter { ($0["data"] as? [String: Any])?.keys.contains("viewer") == true }
        guard !entries.isEmpty else { throw ProviderFetchError.invalidResponse }
        // Later deferred chunks can carry the usage, so look for it before choosing an entry.
        func usage(_ entry: [String: Any]) -> Any? {
            guard let viewer = (entry["data"] as? [String: Any])?["viewer"] as? [String: Any] else { return nil }
            if let limits = viewer["if_can_see_usage_limits"] as? [String: Any], let value = (limits["rpcs"] as? [String: Any])?["getUsageInfo"] { return value }
            return (viewer["rpcs"] as? [String: Any])?["getUsageInfo"]
        }
        if let found = entries.lazy.compactMap({ usage($0) as? [String: Any] }).first { return .usage(found) }
        // A null viewer, or a usage the account may not see (status 7 or 16), means another account of the sign-in may.
        let denied = entries.contains { entry in
            let errors = (entry["errors"] as? [[String: Any]]) ?? []
            return errors.contains { error in
                let code = ((error["extensions"] as? [String: Any])?["status"] as? [String: Any])?["code"] as? Int
                return code == 7 || code == 16
            }
        }
        let nullViewer = entries.contains { ($0["data"] as? [String: Any])?["viewer"] is NSNull }
        if denied || nullViewer { return .notThisAccount }
        throw ProviderFetchError.invalidResponse
    }

    static func product(_ usage: [String: Any], at date: Date) throws -> ProductQuota {
        guard let pools = usage["pools"] as? [[String: Any]] else { throw ProviderFetchError.invalidResponse }
        func meter(_ type: String, id: String, name: String, hours: Double) throws -> Meter? {
            guard let pool = pools.first(where: { $0["poolType"] as? String == type }),
                  let used = pool["percentageUsed"] as? NSNumber, CFGetTypeID(used) != CFBooleanGetTypeID(),
                  used.doubleValue.isFinite, used.doubleValue >= 0 else { return nil }
            let remaining = max(0, 100 - min(100, used.doubleValue * 100))
            let reset = ((pool["gxu"] as? [String: Any])?["windowRefreshesAt"] as? String).flatMap { try? MeterJSON.date($0) } ?? nil
            return Meter(id: id, displayName: name, kind: .percentageQuota, value: Decimal(remaining.rounded(toPlaces: 2)), resetAt: reset,
                         windowDuration: hours * 3600, updatedAt: date, reliability: .communityVerified)
        }
        let meters = try [meter("GXU_FIVE_HOURLY", id: "five-hour", name: "5 Hour", hours: 5),
                          meter("GXU_WEEKLY", id: "weekly", name: "Weekly", hours: 168)].compactMap { $0 }
        guard !meters.isEmpty else { throw ProviderFetchError.unavailable }
        let plan: String? = usage["subscriptionTier"] as? String == "TIER1" ? "Pro" : nil
        return ProductQuota(id: productID, providerID: providerID, displayName: "Gemini App", meters: meters, at: date,
                            defaultMeterID: meters.contains { $0.id == "weekly" } ? "weekly" : meters.first?.id, planName: plan)
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double { let scale = pow(10, Double(places)); return (self * scale).rounded() / scale }
}
