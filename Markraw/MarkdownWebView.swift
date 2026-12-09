// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import WebKit

// The HTML page template and the bundled CSS/JS resources it embeds now live in
// `Helpers/HTMLRenderer.swift`, shared with the off-screen PDF export renderer.

// MARK: - MarkdownWebView

struct MarkdownWebView: NSViewRepresentable {
    let markdown: String
    let themeColors: ThemeColors
    let searchQuery: String
    var searchNavigation: SearchNavigation = .idle
    let currentFileURL: URL?
    /// Directory local images may be loaded from (see `AppState.previewReadableRoot`);
    /// `nil` falls back to the document's folder.
    var readableRoot: URL? = nil
    var contentMaxWidth: Double = 980
    var imageMaxWidth: Double = 100
    var fontSize: Double = 16
    /// Front matter shown as a table above the document (Settings > Content).
    var showFrontMatter = true
    /// A line of text to scroll to (and flash) once the page renders — set when
    /// a global-search result is clicked. Applied on load, then cleared via
    /// `onScrollConsumed` so a later reload (theme change etc.) won't re-scroll.
    var scrollToText: String?
    var onLocalMdLink: ((String) -> Void)?
    var onWebViewReady: ((WKWebView) -> Void)?
    var onScrollConsumed: (() -> Void)?
    var onMatchUpdate: ((Int, Int) -> Void)?
    /// The page's `body[data-render-state]` ("pending"/"done"), relayed by the
    /// `renderState` message handler; "loading" while a new page loads.
    var onRenderState: ((String) -> Void)?

