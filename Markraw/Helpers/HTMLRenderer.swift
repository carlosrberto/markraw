// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - Bundled resources (read once at launch)
//
// Shared by the live preview (`MarkdownWebView`) and the off-screen PDF export
// renderer (`LiveWebViewPDFRenderer`), so both produce byte-identical HTML.

let bundledCSS: String = {
    let names = ["github-markdown", "github-highlight", "github-highlight-dark"]
    return names.compactMap { name in
        guard let url = Bundle.main.url(forResource: name, withExtension: "css"),
              let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return "/* \(name).css */\n\(content)"
    }.joined(separator: "\n")
}()

let bundledMarked: String = {
    guard let url = Bundle.main.url(forResource: "marked.min", withExtension: "js"),
          let content = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return content
}()

let bundledHighlight: String = {
    guard let url = Bundle.main.url(forResource: "highlight.min", withExtension: "js"),
          let content = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return content
}()

/// Mermaid/math parsing + lazy rendering, shared with the QuickLook extension
/// (`Resources/markraw-render.js`). Small; the libraries it drives are not
/// inlined but loaded on demand from the assets host.
let bundledRenderJS: String = {
    guard let url = Bundle.main.url(forResource: "markraw-render", withExtension: "js"),
          let content = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return content
}()

// MARK: - HTML Renderer

/// Builds the full HTML page that renders a markdown document with marked.js +
/// highlight.js + GitHub CSS. Pure (no UIKit/WebKit) so it can be reused by the
/// live `WKWebView` preview and the off-screen PDF export path alike.
enum HTMLRenderer {
    /// Origin of `PreviewSchemeHandler`'s assets host (bundled Mermaid/KaTeX),
    /// the only non-inline script/style source the page CSP allows.
    static let assetsOrigin = "markraw-preview://assets"

    /// - Parameter standalone: when true, produce HTML meant to be opened
    ///   directly in a web browser (the "Export as HTML" output): pin the theme
    ///   so it does not flip with the viewer's OS appearance, and let links work
    ///   natively (no `WKWebView` message-handler interception). When false
    ///   (the live preview / PDF export inside a `WKWebView`), behave as before.
    /// The JS call that (re)renders `markdown` into the page: front matter is
    /// split off and rendered as a metadata table before marked.js sees the
    /// body; with `showFrontMatter` off it's split off and dropped, never
    /// rendered as Markdown. Used for the initial render and for live updates.
    static func renderCall(markdown: String, fileDir: String, showFrontMatter: Bool = true) -> String {
        let (frontMatter, body) = FrontMatter.split(markdown)
        let md = JSEscape.templateLiteral(body)
        let dir = JSEscape.templateLiteral(fileDir)
        let fm = JSEscape.templateLiteral(showFrontMatter ? frontMatter?.html ?? "" : "")
        return "renderMarkdown(`\(md)`, `\(dir)`, `\(fm)`)"
    }

