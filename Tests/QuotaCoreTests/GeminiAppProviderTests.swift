import Foundation
import XCTest
@testable import QuotaCore

final class GeminiAppProviderTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_797_800_000)
    /// Answers each request with the next reply and notes what was asked.
    private final class Replies: ProviderHTTPClient, @unchecked Sendable {
        private let lock = NSLock()
        private var replies: [(Int, String, [String: String])]
        private(set) var requests: [URLRequest] = []
        init(_ replies: [(Int, String, [String: String])]) { self.replies = replies }
        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            let reply = lock.withLock { requests.append(request); return replies.removeFirst() }
            return (Data(reply.1.utf8), HTTPURLResponse(url: request.url!, statusCode: reply.0, httpVersion: nil, headerFields: reply.2)!)
        }
    }
    private static let signedIn: [HTTPCookie] = [
        HTTPCookie(properties: [.domain: ".google.com", .path: "/", .name: "__Secure-1PSID", .value: "a", .secure: "TRUE"])!,
        HTTPCookie(properties: [.domain: ".youtube.com", .path: "/", .name: "SID", .value: "b"])!,
    ]
    private static let usage = #")]}'"# + "\n" + #"""
    [{"data":{"viewer":{"if_can_see_usage_limits":{"rpcs":{"getUsageInfo":{"subscriptionTier":"TIER1","pools":[
      {"poolType":"GXU_FIVE_HOURLY","percentageUsed":0.125,"gxu":{"windowRefreshesAt":"2026-12-21T06:43:09Z"}},
      {"poolType":"GXU_WEEKLY","percentageUsed":0.4,"gxu":{"windowRefreshesAt":"2026-12-27T03:28:43Z"}}]}}}}}}]
    """#
    private static let denied = #"[{"data":{"viewer":{"if_can_see_usage_limits":null}},"errors":[{"path":["viewer","if_can_see_usage_limits"],"extensions":{"status":{"code":7}}}]}]"#

    private func provider(_ client: Replies, cookies: [HTTPCookie] = signedIn) -> GeminiAppProvider {
        GeminiAppProvider(cookies: { cookies }, account: { .init(key: "k", label: "c***y@gmail.com") }, client: client)
    }

    func testReadsBothWindowsWithTheSignInCookiesOnly() async throws {
        let client = Replies([(200, Self.usage, [:])])
        let product = try await provider(client).fetchProduct(at: now)
        XCTAssertEqual(product.meters.map(\.id), ["five-hour", "weekly"])
        XCTAssertEqual(product.meters.map(\.value), [87.5, 60])
        XCTAssertEqual(product.meters.map(\.windowDuration), [5 * 3600, 168 * 3600])
        XCTAssertEqual(product.meters[1].resetAt, ISO8601DateFormatter().date(from: "2026-12-27T03:28:43Z"))
        XCTAssertEqual(product.defaultMeterID, "weekly")
        XCTAssertEqual(product.planName, "Pro")
        XCTAssertEqual(product.accountKey, "k")
        XCTAssertEqual(product.accountLabel, "c***y@gmail.com")
        let request = try XCTUnwrap(client.requests.first)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cookie"), "__Secure-1PSID=a")
        let query = try XCTUnwrap(request.url?.query)
        XCTAssertTrue(query.hasPrefix("query_signature=2%2F5lDNmBrHIZkSoin7wYb4bP%2FSTTnKMgWgTsrorauoKeg%3D&variables=%7B"))
        XCTAssertEqual(request.url?.path, "/_/BardChatUi/graphql/schemas/GEMINI_WEB_GRAPHQL/executeQuery")
    }

    func testAnAccountThatMayNotSeeLimitsHandsOverToTheNext() async throws {
        let client = Replies([(200, Self.denied, [:]), (200, Self.usage, [:])])
        _ = try await provider(client).fetchProduct(at: now)
        XCTAssertEqual(client.requests.map { $0.url!.path.hasPrefix("/u/1/") }, [false, true])
    }

    func testNoSignInAsksForOne() async {
        let client = Replies([])
        await assertFails(provider(client, cookies: []), with: .authenticationRequired)
        XCTAssertTrue(client.requests.isEmpty)
        await assertFails(provider(Replies([(302, "", ["Location": "https://accounts.google.com/ServiceLogin"])])), with: .authenticationRequired)
        await assertFails(provider(Replies([(200, "<html>", [:])])), with: .authenticationRequired)
        await assertFails(provider(Replies(Array(repeating: (200, Self.denied, [:]), count: 4))), with: .authenticationRequired)
        await assertFails(provider(Replies([(302, "", ["Location": "https://www.google.com/sorry/index"])])), with: .unavailable)
        await assertFails(provider(Replies([(429, "", [:])])), with: .rateLimited)
        await assertFails(provider(Replies([(200, #"[{"data":{"viewer":{"rpcs":{}}}}]"#, [:])])), with: .invalidResponse)
    }

    private func assertFails(_ provider: GeminiAppProvider, with expected: ProviderFetchError, line: UInt = #line) async {
        do { _ = try await provider.fetchProduct(at: now); XCTFail("read without error", line: line) }
        catch let error as ProviderFetchError { XCTAssertEqual(error, expected, line: line) }
        catch { XCTFail("\(error)", line: line) }
    }
}
