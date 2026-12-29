import UIKit
import WebKit

/// Shows the RideNav web app and gives it background GPS (window.BikeNative) and file saving.
final class WebViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    static let home = URL(string: "https://ridenav-india.netlify.app/")!
    private var web: WKWebView!
    private let recorder = RideRecorder()
    private var timer: Timer?
    private var lastState = ""

    /// The web app expects window.BikeNative with immediate answers, so this keeps a copy of
    /// the points and the state that the app fills in once a second.
    private static let bridge = """
    (function(){var q=[],st='ok',post=function(m){window.webkit.messageHandlers.bike.postMessage(m)};
    window.BikeNative={start:function(f){if(f)q=[];post({op:'start',fresh:!!f})},stop:function(){post({op:'stop'})},
    drain:function(){var r=JSON.stringify(q);q=[];return r},state:function(){return st},
    save:function(n,t){post({op:'save',name:String(n),text:String(t)})},
    _push:function(a,s){if(a&&a.length)q=q.concat(a);if(s)st=s}};})();
    """

    override func loadView() {
        let config = WKWebViewConfiguration()
        config.limitsNavigationsToAppBoundDomains = true
        config.applicationNameForUserAgent = "BikeTrips/6.2.1 RideNav-iOS"
        let content = WKUserContentController()
        content.addUserScript(WKUserScript(source: Self.bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        content.add(WeakHandler(self), name: "bike")
        config.userContentController = content
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never
        view = web
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.23, blue: 0.24, alpha: 1)
        web.load(URLRequest(url: Self.home))
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.deliver() }
        NotificationCenter.default.addObserver(self, selector: #selector(deliver), name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    /// Sends waiting GPS fixes to the web app. If it cannot take them, they wait for the next try.
    @objc private func deliver() {
        guard UIApplication.shared.applicationState != .background else { return }
        let points = recorder.take()
        let state = recorder.state
        if points.isEmpty && state == lastState { return }
        guard let data = try? JSONSerialization.data(withJSONObject: points), let json = String(data: data, encoding: .utf8) else {
            recorder.putBack(points)
            return
        }
        // Answers 1 only when the page took the points; anything else puts them back for the next try.
        web.evaluateJavaScript("window.BikeNative&&window.BikeNative._push?(window.BikeNative._push(\(json),'\(state)'),1):0") { [weak self] result, error in
            if error == nil, (result as? Int) == 1 { self?.lastState = state } else { self?.recorder.putBack(points) }
        }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.host == Self.home.host,
              let body = message.body as? [String: Any], let op = body["op"] as? String else { return }
        switch op {
        case "start":
            recorder.start(fresh: body["fresh"] as? Bool ?? false)
            UIApplication.shared.isIdleTimerDisabled = true
        case "stop":
            recorder.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        case "save":
            share(name: body["name"] as? String ?? "RideNav.txt", text: body["text"] as? String ?? "")
        default:
            break
        }
    }

    private func share(name: String, text: String) {
        let safe = name.replacingOccurrences(of: "[^A-Za-z0-9 ._-]", with: "", options: .regularExpression)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(safe.isEmpty ? "RideNav.txt" : safe)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            return
        }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        present(sheet, animated: true)
    }

    // Links to other sites open in Safari.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = action.request.url, action.targetFrame?.isMainFrame ?? true, url.host != Self.home.host,
           url.scheme == "https" || url.scheme == "http" || url.scheme == "mailto" || url.scheme == "tel" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url { UIApplication.shared.open(url) }
        return nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let page = "<meta name=viewport content='width=device-width'><body style='font:17px -apple-system;padding:40px 24px;background:#0b3a3d;color:#f3f8f5'><h2>RideNav needs a connection to open the first time</h2><p>Check your internet, then tap below.</p><button onclick='location.replace(\"\(Self.home.absoluteString)\")' style='font:inherit;padding:12px 20px;border:0;border-radius:12px;background:#ff6233'>Try again</button></body>"
        webView.loadHTMLString(page, baseURL: Self.home)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

/// Stops the script message handler from keeping the view controller alive.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        target?.userContentController(c, didReceive: m)
    }
}
