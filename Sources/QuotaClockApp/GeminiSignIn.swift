import AppKit
import WebKit
import QuotaCore

/// The Google sign-in made in QuotaClock for the Gemini app's usage page.
///
/// Its cookies stay in a web storage of QuotaClock's own, apart from every browser and from the Gemini app.
/// Only the masked address and a one-way key of the account are kept outside it.
@MainActor final class GeminiWebSession: NSObject, ObservableObject {
    static let shared = GeminiWebSession()
    private static let storeID = UUID(uuidString: "6C2E5B7A-3F1D-4E8B-9A2C-5D7E1F0B4C93")!
    private nonisolated static let keyDefault = "gemini.app.accountKey", labelDefault = "gemini.app.accountLabel", stampDefault = "gemini.app.signedInAt"
    let store = WKWebsiteDataStore(forIdentifier: GeminiWebSession.storeID)
    @Published private(set) var label: String? = UserDefaults.standard.string(forKey: GeminiWebSession.labelDefault)
    @Published private(set) var signedIn = UserDefaults.standard.string(forKey: GeminiWebSession.stampDefault) != nil
    private var window: NSWindow?
    private var webView: WKWebView?
    private var finish: ((Bool) -> Void)?

    /// The account noted at sign-in. Read on any thread.
    nonisolated static func storedAccount() -> GeminiAppProvider.Account? {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: stampDefault) != nil else { return nil }
        return .init(key: defaults.string(forKey: keyDefault), label: defaults.string(forKey: labelDefault))
    }
    /// Changes with every sign-in, so that a source waiting for one is read again at once.
    nonisolated static func stamp() -> String? { UserDefaults.standard.string(forKey: stampDefault) }

    func cookies() async -> [HTTPCookie] { await store.httpCookieStore.allCookies() }

    func adapter() -> GeminiAppProvider {
        GeminiAppProvider(cookies: { await GeminiWebSession.shared.cookies() }, account: { GeminiWebSession.storedAccount() },
                          stamp: { GeminiWebSession.stamp() })
    }

    /// Opens the sign-in window, or brings it forward. `done` learns whether a Google account is signed in afterwards.
    func signIn(title: String, done: @escaping (Bool) -> Void) {
        if let window { window.makeKeyAndOrderFront(nil); NSApp.activate(); return }
        finish = done
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = store
        let view = WKWebView(frame: NSRect(x: 0, y: 0, width: 480, height: 640), configuration: configuration)
        view.customUserAgent = GeminiAppProvider.userAgent
        view.navigationDelegate = self
        view.uiDelegate = self
        let window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = title
        window.contentView = view
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        self.window = window; webView = view
        var start = URLComponents(string: "https://accounts.google.com/ServiceLogin")!
        start.queryItems = [.init(name: "continue", value: "https://gemini.google.com/usage")]
        view.load(URLRequest(url: start.url!))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    /// Forgets the sign-in: its cookies and the account noted with it.
    func signOut() async {
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        for key in [Self.keyDefault, Self.labelDefault, Self.stampDefault] { UserDefaults.standard.removeObject(forKey: key) }
        label = nil; signedIn = false
    }

    /// The Gemini page has loaded with a Google sign-in: notes the account and closes the window.
    private func complete(on view: WKWebView) async {
        let jar = await cookies()
        guard jar.contains(where: { $0.domain.hasSuffix("google.com") && GeminiAppProvider.signedInNames.contains($0.name) }) else { return }
        // The page names its account in its global data. Only a masked form and a one-way key are kept.
        let email = try? await view.evaluateJavaScript("(window.WIZ_global_data || {}).oPEP7c || null") as? String
        let defaults = UserDefaults.standard
        defaults.set(LoginKey.make(GeminiAppProvider.providerID, email), forKey: Self.keyDefault)
        defaults.set(AccountLabel.masked(email), forKey: Self.labelDefault)
        defaults.set(ISO8601DateFormatter().string(from: Date()), forKey: Self.stampDefault)
        label = AccountLabel.masked(email); signedIn = true
        close(signedIn: true)
    }
    private func close(signedIn: Bool) {
        let done = finish
        finish = nil
        window?.delegate = nil
        window?.close()
        window = nil; webView = nil
        done?(signedIn)
    }
}

extension GeminiWebSession: WKNavigationDelegate, WKUIDelegate, NSWindowDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView.url?.host == "gemini.google.com" else { return }
        Task { await complete(on: webView) }
    }
    /// Google opens some steps in a new window; they stay in this one.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
    /// Closed by hand: the sign-in counts as it stands.
    func windowWillClose(_ notification: Notification) {
        let done = finish
        finish = nil; window = nil; webView = nil
        done?(signedIn)
    }
}
