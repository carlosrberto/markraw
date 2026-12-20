// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import WebKit
@testable import Markraw

/// End-to-end: real WKWebView, page served through `PreviewSchemeHandler`
/// with the production CSP, libraries lazily loaded from the assets host.
@MainActor
final class MermaidMathRenderTests: XCTestCase, WKNavigationDelegate {
    private var loaded: XCTestExpectation?
    private var handler: PreviewSchemeHandler!

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { loaded?.fulfill() }
    }

    private func load(_ markdown: String, dark: Bool = false) async throws -> WKWebView {
        let dir = FileManager.default.temporaryDirectory
        let html = HTMLRenderer.page(markdown: markdown,
                                     themeColors: (dark ? MarkdownTheme.githubDark : MarkdownTheme.githubLight).colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100, fileDir: dir.path)
        handler = PreviewSchemeHandler()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: config)
        webView.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        webView.load(URLRequest(url: handler.serve(html: html, pagePath: dir.appendingPathComponent("doc.md").path,
                                                   readableRoot: dir)))
        await fulfillment(of: [loaded!], timeout: 10)
        try await waitForRender(webView)
        return webView
    }

    private func waitForRender(_ webView: WKWebView) async throws {
        for _ in 0..<200 {
            if try await js(webView, "return document.body.dataset.renderState") as? String == "done" { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTFail("render never finished")
    }

    @discardableResult
    private func js(_ webView: WKWebView, _ body: String, _ args: [String: Any] = [:]) async throws -> Any? {
        try await webView.callAsyncJavaScript(body, arguments: args, contentWorld: .page)
    }

    // MARK: Mermaid

    // The bundled Mermaid runs under the page CSP (no 'unsafe-eval') and
    // produces an SVG with the diagram's labels.
    func testMermaidFenceRendersSVG() async throws {
        let wv = try await load("```mermaid\ngraph TD\n  A[Alpha] --> B[Beta]\n```\n")
        let svgs = try await js(wv, "return document.querySelectorAll('#content .mermaid-diagram svg[id^=markraw-mermaid]').length") as? Int
        XCTAssertEqual(svgs, 1)
        let text = try await js(wv, "return document.querySelector('#content .mermaid-diagram').textContent") as? String
        XCTAssertTrue(text?.contains("Alpha") == true && text?.contains("Beta") == true, text ?? "nil")
        let leftover = try await js(wv, "return document.querySelectorAll('pre.mermaid, .mermaid-error').length") as? Int
        XCTAssertEqual(leftover, 0)
    }

    func testMermaidSyntaxErrorShowsInlineErrorBox() async throws {
        let wv = try await load("```mermaid\ngraph TD\n  A -->\n```\n")
        let errors = try await js(wv, "return document.querySelectorAll('#content .mermaid-error').length") as? Int
        XCTAssertEqual(errors, 1)
        // No Mermaid "bomb" graphic or scratch element left in the page.
        let stray = try await js(wv, "return document.querySelectorAll('body > div[id^=dmarkraw-mermaid], #content svg').length") as? Int
        XCTAssertEqual(stray, 0)
    }

    // Re-rendering (split-mode typing) reuses the cached SVG synchronously,
    // so an unchanged diagram never flashes back to source.
    func testUnchangedDiagramIsReusedSynchronously() async throws {
        let md = "```mermaid\ngraph LR\n  A --> B\n```\n"
        let wv = try await load(md)
        let call = HTMLRenderer.renderCall(markdown: md + "\nmore text\n", fileDir: "")
        let svgsRightAfter = try await js(wv, "\(call); return document.querySelectorAll('#content .mermaid-diagram svg[id^=markraw-mermaid]').length") as? Int
        XCTAssertEqual(svgsRightAfter, 1)
    }

    func testMermaidIsNotLoadedWithoutDiagrams() async throws {
        let wv = try await load("# Plain\n\n```js\nlet a = 1\n```\n")
        let loaded = try await js(wv, "return [typeof mermaid, typeof katex, document.querySelectorAll('script[src], link[href]').length]") as? [Any]
        XCTAssertEqual(loaded?[0] as? String, "undefined")
        XCTAssertEqual(loaded?[1] as? String, "undefined")
        XCTAssertEqual(loaded?[2] as? Int, 0)
    }

    // MARK: Math

    func testInlineAndBlockMathRenderWithKaTeXFonts() async throws {
        let wv = try await load("Inline $x^2$ here.\n\n$$\n\\int_0^1 f(x)\\,dx\n$$\n\n```math\na^2+b^2=c^2\n```\n")
        let counts = try await js(wv, """
            return [document.querySelectorAll('#content .math-inline .katex').length,
                    document.querySelectorAll('#content .katex-display').length,
                    document.fonts.check('16px KaTeX_Main')]
            """) as? [Any]
        XCTAssertEqual(counts?[0] as? Int, 1)
        XCTAssertEqual(counts?[1] as? Int, 2)
        // Fonts come cross-origin from the assets host (needs CORS).
        let fontStatus = try await js(wv, """
            const faces = Array.from(document.fonts).filter(f => f.family.replace(/"/g, '') === 'KaTeX_Main' && f.style === 'normal' && f.weight === '400');
            return faces.map(f => f.status);
            """) as? [String]
        XCTAssertEqual(fontStatus, ["loaded"])
    }

    func testCurrencyStaysText() async throws {
        let wv = try await load("It costs $5 and $10 today.\n")
        let result = try await js(wv, "return [document.querySelectorAll('.math').length, document.getElementById('content').textContent.trim()]") as? [Any]
        XCTAssertEqual(result?[0] as? Int, 0)
        XCTAssertEqual(result?[1] as? String, "It costs $5 and $10 today.")
    }

    // A word inside a formula counts once (KaTeX's hidden MathML copy is
    // skipped), matching the editor's count over the source.
    func testSearchInsideFormulaCountsOnce() async throws {
        let wv = try await load("The $\\text{energy}$ term.\n")
        let result = try await js(wv, "await renderDone(); return searchInPage('energy')") as? [String: Any]
        XCTAssertEqual(result?["count"] as? Int, 1)
    }

    func testSearchSkipsDiagramText() async throws {
        let wv = try await load("Alpha here.\n\n```mermaid\ngraph TD\n  A[Alpha] --> B\n```\n")
        let result = try await js(wv, "return searchInPage('alpha')") as? [String: Any]
        XCTAssertEqual(result?["count"] as? Int, 1)
    }

    // The GitHub math rules, checked against the real parser.
    func testMathParsingRules() async throws {
        let wv = try await load("x")
        // (markdown, expected TeX of each math node in order, "d" suffix = display)
        let cases: [(String, [String])] = [
            ("$x$", ["x"]),
            ("a $x^2$ b", ["x^2"]),
            ("costs $5 and $10", []),
            ("$5", []),
            ("$ x$", []),                       // space after opening $
            ("$x $", []),                       // space before closing $
            ("$x$5", []),                       // digit after closing $
            ("\\$x$", []),                      // escaped opening $
            ("$a \\$ b$", ["a \\$ b"]),          // escaped $ inside
            ("`$x$`", []),                      // inside a code span
            ("```\n$x$\n```", []),              // inside a fenced block
            ("$`a $ b`$", ["a $ b"]),            // backtick form may contain $
            ("$$x$$", ["x d"]),                 // block
            ("$$\na\n+b\n$$", ["a\n+b d"]),      // multi-line block
            ("text $$y$$ more", ["y d"]),        // mid-line display
            ("$a$ and $b$", ["a", "b"]),
            ("```math\nE=mc^2\n```", ["E=mc^2 d"]),
            ("## Heading $h$", ["h"]),
            ("$$\na\n$$\n# After", ["a d"]),
            ("$$\na\n\nb\n$$", []),           // block can't span a blank line
            ("$$\n$$", []),                     // empty block
            ("$$ a\n# One", []),               // unclosed
            ("$$ a $ b $$", []),                 // lone $ inside $$
            ("```MATH\nx\n```", ["x d"]),      // fence language is case-insensitive
        ]
        for (md, expected) in cases {
            let actual = try await js(wv, """
                const div = document.createElement('div');
                div.innerHTML = marked.parse(md);
                return Array.from(div.querySelectorAll('.math')).map(e =>
                    e.textContent + (e.classList.contains('math-display') ? ' d' : ''));
                """, ["md": md]) as? [String]
            XCTAssertEqual(actual, expected, "markdown: \(md.debugDescription)")
        }
    }

    // A heading containing math keeps the slug the Swift TOC computes.
    func testHeadingWithMathSlugMatchesTOC() async throws {
        let md = "## Euler $e^{i\\pi}$ identity\n"
        let wv = try await load(md)
        let id = try await js(wv, "return document.querySelector('h2').id") as? String
        XCTAssertEqual(id, TOCItem.extract(from: md).first?.slug)
    }

    // A clear issued while a search still waits on rendering wins: the
    // stale search resolves to null and leaves no marks behind.
    func testClearSupersedesQueuedSearch() async throws {
        let wv = try await load("Alpha here.\n")
        let call = HTMLRenderer.renderCall(markdown: "Alpha again.\n\n```mermaid\ngraph TD\n  Q[Fresh\(UUID().uuidString.prefix(6))] --> R\n```\n", fileDir: "")
        let result = try await js(wv, """
            \(call);
            const stateAtRequest = document.body.dataset.renderState;
            const search = requestSearch('alpha');
            const clear = requestSearch('');
            const [s, c] = await Promise.all([search, clear]);
            return [stateAtRequest, s === null, c.count, document.querySelectorAll('mark.search-hl').length];
            """) as? [Any]
        XCTAssertEqual(result?[0] as? String, "pending", "the race needs an unfinished render")
        XCTAssertEqual(result?[1] as? Bool, true, "superseded search must be dropped")
        XCTAssertEqual(result?[2] as? Int, 0)
        XCTAssertEqual(result?[3] as? Int, 0, "no stale marks")
    }

    func testLatestSearchRequestWins() async throws {
        let wv = try await load("Alpha beta beta.\n")
        let result = try await js(wv, """
            const [a, b] = await Promise.all([requestSearch('alpha'), requestSearch('beta')]);
            return [a === null, b.count];
            """) as? [Any]
        XCTAssertEqual(result?[0] as? Bool, true)
        XCTAssertEqual(result?[1] as? Int, 2)
    }

    // If KaTeX can't render, the visible TeX source stays searchable.
    func testFailedMathStaysSearchable() async throws {
        let wv = try await load("$x$\n")
        let call = HTMLRenderer.renderCall(markdown: "Area $\\mathrm{zeta}$.\n", fileDir: "")
        let result = try await js(wv, """
            katex.render = () => { throw new Error('boom'); };
            \(call);
            await renderDone();
            return [document.querySelectorAll('.math-failed').length, searchInPage('zeta').count];
            """) as? [Int]
        XCTAssertEqual(result, [1, 1])
    }

    // Without markraw-render.js the page still renders markdown and search.
    func testMissingRenderScriptFailsSoft() async throws {
        let html = HTMLRenderer.page(markdown: "# Hello\n\nworld $x$\n", themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100, fileDir: "")
            .replacingOccurrences(of: bundledRenderJS, with: "")
        XCTAssertFalse(html.contains("global.MarkrawRender"))
        handler = PreviewSchemeHandler()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
        let wv = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: config)
        wv.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        wv.load(URLRequest(url: handler.serve(html: html, pagePath: "/tmp/doc.md", readableRoot: nil)))
        await fulfillment(of: [loaded!], timeout: 10)
        let result = try await js(wv, """
            const r = await requestSearch('world');
            return [document.querySelector('h1')?.textContent, r.count, document.body.dataset.renderState];
            """) as? [Any]
        XCTAssertEqual(result?[0] as? String, "Hello")
        XCTAssertEqual(result?[1] as? Int, 1)
        XCTAssertEqual(result?[2] as? String, "done")
    }

    // MARK: CSP

    // Scripts may load from the assets host only — a script sitting in the
    // user's (readable) folder is refused even though the handler would
    // serve it, while an allowlisted asset loads.
    func testCSPBlocksScriptsFromUserFolders() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("csp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try "window.pwned = true;".write(to: dir.appendingPathComponent("evil.js"), atomically: true, encoding: .utf8)
        let wv = try await load("x")
        _ = handler.serve(html: "", pagePath: dir.appendingPathComponent("doc.md").path, readableRoot: dir)
        let result = try await js(wv, """
            const load = src => new Promise(r => { const s = document.createElement('script');
                s.src = src; s.onload = () => r('loaded'); s.onerror = () => r('error');
                document.head.appendChild(s); });
            const local = await load(evil);
            const asset = await load('markraw-preview://assets/katex/katex.min.js');
            return [local, String(window.pwned), asset];
            """, ["evil": PreviewSchemeHandler.url(forPath: dir.appendingPathComponent("evil.js").path).absoluteString]) as? [String]
        XCTAssertEqual(result, ["error", "undefined", "loaded"])
    }

    // MARK: Standalone export

    // An exported file must render math/diagrams with no assets host: the
    // libraries (and KaTeX fonts, as data: URIs) are inlined.
    func testStandaloneExportRendersWithoutAssetsHost() async throws {
        let md = "Inline $x^2$.\n\n```mermaid\ngraph TD\n  A --> B\n```\n"
        let html = HTMLRenderer.page(markdown: md, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: "", standalone: true)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        webView.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        webView.loadHTMLString(html, baseURL: nil)
        await fulfillment(of: [loaded!], timeout: 10)
        try await waitForRender(webView)
        let result = try await js(webView, """
            return [document.querySelectorAll('.katex').length,
                    document.querySelectorAll('.mermaid-diagram svg[id^=markraw-mermaid]').length,
                    document.querySelectorAll('script[src], link[href]').length]
            """) as? [Int]
        XCTAssertEqual(result, [1, 1, 0])
    }
}
