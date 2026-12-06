import SwiftUI
import UIKit
import WebKit

let shellVersion = "0.1.0"

/// Owns the one WKWebView (kept alive while the AR screen is shown, so the page keeps its state), loads the page,
/// accepts self-signed certificates for private addresses only, and pushes the camera pose into the page.
final class WebHost: NSObject, ObservableObject, WKNavigationDelegate {
    let webView: WKWebView
    @Published var loading = false
    @Published var loadError: String?
    @Published var currentURL: URL?
    /// The pose is only pushed while the page is on screen.
    var visible = false
    private var inFlight = false
    private var sentAt: TimeInterval = 0

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // Lets the page detect the shell before the first pose arrives.
        config.userContentController.addUserScript(WKUserScript(
            source: "window.__arkitShell = {version: '\(shellVersion)'};",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) { webView.isInspectable = true }
    }

    /// "192.168.1.5:5173" and "http://..." both work; anything that is not http(s) with a host gives nil.
    static func parse(_ text: String) -> URL? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        if !s.contains("://") { s = "http://" + s }
        guard let url = URL(string: s), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    func load(_ url: URL) {
        currentURL = url
        retry()
    }

    func retry() {
        guard let url = currentURL else { return }
        loadError = nil
        // Short timeout: the first request after install often dies while the Local Network prompt is up, and Retry fixes it.
        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
    }

    /// Runs `js` in the page unless the previous call has not come back yet: frames are dropped, never queued.
    func push(_ js: String, now: TimeInterval) {
        guard visible, webView.url != nil, !inFlight || now - sentAt > 1 else { return }
        inFlight = true
        sentAt = now
        webView.evaluateJavaScript(js) { [weak self] _, _ in self?.inFlight = false }
    }

    private func fail(_ error: Error) {
        let e = error as NSError
        if e.domain == NSURLErrorDomain && e.code == NSURLErrorCancelled { return } // a newer load replaced this one
        loading = false
        loadError = "\(e.localizedDescription) (\(e.domain) \(e.code))"
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true
        loadError = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        retry()
    }

    func webView(
        _ webView: WKWebView,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        if space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = space.serverTrust, isPrivateHost(space.host) {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

struct WebScreen: UIViewRepresentable {
    let host: WebHost
    func makeUIView(context: Context) -> WKWebView { host.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