    static func page(
        markdown: String,
        themeColors: ThemeColors,
        fontSize: Double,
        contentMaxWidth: Double,
        imageMaxWidth: Double,
        fileDir: String,
        standalone: Bool = false,
        showFrontMatter: Bool = true
    ) -> String {
        let c = themeColors
        let highlightColor = c.isDark ? "rgba(255, 235, 59, 0.3)" : "rgba(255, 235, 59, 0.6)"
        let activeHighlight = c.isDark ? "rgba(255, 152, 0, 0.5)" : "rgba(255, 152, 0, 0.7)"

        // In a browser we can't pin the appearance (as the WKWebView paths do),
        // and the bundled github-markdown.css resolves its color variables from
        // `prefers-color-scheme`. Lock those variables to the chosen theme so an
        // exported file keeps its theme regardless of the viewer's OS setting.
        let themeLock = standalone ? """
            <meta name="color-scheme" content="\(c.colorMode)">
            <style>
                .markdown-body {
                    --bgColor-default: \(c.background);
                    --bgColor-muted: \(c.codeBg);
                    --fgColor-default: \(c.foreground);
                    --fgColor-muted: color-mix(in srgb, \(c.foreground) 72%, \(c.background));
                    --borderColor-default: color-mix(in srgb, \(c.foreground) 18%, transparent);
                    --borderColor-muted: color-mix(in srgb, \(c.foreground) 14%, transparent);
                    --borderColor-neutral-muted: color-mix(in srgb, \(c.foreground) 14%, transparent);
                }
            </style>
        """ : ""

        // GitHub alert colors (`> [!NOTE]` …). github-markdown.css takes them
        // from `prefers-color-scheme`, which follows the app/OS appearance,
        // not the markdown theme (a dark markdown theme in a light app, or an
        // export opened in a browser). Pin them to the theme, scoped to the
        // alerts so nothing else picks them up.
        let alertColors = c.isDark ? """
            .markdown-body .markdown-alert {
                --fgColor-accent: #4493f8; --borderColor-accent-emphasis: #1f6feb;
                --fgColor-success: #3fb950; --borderColor-success-emphasis: #238636;
                --fgColor-done: #ab7df8; --borderColor-done-emphasis: #8957e5;
                --fgColor-attention: #d29922; --borderColor-attention-emphasis: #9e6a03;
                --fgColor-danger: #f85149; --borderColor-danger-emphasis: #da3633;
            }
        """ : """
            .markdown-body .markdown-alert {
                --fgColor-accent: #0969da; --borderColor-accent-emphasis: #0969da;
                --fgColor-success: #1a7f37; --borderColor-success-emphasis: #1a7f37;
                --fgColor-done: #8250df; --borderColor-done-emphasis: #8250df;
                --fgColor-attention: #9a6700; --borderColor-attention-emphasis: #9a6700;
                --fgColor-danger: #d1242f; --borderColor-danger-emphasis: #cf222e;
            }
        """

        // The WKWebView paths intercept link clicks and route them through a
        // message handler; in a standalone browser file we want links to behave
        // natively, so that script is omitted there.
        let linkHandlerJS = standalone ? "" : """
                // Intercept all link clicks. In-page anchors scroll here; every
                // other link is handed to Swift via the linkClick message
                // handler. We do this instead of relying on the navigation
                // delegate because programmatic/file-URL clicks don't always
                // reach decidePolicyFor, which left local .md links dead.
                document.addEventListener('click', function(e) {
                    var target = e.target.closest('a');
                    if (!target) return;
                    var href = target.getAttribute('href');
                    if (!href) return;
                    if (href.startsWith('#')) {
                        e.preventDefault();
                        var id = href.substring(1);
                        // marked URL-encodes non-ASCII fragments (e.g. #café
                        // -> #caf%C3%A9), so decode before looking up the id.
                        try { id = decodeURIComponent(id); } catch (err) {}
                        var el = document.getElementById(id);
                        if (el) el.scrollIntoView({ behavior: 'smooth', block: 'start' });
                        return;
                    }
                    e.preventDefault();
                    try {
                        window.webkit.messageHandlers.linkClick.postMessage({
                            href: href,
                            resolved: target.href
                        });
                    } catch (err) {}
                });

                // Relay body[data-render-state] to Swift (the renderState
                // handler) so a UI test can wait for a finished render: it
                // can't read the DOM, only the accessibility element the
                // preview publishes. No handler (PDF export) = no-op.
                (function() {
                    var handlers = window.webkit && window.webkit.messageHandlers;
                    var handler = handlers && handlers.renderState;
                    if (!handler) return;
                    var last = null;
                    new MutationObserver(function() {
                        var state = document.body.dataset.renderState || '';
                        if (state === last) return;
                        last = state;
                        try { handler.postMessage(state); } catch (err) {}
                    }).observe(document.body, { attributes: true, attributeFilter: ['data-render-state'] });
                })();
        """

        return """
        <!DOCTYPE html>
        <html data-color-mode="\(c.colorMode)" data-\(c.colorMode)-theme="\(c.colorMode)">
        <head>
            <meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline' \(HTMLRenderer.assetsOrigin); style-src 'unsafe-inline' \(HTMLRenderer.assetsOrigin); img-src markraw-preview: file: data: https:; font-src markraw-preview: file: data: https:; connect-src 'none'; base-uri 'none'">
            <style>\(bundledCSS)</style>
        \(themeLock)
            <style>
                html, body {
                    margin: 0;
                    padding: 0;
                    background-color: \(c.background);
                    color: \(c.foreground);
                }
                .markdown-body {
                    box-sizing: border-box;
                    min-width: 200px;
                    \(contentMaxWidth > 0 ? "max-width: \(Int(contentMaxWidth))px;" : "")
                    margin: 0 auto;
                    padding: 32px;
                    font-size: \(Int(fontSize))px;
                    background-color: \(c.background);
                    color: \(c.foreground);
                    color-scheme: \(c.colorMode);
                }
                .markdown-body img {
                    max-width: \(Int(imageMaxWidth))%;
                }
                .markdown-body pre {
                    background-color: \(c.codeBg);
                }
                .markdown-body pre code {
                    background-color: transparent;
                }
                .markdown-body code {
                    background-color: \(c.inlineCodeBg);
                }
                .hljs {
                    background: \(c.hljsBg) !important;
                    color: \(c.syntax.base) !important;
                }
                .hljs-comment, .hljs-quote { color: \(c.syntax.comment); }
                .hljs-keyword, .hljs-selector-tag, .hljs-type { color: \(c.syntax.keyword); }
                .hljs-string, .hljs-attr, .hljs-addition { color: \(c.syntax.string); }
                .hljs-number, .hljs-literal, .hljs-variable { color: \(c.syntax.number); }
                .hljs-title, .hljs-section, .hljs-built_in { color: \(c.syntax.function); }
                .hljs-name, .hljs-tag { color: \(c.syntax.tag); }
                .markdown-body table.front-matter {
                    display: table;
                    width: 100%;
                    font-size: 0.85em;
                }
                .markdown-body table.front-matter th {
                    width: 1%;
                    white-space: nowrap;
                    text-align: left;
                    vertical-align: top;
                    color: color-mix(in srgb, \(c.foreground) 65%, \(c.background));
                }
                .markdown-body table.front-matter td pre {
                    margin: 0;
                    padding: 8px;
                }
        \(alertColors)
                .front-matter-tag {
                    display: inline-block;
                    margin: 1px 0;
                    padding: 0 8px;
                    border-radius: 2em;
                    background-color: \(c.inlineCodeBg);
                }
                mark.search-hl {
                    background-color: \(highlightColor);
                    color: inherit;
                    border-radius: 2px;
                    padding: 0 1px;
                }
                mark.search-hl.active {
                    background-color: \(activeHighlight);
                }
                @keyframes search-flash {
                    0%   { background-color: \(activeHighlight); }
                    100% { background-color: transparent; }
                }
                .search-flash {
                    animation: search-flash 1.4s ease-out;
                    border-radius: 3px;
                }
                /* Print layout: PDF export (WebKit's print operation) and a
                   standalone export printed from a browser. Blocks that read
                   badly when cut stay on one page; a block taller than a page
                   still splits. `.keep-together` wraps a heading with the
                   block after it (added by the PDF exporter, since WebKit
                   ignores `break-after: avoid`). */
                @media print {
                    .markdown-body {
                        max-width: none !important;
                        padding: 0 !important;
                    }
                    .markdown-body h1, .markdown-body h2, .markdown-body h3,
                    .markdown-body h4, .markdown-body h5, .markdown-body h6,
                    .markdown-body pre, .markdown-body table, .markdown-body tr,
                    .markdown-body th, .markdown-body td,
                    .markdown-body img, .markdown-body blockquote, .markdown-body li,
                    .markdown-body .markdown-alert, .markdown-body .keep-together {
                        break-inside: avoid;
                    }
                    .markdown-body pre, .markdown-body pre code {
                        white-space: pre-wrap !important;
                        overflow-wrap: anywhere;
                    }
                    .markdown-body table {
                        display: table !important;
                        width: auto;
                        max-width: 100%;
                    }
                    .markdown-body thead { display: table-header-group; }
                    /* GitHub's CSS drops the top margin of the document's
                       first element; a first heading inside its
                       `.keep-together` wrapper has to lose it too, or the
                       first page starts lower than the others. */
                    .markdown-body > .keep-together:first-child > :first-child { margin-top: 0 !important; }
                    .markdown-body p, .markdown-body li { orphans: 3; widows: 3; }
                }
                \(c.colorMode == "dark" ? """
                .markdown-body a { color: \(c.syntax.link); }
                .markdown-body h1, .markdown-body h2 {
                    border-bottom-color: \(c.codeBg);
                }
                .markdown-body hr {
                    background-color: \(c.codeBg);
                }
                .markdown-body blockquote {
                    border-left-color: \(c.codeBg);
                    color: \(c.foreground);
                }
                .markdown-body table tr {
                    background-color: \(c.background);
                    border-top-color: \(c.codeBg);
                }
                .markdown-body table td, .markdown-body table th {
                    border-color: \(c.codeBg);
                }
                .markdown-body table tr:nth-child(2n) {
                    background-color: \(c.codeBg);
                }
                """ : "")
            </style>
            <script>\(bundledHighlight)</script>
            <script>\(bundledMarked)</script>
            <script>\(bundledRenderJS)</script>
        \(standalone ? StandaloneLibraries.inlined(for: markdown) : "")
        </head>
        <body>
            <article class="markdown-body" id="content"></article>
            <script>
                // Custom renderer to add GitHub-style id slugs to headings.
                // The slug must be derived from the heading's *rendered text*
                // (e.g. "bold link" for `## [**bold link**](url)`), not its raw
                // markdown source (which would produce "bold-linkurlexamplecom"),
                // so in-document anchor links and the TOC sidebar resolve to
                // the right heading. We recurse into nested tokens so the text
                // of links/images/strong/em is flattened correctly.
                //
                // The slug algorithm matches GitHub's (github-slugger):
                // lowercase, strip everything that isn't a unicode letter,
                // number, underscore, space, or hyphen, then spaces → hyphens.
                // Consecutive dashes are NOT collapsed (so "a — b" → "a--b"),
                // and accented letters are KEPT (so "Placa-mãe" → "placa-mãe"),
                // matching the anchor links users write by hand.
                const renderer = new marked.Renderer();
                renderer.heading = function({ tokens, depth }) {
                    const text = this.parser.parseInline(tokens);
                    const slugText = (function flatten(tks) {
                        return tks.map(t => (t.tokens && t.tokens.length)
                            ? flatten(t.tokens)
                            : (t.text || '')).join('');
                    })(tokens);
                    const slug = slugText.toLowerCase()
                        .replace(/[^\\p{L}\\p{N}_ -]/gu, '')
                        .replace(/ /g, '-');
                    return '<h' + depth + ' id="' + slug + '">' + text + '</h' + depth + '>';
                };
                marked.setOptions({ gfm: true, breaks: false, renderer: renderer });
                // Math ($…$, $$…$$, ```math) and ```mermaid fences. The
                // libraries load lazily from the assets host, only when a
                // document uses them; the theme is fixed per page load (a
                // theme change reloads the page). Guarded so a missing
                // markraw-render.js degrades to plain markdown, not a blank page.
                const hasRender = !!window.MarkrawRender;
                if (hasRender) {
                    MarkrawRender.configure({
                        assetBase: '\(assetsOrigin)/',
                        mermaidTheme: '\(c.isDark ? "dark" : "default")',
                        // Zoom controls on diagrams; hidden when printing.
                        diagramZoom: true
                    });
                    MarkrawRender.install(marked);
                }

        \(linkHandlerJS)

                function setBaseFontSize(px) {
                    document.getElementById('content').style.fontSize = px + 'px';
                }

                // `frontMatterHTML` is the document's front matter, already
                // split off and rendered (escaped) by Swift's `FrontMatter`.
                function renderMarkdown(md, fileDir, frontMatterHTML) {
                    const content = document.getElementById('content');
                    content.innerHTML = (frontMatterHTML || '') + marked.parse(md);
                    if (fileDir) {
                        document.querySelectorAll('img').forEach(img => {
                            const src = img.getAttribute('src');
                            if (!src || src.startsWith('http') || src.startsWith('data:')) return;
                            if (src.startsWith('file://')) {
                                // In-app pages are served from markraw-preview:,
                                // which can't load file: URLs; a bare absolute
                                // path resolves against the page's scheme (and
                                // back to file: in a browser-opened export).
                                img.src = src.substring('file://'.length);
                            } else {
                                img.src = fileDir + '/' + src;
                            }
                        });
                    }
                    hljs.highlightAll();
                    // Math/diagrams: synchronous where possible (no flicker),
                    // async when a library still has to load. Sets
                    // body[data-render-state] = "done" when finished.
                    if (hasRender) MarkrawRender.render(content);
                    else document.body.dataset.renderState = 'done';
                    // No scroll reset: a fresh page starts at the top anyway,
                    // and a live re-render (split-mode typing, a reload from
                    // disk) must keep the reader's place. Other files always
                    // get a full page load.
                }

                // Resolves when the latest render (incl. async math/diagrams)
                // is finished, or after a timeout; search and scroll-to-text
                // wait on it so they see the final DOM.
                function renderDone() { return hasRender ? MarkrawRender.whenDone() : Promise.resolve(); }

                // In-file search requests from Swift. Requests queue behind
                // renderDone(), so they can complete after a newer request
                // (e.g. a clear) was issued; `requestedSearch` is set
                // synchronously on arrival, and a superseded request returns
                // null instead of re-marking stale matches.
                //
                // `refresh` re-marks the same query after a live re-render
                // (split-mode typing): the active match keeps its index
                // (clamped to the new count) and nothing scrolls, so the
                // preview doesn't jump on every keystroke.
                let requestedSearch = '';
                async function requestSearch(q, refresh) {
                    requestedSearch = q;
                    await renderDone();
                    if (requestedSearch !== q) return null;
                    if (!q) { clearSearch(); return { count: 0, active: -1 }; }
                    return refresh ? searchInPage(q, Math.max(activeMatchIndex, 0)) : searchInPage(q);
                }
                async function requestSearchNavigation(direction) {
                    const q = requestedSearch;
                    await renderDone();
                    if (requestedSearch !== q) return null;
                    return direction === 'next' ? nextMatch() : prevMatch();
                }

                // Initial render
                \(renderCall(markdown: markdown, fileDir: fileDir, showFrontMatter: showFrontMatter));

                // --- In-file search ---
                let searchMatches = [];
                let activeMatchIndex = -1;

                function clearSearch() {
                    document.querySelectorAll('mark.search-hl').forEach(m => {
                        const parent = m.parentNode;
                        parent.replaceChild(document.createTextNode(m.textContent), m);
                        parent.normalize();
                    });
                    searchMatches = [];
                    activeMatchIndex = -1;
                }

                // Case- and diacritic-insensitive fold (mirrors Swift's
                // .caseInsensitive + .diacriticInsensitive, so preview and
                // editor agree on match counts). Folding changes lengths
                // ("á" → NFD "a"+mark → "a"), so alongside the folded string
                // we build a map from each folded UTF-16 index back to the
                // original index — never index the original with folded math.
                function foldWithMap(text) {
                    let folded = '';
                    const map = [];
                    let i = 0;
                    for (const ch of text) {
                        const f = ch.normalize('NFD').replace(/[\\u0300-\\u036f]/g, '').toLowerCase();
                        for (let k = 0; k < f.length; k++) map.push(i);
                        folded += f;
                        i += ch.length;
                    }
                    map.push(text.length); // one-past-the-end sentinel
                    return { folded, map };
                }

                // `keepIndex` (a refresh): make that match active, clamped,
                // without scrolling. Otherwise the first match, scrolled to.
                function searchInPage(query, keepIndex) {
                    clearSearch();
                    if (!query) return { count: 0, active: -1 };
                    const foldedQuery = foldWithMap(query).folded;
                    if (!foldedQuery) return { count: 0, active: -1 };

                    // Skips KaTeX's hidden MathML copy and diagram SVGs, so a
                    // word inside a formula counts once, as in the editor.
                    const textNodes = hasRender
                        ? MarkrawRender.searchableTextNodes(document.getElementById('content'))
                        : (function () {
                            const walker = document.createTreeWalker(document.getElementById('content'), NodeFilter.SHOW_TEXT);
                            const nodes = [];
                            while (walker.nextNode()) nodes.push(walker.currentNode);
                            return nodes;
                        })();

                    // Later nodes first, and ranges within a node applied
                    // back-to-front: surroundContents splits the node, so
                    // pending earlier indices stay valid.
                    textNodes.reverse().forEach(node => {
                        const { folded, map } = foldWithMap(node.textContent);
                        const ranges = [];
                        let idx = folded.indexOf(foldedQuery);
                        while (idx >= 0) {
                            const start = map[idx];
                            const end = map[idx + foldedQuery.length];
                            // end === start only for the degenerate case of a
                            // match entirely inside one char's folded expansion.
                            if (end > start) ranges.push([start, end]);
                            idx = folded.indexOf(foldedQuery, idx + foldedQuery.length);
                        }
                        ranges.reverse().forEach(([start, end]) => {
                            const range = document.createRange();
                            range.setStart(node, start);
                            range.setEnd(node, end);
                            const mark = document.createElement('mark');
                            mark.className = 'search-hl';
                            range.surroundContents(mark);
                        });
                    });

                    searchMatches = Array.from(document.querySelectorAll('mark.search-hl'));
                    if (searchMatches.length > 0) {
                        const refreshing = typeof keepIndex === 'number';
                        activeMatchIndex = refreshing ? Math.min(keepIndex, searchMatches.length - 1) : 0;
                        searchMatches[activeMatchIndex].classList.add('active');
                        if (!refreshing) {
                            searchMatches[activeMatchIndex].scrollIntoView({ behavior: 'smooth', block: 'center' });
                        }
                    }
                    return { count: searchMatches.length, active: activeMatchIndex };
                }

                function nextMatch() {
                    if (searchMatches.length === 0) return { count: 0, active: -1 };
                    searchMatches[activeMatchIndex]?.classList.remove('active');
                    activeMatchIndex = (activeMatchIndex + 1) % searchMatches.length;
                    searchMatches[activeMatchIndex].classList.add('active');
                    searchMatches[activeMatchIndex].scrollIntoView({ behavior: 'smooth', block: 'center' });
                    return { count: searchMatches.length, active: activeMatchIndex };
                }

                function prevMatch() {
                    if (searchMatches.length === 0) return { count: 0, active: -1 };
                    searchMatches[activeMatchIndex]?.classList.remove('active');
                    activeMatchIndex = (activeMatchIndex - 1 + searchMatches.length) % searchMatches.length;
                    searchMatches[activeMatchIndex].classList.add('active');
                    searchMatches[activeMatchIndex].scrollIntoView({ behavior: 'smooth', block: 'center' });
                    return { count: searchMatches.length, active: activeMatchIndex };
                }

                function currentMatchInfo() {
                    return { count: searchMatches.length, active: activeMatchIndex };
                }

                // Strip the markdown syntax that never appears in rendered text
                // (heading/list/quote markers, emphasis/code markers, link URLs)
                // and collapse whitespace, so a raw source line can be matched
                // against the rendered DOM text.
                function normalizeForMatch(s) {
                    return s.toLowerCase()
                        .replace(/!?\\[([^\\]]*)\\]\\([^)]*\\)/g, '$1') // [text](url) / ![alt](url) -> text/alt
                        .replace(/^\\s*(?:[>#*+\\-]\\s*|\\d+\\.\\s+)+/, '') // leading heading/quote/list markers
                        .replace(/[*_`~]/g, '')                       // inline emphasis / code markers
                        .replace(/\\s+/g, ' ')
                        .trim();
                }

                // Scroll to the first rendered block whose text contains the
                // given source line (used when a global-search result is
                // clicked). We test block elements rather than raw text nodes so
                // a line broken up by inline formatting (bold/links/code) still
                // matches via the block's aggregate textContent. Matching is
                // markdown-normalized and case-insensitive; the block is centered
                // and briefly flashed to draw the eye.
                function scrollToText(text) {
                    const needle = normalizeForMatch(text || '');
                    if (!needle) return;
                    const content = document.getElementById('content');
                    const blocks = content.querySelectorAll(
                        'p, li, h1, h2, h3, h4, h5, h6, blockquote, pre, td, th, dt, dd');
                    for (const el of blocks) {
                        const elText = (hasRender ? MarkrawRender.searchableText(el) : el.textContent).toLowerCase().replace(/\\s+/g, ' ').trim();
                        if (elText.includes(needle)) {
                            el.scrollIntoView({ behavior: 'smooth', block: 'center' });
                            el.classList.remove('search-flash');
                            // Force reflow so re-adding the class restarts the animation.
                            void el.offsetWidth;
                            el.classList.add('search-flash');
                            return;
                        }
                    }
                }
            </script>
        </body>
        </html>
        """
    }
}