    /// The window's preview web view (`AppState.previewHost`). Without one
    /// the view makes its own, dropped with the view.
    var host: PreviewWebViewHost? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self, host: host)
    }

    func makeNSView(context: Context) -> PreviewContainerView {
        let container = PreviewContainerView()
        attachWebView(to: container, coordinator: context.coordinator)
        return container
    }

    /// Puts the host's web view in `container`, for `coordinator`. It's the
    /// same web view as the view this one replaces (view mode or theme
    /// change), which moves into the new container; the coordinator starts
    /// with nothing loaded, so the next update loads the page.
    @discardableResult
    private func attachWebView(to container: PreviewContainerView, coordinator: Coordinator) -> WKWebView {
        let webView = coordinator.host.makeWebView()
        // The HTML paints its own html/body background; this only covers the
        // pre-render frame and overscroll, replacing the old private
        // "drawsBackground" KVC with supported API.
        webView.underPageBackgroundColor = themeColors.nsBackground
        webView.navigationDelegate = coordinator
        coordinator.host.messageTarget = coordinator
        coordinator.webView = webView
        coordinator.templateLoaded = false
        container.embed(webView)
        onWebViewReady?(webView)
        return webView
    }

    static func dismantleNSView(_ container: PreviewContainerView, coordinator: Coordinator) {
        // Take the web view out, so a container something keeps alive holds
        // no web view (and no Web Content process). A newer view may already
        // have it: leave that one's web view and delegates alone.
        if coordinator.ownsHost {
            coordinator.host.tearDown()
            return
        }
        guard let webView = coordinator.webView else { return }
        if webView.superview === container { webView.removeFromSuperview() }
        if webView.navigationDelegate === coordinator { webView.navigationDelegate = nil }
        if coordinator.host.messageTarget === coordinator { coordinator.host.messageTarget = nil }
    }

    func updateNSView(_ container: PreviewContainerView, context: Context) {
        let coordinator = context.coordinator
        // The host let its web view go (window closing) while this view is
        // still updated: start a new one rather than show nothing.
        let webView = coordinator.webView ?? attachWebView(to: container, coordinator: coordinator)
        let themeKey = themeColors.colorMode + themeColors.background + "\(contentMaxWidth)-\(imageMaxWidth)"
        let fileDirPath = currentFileURL?.deletingLastPathComponent().path ?? ""
        let readableRootPath = readableRoot?.path ?? ""
        let filePath = currentFileURL?.path ?? ""
        coordinator.parent = self

        // Keep the webView reference up to date (important when switching tabs)
        onWebViewReady?(webView)

        let themeChanged = themeKey != coordinator.currentTheme
        // Opening/closing the enclosing folder changes the image boundary, so
        // the page must be re-served too.
        let dirChanged = fileDirPath != coordinator.currentFileDir
            || readableRootPath != coordinator.currentReadableRoot
        // Switching to a different file (e.g. another tab) must do a full reload,
        // not the JS fast path — the fast path is only for live edits to the same
        // file. Re-rendering a different file in place leaves images broken because
        // the page's file read-access context isn't re-established. (dir can match
        // when two files share a folder, so track the file path too.)
        let fileChanged = filePath != coordinator.currentFilePath
        let contentChanged = markdown != coordinator.currentMarkdown
        let frontMatterChanged = showFrontMatter != coordinator.currentShowFrontMatter

        if themeChanged || dirChanged || fileChanged || !coordinator.templateLoaded {
            // Full reload needed: theme changed, or a different file/dir was opened
            coordinator.currentMarkdown = markdown
            coordinator.currentTheme = themeKey
            coordinator.currentFileDir = fileDirPath
            coordinator.currentReadableRoot = readableRootPath
            coordinator.currentFilePath = filePath
            coordinator.currentShowFrontMatter = showFrontMatter
            coordinator.templateLoaded = true
            // Re-pin before the reload so the brief unpainted frame between
            // navigation and first render already shows the new theme.
            webView.underPageBackgroundColor = themeColors.nsBackground
            let html = buildHTML()

            // Served from memory by the scheme handler — nothing is written
            // next to the document. The page "lives" at the markdown file's
            // own path so relative images/links resolve against its folder.
            let pageURL = coordinator.schemeHandler.serve(
                html: html,
                pagePath: currentFileURL?.path ?? "/markraw-preview.html",
                readableRoot: readableRoot ?? currentFileURL?.deletingLastPathComponent())
            webView.load(URLRequest(url: pageURL))
            if let onRenderState { DispatchQueue.main.async { onRenderState("loading") } }
            coordinator.currentFontSize = fontSize
            coordinator.pendingSearch = searchQuery
            coordinator.pendingScroll = scrollToText ?? ""
        } else if contentChanged || frontMatterChanged {
            // Fast path (same file, new content: typing, reload from disk; or
            // front matter shown or hidden): re-render in place, scroll kept.
            coordinator.applyLiveEdit(markdown: markdown, fileDir: fileDirPath,
                                      showFrontMatter: showFrontMatter,
                                      searchQuery: searchQuery, in: webView)
        } else if fontSize != coordinator.currentFontSize {
            // Live-update the base font size without reloading (preserves scroll).
            coordinator.currentFontSize = fontSize
            webView.evaluateJavaScript("setBaseFontSize(\(Int(fontSize)))") { _, _ in }
        } else if searchQuery != coordinator.currentSearch {
            coordinator.runSearch(searchQuery, in: webView)
        } else if let text = scrollToText, !text.isEmpty {
            // File already loaded (e.g. clicking a result in the active tab):
            // scroll now instead of waiting for a page load that won't happen.
            coordinator.runScroll(text, in: webView)
        }

        // Navigation requests are independent of the branches above — the user
        // can press next/prev while the query is unchanged.
        if searchNavigation.token != coordinator.currentSearchNavToken
            && searchNavigation.token > 0
            && coordinator.templateLoaded
            && !coordinator.currentSearch.isEmpty {
            coordinator.currentSearchNavToken = searchNavigation.token
            coordinator.runSearchNavigation(searchNavigation.direction, in: webView)
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        static let mdExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

        var parent: MarkdownWebView
        weak var webView: WKWebView?
        var currentMarkdown = ""
        var currentTheme = ""
        var currentFileDir = ""
        var currentReadableRoot = ""
        var currentFilePath = ""
        var currentSearch = ""
        var pendingSearch = ""
        var pendingScroll = ""
        var currentSearchNavToken = 0
        var currentFontSize: Double = 16
        var currentShowFrontMatter = true
        var templateLoaded = false
        /// Owns the web view and the scheme handler serving its page.
        let host: PreviewWebViewHost
        /// Whether `host` was made for this view alone (no window's host given).
        let ownsHost: Bool
        @MainActor var schemeHandler: PreviewSchemeHandler { host.schemeHandler }

        @MainActor
        init(parent: MarkdownWebView, host: PreviewWebViewHost? = nil) {
            self.parent = parent
            self.host = host ?? PreviewWebViewHost()
            self.ownsHost = host == nil
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "renderState" {
                if let state = message.body as? String { parent.onRenderState?(state) }
                return
            }
            guard message.name == "linkClick",
                  let body = message.body as? [String: Any],
                  let resolved = body["resolved"] as? String,
                  let url = URL(string: resolved) else { return }
            routeLinkClick(url)
        }

        /// Handle a clicked link. Local `.md` files open in the app; other local
        /// files (images, PDFs, HTML…) and web/mail/tel links open in the user's
        /// default app. Anchor scrolling is handled in JavaScript before the
        /// message is ever posted. Returns `true` if the link was handled, so a
        /// navigation-delegate caller knows to cancel the pending navigation.
        @discardableResult
        func routeLinkClick(_ url: URL) -> Bool {
            // Relative links resolve against the page's markraw-preview: URL;
            // map them back to the file they stand for.
            let url = PreviewSchemeHandler.fileURL(for: url) ?? url
            if url.isFileURL {
                if Coordinator.mdExtensions.contains(url.pathExtension.lowercased()) {
                    let target = url.path
                    DispatchQueue.main.async {
                        self.parent.onLocalMdLink?(target)
                    }
                } else {
                    // Non-markdown local files open in their default app.
                    NSWorkspace.shared.open(url)
                }
                return true
            }

            if let scheme = url.scheme?.lowercased(),
               ["http", "https", "mailto", "tel"].contains(scheme) {
                NSWorkspace.shared.open(url)
                return true
            }

            // Unknown schemes (javascript:, data:, …) are intentionally ignored.
            return false
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            // Allow initial page load and in-page navigation
            if navigationAction.navigationType == .other {
                decisionHandler(.allow)
                return
            }

            // Handle anchor links (scroll within page)
            // Check fragment first, regardless of path — anchor links resolved
            // against the page URL have a path but should still scroll. URL.fragment is percent-encoded
            // (e.g. "caf%C3%A9"), so decode it to match the heading id.
            if let rawFragment = url.fragment, !rawFragment.isEmpty {
                decisionHandler(.cancel)
                let fragment = rawFragment.removingPercentEncoding ?? rawFragment
                let escaped = JSEscape.singleQuoted(fragment)
                webView.evaluateJavaScript("""
                    (function() {
                        var el = document.getElementById('\(escaped)');
                        if (el) { el.scrollIntoView({ behavior: 'smooth', block: 'start' }); }
                    })();
                """) { _, _ in }
                return
            }

            // Fallback for any link navigation not caught by the JS interceptor
            // (which posts to the linkClick message handler). If routeLinkClick
            // handles it, cancel the navigation; otherwise allow it through.
            if routeLinkClick(url) {
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if !pendingSearch.isEmpty {
                runSearch(pendingSearch, in: webView)
            }
            if !pendingScroll.isEmpty {
                runScroll(pendingScroll, in: webView)
                pendingScroll = ""
            }
        }

        func runSearch(_ query: String, in webView: WKWebView) {
            currentSearch = query
            if query.isEmpty {
                // Clear the counter now; the page-side clear goes through the
                // same queue as searches (below), so a search still waiting on
                // renderDone() can't land after it and re-mark stale matches.
                DispatchQueue.main.async { [weak self] in
                    self?.parent.onMatchUpdate?(0, -1)
                }
            }
            // Waits for async math/diagram rendering first, so matches are
            // counted (and marked) in the final DOM. A request superseded by
            // a newer one while waiting resolves to null and is ignored.
            webView.callAsyncJavaScript("return await requestSearch(q);",
                                        arguments: ["q": query], in: nil, in: .page) { [weak self] result in
                guard !query.isEmpty else { return }
                self?.reportMatches(result)
            }
        }

        /// The fast path: re-render `markdown` in place via JavaScript (no
        /// navigation), then bring in-file search up to date. The re-render
        /// drops the search marks and no navigation follows (so didFinish
        /// won't re-run the search): re-mark now. Queued after the render
        /// call, and requestSearch awaits the render, so the matches are
        /// counted in the new DOM.
        func applyLiveEdit(markdown: String, fileDir: String, showFrontMatter: Bool,
                           searchQuery: String, in webView: WKWebView) {
            currentMarkdown = markdown
            currentShowFrontMatter = showFrontMatter
            webView.evaluateJavaScript(HTMLRenderer.renderCall(markdown: markdown, fileDir: fileDir,
                                                               showFrontMatter: showFrontMatter)) { _, _ in }
            switch Coordinator.searchAfterRerender(query: searchQuery, current: currentSearch) {
            case .none: break
            case .fresh: runSearch(searchQuery, in: webView)
            case .refresh: refreshSearch(searchQuery, in: webView)
            }
        }

        enum SearchAfterRerender: Equatable { case none, fresh, refresh }

        /// What to do with in-file search after a live (fast-path) re-render:
        /// a query that changed in the same update is a new search (first
        /// match, scrolled to); an unchanged one is re-marked in place.
        static func searchAfterRerender(query: String, current: String) -> SearchAfterRerender {
            if query != current { return .fresh }
            return query.isEmpty ? .none : .refresh
        }

        /// Re-mark the current query after a live re-render, keeping the
        /// active match's index (clamped) and the scroll position.
        func refreshSearch(_ query: String, in webView: WKWebView) {
            guard !query.isEmpty else { return }
            currentSearch = query
            webView.callAsyncJavaScript("return await requestSearch(q, true);",
                                        arguments: ["q": query], in: nil, in: .page) { [weak self] result in
                self?.reportMatches(result)
            }
        }

        func runSearchNavigation(_ direction: SearchNavigation.Direction, in webView: WKWebView) {
            webView.callAsyncJavaScript("return await requestSearchNavigation(d);",
                                        arguments: ["d": direction == .next ? "next" : "prev"],
                                        in: nil, in: .page) { [weak self] result in
                self?.reportMatches(result)
            }
        }

        private func reportMatches(_ result: Result<Any, Error>) {
            guard case .success(let value) = result,
                  let dict = value as? [String: Any],
                  let count = dict["count"] as? Int,
                  let active = dict["active"] as? Int else { return }
            DispatchQueue.main.async { [weak self] in
                self?.parent.onMatchUpdate?(count, active)
            }
        }

        /// Scroll the rendered preview to the line of text from a clicked
        /// global-search result, then tell the owner it's been applied so the
        /// pending target is cleared (a later reload must not re-scroll).
        func runScroll(_ text: String, in webView: WKWebView) {
            guard !text.isEmpty else { return }
            // After async math/diagram rendering, whose layout shifts would
            // otherwise move the target away from where it was scrolled to.
            webView.callAsyncJavaScript("await renderDone(); scrollToText(t);",
                                        arguments: ["t": text], in: nil, in: .page) { _ in }
            DispatchQueue.main.async { [weak self] in
                self?.parent.onScrollConsumed?()
            }
        }
    }

    // MARK: - HTML Builder

    private func buildHTML() -> String {
        HTMLRenderer.page(
            markdown: markdown,
            themeColors: themeColors,
            fontSize: fontSize,
            contentMaxWidth: contentMaxWidth,
            imageMaxWidth: imageMaxWidth,
            fileDir: currentFileURL?.deletingLastPathComponent().path ?? "",
            showFrontMatter: showFrontMatter
        )
    }
}
