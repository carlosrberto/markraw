// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit
import WebKit

/// Owns a window's preview `WKWebView` (docs/decisions/0032).
///
/// Each WKWebView runs its page in a Web Content process of its own, which
/// lives exactly as long as the web view. SwiftUI used to own the preview's
/// web view as the `NSViewRepresentable`'s view; when AppKit or SwiftUI kept
/// such a view after taking it out of the window, its web view and process
/// stayed alive, one more each time. Now the window's `AppState` holds the
/// only web view here, and `MarkdownWebView` puts it inside a container view
/// of its own: a container kept alive after it's gone holds nothing once the
/// web view moves to the next one, or leaves at `tearDown()`.
@MainActor
final class PreviewWebViewHost {
    /// Serves the page and its local images; one per web view, so windows
    /// previewing the same folder never share state.
    let schemeHandler = PreviewSchemeHandler()
    private let relay = ScriptMessageRelay()
    private(set) var webView: WKWebView?

    /// Receives the page's script messages (`linkClick`, `renderState`): the
    /// coordinator of the `MarkdownWebView` showing the web view. Held weakly,
    /// so the web view's configuration never keeps a coordinator alive.
    var messageTarget: WKScriptMessageHandler? {
        get { relay.target }
        set { relay.target = newValue }
    }

    /// The web view, created on first use and the same one after that.
    func makeWebView() -> WKWebView {
        if let webView { return webView }
        let config = WKWebViewConfiguration()
        config.userContentController.add(relay, name: "linkClick")
        config.userContentController.add(relay, name: "renderState")
        config.setURLSchemeHandler(schemeHandler, forURLScheme: PreviewSchemeHandler.scheme)
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.unregisterDraggedTypes()
        self.webView = webView
        return webView
    }

    /// Lets the web view go, and with it its Web Content process, even if
    /// something still holds the container it was in. Called when the window
    /// closes; a later `makeWebView()` starts a new one.
    func tearDown() {
        guard let webView else { return }
        self.webView = nil
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
        webView.removeFromSuperview()
        relay.target = nil
    }
}

/// Forwards script messages to a weakly held handler.
/// `WKUserContentController.add(_:name:)` retains its handler.
private final class ScriptMessageRelay: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

/// The view `MarkdownWebView` hands SwiftUI: a plain container the window's
/// preview web view is put in, filling it.
final class PreviewContainerView: NSView {
    func embed(_ webView: WKWebView) {
        guard webView.superview !== self else { return }
        webView.removeFromSuperview()
        webView.frame = bounds
        webView.autoresizingMask = [.width, .height]
        addSubview(webView)
    }
}
