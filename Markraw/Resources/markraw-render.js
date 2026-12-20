// SPDX-License-Identifier: GPL-3.0-or-later
//
// Mermaid diagrams + LaTeX math for Markraw's rendered markdown, shared by the
// app page (inlined by HTMLRenderer) and the QuickLook extension (loaded with
// <script src>). Follows GitHub's syntax:
//
//   inline math   $…$  and  $`…`$      (also $$…$$ mid-line, display style)
//   block math    $$ … $$ on their own lines, and ```math fences
//   diagrams      ```mermaid fences
//   alerts        > [!NOTE] / [!TIP] / [!IMPORTANT] / [!WARNING] / [!CAUTION]
//
// `$…$` rules: the opening `$` can't be followed by whitespace; the closing
// `$` can't be preceded by whitespace or followed by a digit; `\$` is a
// literal dollar. So "costs $5 and $10" stays text.
//
// Parsing (marked) only emits placeholders — `.math` elements holding the
// escaped TeX and `pre.mermaid` holding the escaped diagram source. After the
// HTML is in the DOM, `render(root)` loads KaTeX / Mermaid on demand (only
// when the document actually contains math / a diagram) and renders them.
// The libraries are never inlined into ordinary pages: they're fetched from
// `config.assetBase` (the app's markraw-preview://assets host, or the
// QuickLook bundle's vendor/ folder), unless the page already defines them
// (an exported standalone HTML file inlines what it needs).
//
// The minimum OS is macOS 13.3 (Safari 16.4 WebKit): Mermaid's bundle uses
// ES2022 class static blocks, which older WebKit can't parse. Don't use
// syntax newer than that WebKit here — a syntax error in this file would
// take down the whole page.
(function (global) {
    'use strict';

    var config = {
        assetBase: 'markraw-preview://assets/',
        mermaidTheme: 'default',
        // Zoom controls on rendered diagrams (buttons on hover, pinch or
        // ⌘-scroll, drag, an expanded view). The app's page and its HTML
        // export turn it on; QuickLook leaves it off.
        diagramZoom: false
    };

    // Subtrees whose text isn't searchable prose: KaTeX's hidden MathML copy
    // (it would double every match inside a formula), diagram SVGs, and not-
    // yet-rendered placeholders (their text is about to be replaced).
    // Math whose rendering failed keeps its TeX visible, so it stays
    // searchable (like the editor, which searches the source).
    var SEARCH_SKIP = '.katex-mathml, svg, pre.mermaid, .mermaid-diagram, .mermaid-overlay, .math:not(.math-rendered):not(.math-failed)';
    // How long search/scroll wait on a render before going ahead anyway.
    var RENDER_WAIT_TIMEOUT_MS = 5000;

    function escapeHTML(s) {
        return String(s)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;');
    }

    function isSpace(ch) { return /\s/.test(ch); }

    // ---------------------------------------------------------------- loader

    var LIBS = {
        katex: {
            scripts: ['katex/katex.min.js'],
            styles: ['katex/katex.min.css'],
            ready: function () { return typeof global.katex !== 'undefined'; }
        },
        mermaid: {
            scripts: ['mermaid.min.js'],
            styles: [],
            ready: function () { return typeof global.mermaid !== 'undefined'; }
        }
    };
    var loading = {};

    function loadElement(tag, attrs) {
        return new Promise(function (resolve, reject) {
            var el = document.createElement(tag);
            Object.keys(attrs).forEach(function (k) { el[k] = attrs[k]; });
            el.onload = function () { resolve(); };
            el.onerror = function () {
                reject(new Error('Could not load ' + (attrs.src || attrs.href)));
            };
            document.head.appendChild(el);
        });
    }

    /// Resolves once library `name` is usable; loads it (once) if needed.
    function ensureLib(name) {
        var lib = LIBS[name];
        if (!lib) return Promise.reject(new Error('Unknown library ' + name));
        if (lib.ready()) return Promise.resolve();
        if (!loading[name]) {
            var base = config.assetBase;
            var styles = lib.styles.map(function (s) {
                return loadElement('link', { rel: 'stylesheet', href: base + s });
            });
            var scripts = lib.scripts.map(function (s) {
                return loadElement('script', { src: base + s });
            });
            loading[name] = Promise.all(styles.concat(scripts)).catch(function (err) {
                delete loading[name]; // allow a retry on the next render
                throw err;
            });
        }
        return loading[name];
    }

    // ----------------------------------------------------------- marked math

    var inlineMath = {
        name: 'markrawMath',
        level: 'inline',
        start: function (src) {
            var i = src.indexOf('$');
            return i < 0 ? undefined : i;
        },
        tokenizer: function (src) {
            if (src.charAt(0) !== '$') return undefined;
            var m;
            // $`…`$ — backtick-delimited, so the TeX may contain `$`.
            if ((m = /^\$(`+)([\s\S]+?)\1\$/.exec(src))) {
                return { type: 'markrawMath', raw: m[0], text: m[2].trim(), displayMode: false };
            }
            // $$…$$ mid-line: display style inside the paragraph.
            if ((m = /^\$\$((?:\\[\s\S]|[^\\$])+?)\$\$/.exec(src))) {
                if (!m[1].trim()) return undefined;
                return { type: 'markrawMath', raw: m[0], text: m[1].trim(), displayMode: true };
            }
            if (src.charAt(1) === '$') return undefined;
            // $…$ — content runs to the next unescaped `$`.
            if ((m = /^\$((?:\\[\s\S]|[^\\$])+)\$/.exec(src))) {
                var tex = m[1];
                var after = src.charAt(m[0].length);
                if (isSpace(tex.charAt(0)) || isSpace(tex.charAt(tex.length - 1))) return undefined;
                if (/[0-9]/.test(after)) return undefined;
                return { type: 'markrawMath', raw: m[0], text: tex, displayMode: false };
            }
            return undefined;
        },
        renderer: function (token) {
            return '<span class="math ' + (token.displayMode ? 'math-display' : 'math-inline') + '">'
                + escapeHTML(token.text) + '</span>';
        }
    };

    var blockMath = {
        name: 'markrawMathBlock',
        level: 'block',
        start: function (src) {
            var m = /^ {0,3}\$\$/m.exec(src);
            return m ? m.index : undefined;
        },
        tokenizer: function (src) {
            // $$ starting a line, closed by $$ ending a line; the TeX may
            // span lines but not a blank one (so a stray $$ can't swallow
            // the rest of the document). TOCItem.mathBlockEnd mirrors this.
            var m = /^ {0,3}\$\$((?:\\[\s\S]|[^\\$\n]|\n(?![ \t]*\n))+?)\$\$[ \t]*(?:\n+|$)/.exec(src);
            if (!m || !m[1].trim()) return undefined;
            return { type: 'markrawMathBlock', raw: m[0], text: m[1].trim() };
        },
        renderer: function (token) {
            return '<div class="math math-display">' + escapeHTML(token.text) + '</div>\n';
        }
    };

    // --------------------------------------------------------- GitHub alerts
    //
    // `> [!NOTE]` … blockquotes become GitHub's alert markup (styled by the
    // bundled github-markdown.css). GitHub's rules: the marker is alone on the
    // blockquote's first line (trailing whitespace allowed), the type is
    // case-insensitive, the alert needs a body, an unknown type or text after
    // the marker leaves a plain blockquote, and only top-level blockquotes
    // convert (not ones nested in a blockquote or a list). Titles stay English,
    // as on GitHub.
    //
    // Icons: GitHub Primer Octicons (16px info, light-bulb, report, alert,
    // stop), MIT License, Copyright (c) GitHub Inc.

    var ALERTS = {
        note: { title: 'Note', icon: 'info', path: 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z' },
        tip: { title: 'Tip', icon: 'light-bulb', path: 'M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.223.264.47.556.673.848.284.411.537.896.621 1.49a.75.75 0 0 1-1.484.211c-.04-.282-.163-.547-.37-.847a8.456 8.456 0 0 0-.542-.68c-.084-.1-.173-.205-.268-.32C3.201 7.75 2.5 6.766 2.5 5.25 2.5 2.31 4.863 0 8 0s5.5 2.31 5.5 5.25c0 1.516-.701 2.5-1.328 3.259-.095.115-.184.22-.268.319-.207.245-.383.453-.541.681-.208.3-.33.565-.37.847a.751.751 0 0 1-1.485-.212c.084-.593.337-1.078.621-1.489.203-.292.45-.584.673-.848.075-.088.147-.173.213-.253.561-.679.985-1.32.985-2.304 0-2.06-1.637-3.75-4-3.75ZM5.75 12h4.5a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1 0-1.5ZM6 15.25a.75.75 0 0 1 .75-.75h2.5a.75.75 0 0 1 0 1.5h-2.5a.75.75 0 0 1-.75-.75Z' },
        important: { title: 'Important', icon: 'report', path: 'M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25Zm1.75-.25a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z' },
        warning: { title: 'Warning', icon: 'alert', path: 'M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z' },
        caution: { title: 'Caution', icon: 'stop', path: 'M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z' }
    };
    // The marker line: `[!TYPE]`, then only whitespace up to the line end.
    var ALERT_MARKER = /^ {0,3}\[!([A-Za-z]+)\][ \t]*(?:\n|$)/;
    // The marker as marked rendered it at the start of the first paragraph
    // (a trailing double space becomes <br>).
    var ALERT_MARKER_HTML = /^<p> {0,3}\[![A-Za-z]+\][ \t]*(?:<br>)?\s*/;

    /// The alert type of a top-level blockquote token, or undefined.
    function alertType(token) {
        var first = token.tokens && token.tokens[0];
        if (!first || first.type !== 'paragraph') return undefined;
        var m = ALERT_MARKER.exec(first.text);
        if (!m) return undefined;
        var type = m[1].toLowerCase();
        if (!ALERTS.hasOwnProperty(type)) return undefined;
        // An alert needs a body: more text in the paragraph, or more blocks.
        var hasBody = first.text.slice(m[0].length).trim() !== ''
            || token.tokens.slice(1).some(function (t) { return t.type !== 'space'; });
        return hasBody ? type : undefined;
    }

    function renderAlert(type, bodyHTML) {
        var a = ALERTS[type];
        return '<div class="markdown-alert markdown-alert-' + type + '">'
            + '<p class="markdown-alert-title"><svg class="octicon octicon-' + a.icon + ' mr-2"'
            + ' viewBox="0 0 16 16" version="1.1" width="16" height="16" aria-hidden="true">'
            + '<path d="' + a.path + '"></path></svg>' + a.title + '</p>\n'
            + bodyHTML + '</div>\n';
    }

    /// Register the math syntax, the mermaid/math fences and GitHub alerts
    /// with `marked`. Call after marked.setOptions (which replaces the renderer).
    function install(marked) {
        marked.use({
            extensions: [blockMath, inlineMath],
            hooks: {
                // Only the top-level token list reaches this hook, which is
                // what keeps nested blockquotes from converting.
                processAllTokens: function (tokens) {
                    tokens.forEach(function (t) {
                        if (t.type === 'blockquote') t.markrawAlert = alertType(t);
                    });
                    return tokens;
                }
            },
            renderer: {
                blockquote: function (token) {
                    if (!token.markrawAlert) return false;
                    var body = this.parser.parse(token.tokens);
                    // Drop the marker (and its paragraph, if it was alone).
                    // If marked rendered it as something else (say, a link
                    // to a `[!note]: …` definition), stay a blockquote.
                    if (!ALERT_MARKER_HTML.test(body)) return false;
                    body = body.replace(ALERT_MARKER_HTML, '<p>').replace(/^<p><\/p>\n?/, '');
                    return renderAlert(token.markrawAlert, body);
                },
                code: function (token) {
                    var lang = ((token.lang || '').match(/^\S*/) || [''])[0].toLowerCase();
                    if (lang === 'mermaid') {
                        // No <code>, so highlight.js leaves it alone.
                        return '<pre class="mermaid">' + escapeHTML(token.text) + '</pre>\n';
                    }
                    if (lang === 'math') {
                        return '<div class="math math-display">' + escapeHTML(token.text) + '</div>\n';
                    }
                    return false; // everything else: marked's default
                }
            }
        });
        injectStyles();
    }

    function injectStyles() {
        if (document.getElementById('markraw-render-style')) return;
        var style = document.createElement('style');
        style.id = 'markraw-render-style';
        style.textContent = [
            '.markdown-body .math-display { display: block; overflow-x: auto; overflow-y: hidden; }',
            '.markdown-body div.math-display { margin: 0 0 16px; }',
            '.markdown-body .math-display .katex-display { margin: 0.5em 0; }',
            '.markdown-body .mermaid-diagram { margin: 0 0 16px; text-align: center; overflow-x: auto; }',
            '.markdown-body .mermaid-diagram svg:not(.mermaid-icon) { max-width: 100%; height: auto; }',
            '.markdown-body .mermaid-diagram.mermaid-stale { opacity: 0.6; }',
            '.markdown-body .mermaid-error { margin: 0 0 16px; padding: 8px 12px; border-radius: 6px;',
            '  border: 1px solid rgba(207, 34, 46, 0.45); background: rgba(207, 34, 46, 0.08); }',
            '.markdown-body .mermaid-error-title { font-weight: 600; color: #cf222e; }',
            '@media print { .markdown-body .mermaid-diagram, .markdown-body .math-display { break-inside: avoid; } }'
        ].concat(ZOOM_CSS).join('\n');
        document.head.appendChild(style);
    }

    // ---------------------------------------------------------- diagram zoom
    //
    // With config.diagramZoom, each rendered diagram's SVG sits in a canvas
    // inside a viewport that clips it: `.mermaid-diagram > .mermaid-viewport
    // > .mermaid-canvas > svg`, plus a toolbar shown on hover (zoom in, zoom
    // out, reset, expand). Zooming is a CSS transform on the canvas, so the
    // page's layout never moves and the SVG stays sharp. In the box: the
    // buttons, a pinch on the trackpad (WebKit's gesture events) or ⌘-scroll
    // (a pinch arrives as ctrl-wheel in other browsers) zoom around the
    // pointer, and a zoomed diagram can be dragged; a plain scroll still
    // scrolls the page. Expand shows a copy of the diagram over the whole
    // window, fitted to it, where a plain scroll also pans; Esc closes it.
    // Print: no controls, no transform (the diagram prints as it lays out).

    var ZOOM_CSS = [
        '.markdown-body .mermaid-diagram.mermaid-zoomable { position: relative; overflow: visible; }',
        '.mermaid-viewport { position: relative; overflow: hidden; }',
        // A block, not inline-block: Mermaid's SVG is width="100%" (capped by
        // its max-width), and a percentage of a shrink-to-fit box resolves to
        // nothing, so the SVG fell back to 300px.
        '.mermaid-canvas { display: block; transform-origin: 0 0; }',
        '.mermaid-viewport.mermaid-zoomed { cursor: grab; }',
        '.mermaid-viewport.mermaid-dragging { cursor: grabbing; }',
        '.mermaid-toolbar { position: absolute; top: 6px; right: 6px; display: flex; gap: 2px; padding: 2px;',
        '  border-radius: 6px; border: 1px solid var(--borderColor-default, rgba(127, 127, 127, 0.3));',
        '  background: var(--bgColor-default, Canvas); opacity: 0; transition: opacity 0.12s; z-index: 1; }',
        '.mermaid-diagram:hover > .mermaid-toolbar, .mermaid-toolbar:focus-within { opacity: 1; }',
        '.mermaid-toolbar button { display: flex; align-items: center; justify-content: center;',
        '  width: 26px; height: 26px; padding: 0; margin: 0; border: 0; border-radius: 4px; background: transparent;',
        '  color: var(--fgColor-muted, GrayText); cursor: pointer; }',
        '.mermaid-toolbar button:hover { background: rgba(127, 127, 127, 0.16); color: var(--fgColor-default, CanvasText); }',
        '.mermaid-toolbar svg { width: 16px; height: 16px; }',
        '.mermaid-overlay { position: fixed; inset: 0; z-index: 2147483000; margin: 0 !important; padding: 0 !important;',
        '  max-width: none !important; width: auto !important; }',
        '.mermaid-overlay .mermaid-viewport { position: absolute; inset: 0; cursor: grab; }',
        '.mermaid-overlay .mermaid-canvas { position: absolute; left: 0; top: 0; }',
        '.mermaid-overlay .mermaid-canvas svg { max-width: none !important; }',
        '.mermaid-overlay .mermaid-toolbar { opacity: 1; top: 12px; right: 12px; }',
        '@media print { .mermaid-toolbar, .mermaid-overlay { display: none !important; }',
        '  .mermaid-canvas { transform: none !important; } }'
    ];

    var ICONS = {
        zoomIn: '<path d="M8 3v10M3 8h10"/>',
        zoomOut: '<path d="M3 8h10"/>',
        reset: '<path d="M3.2 6.2A5 5 0 1 1 3 9.5"/><path d="M3 2.5v3.8h3.8"/>',
        expand: '<path d="M2.5 6V2.5H6M10 2.5h3.5V6M13.5 10v3.5H10M6 13.5H2.5V10"/>',
        close: '<path d="M4 4l8 8M12 4l-8 8"/>'
    };

    function toolbarButton(action, label, icon) {
        var button = document.createElement('button');
        button.type = 'button';
        button.className = 'mermaid-' + action;
        button.title = label;
        button.setAttribute('aria-label', label);
        button.innerHTML = '<svg class="mermaid-icon" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5"' +
            ' stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + icon + '</svg>';
        return button;
    }

    /// Zoom and pan for `canvas` inside `viewport`. `options`: minScale,
    /// maxScale, panAlways (drag even at the starting zoom), wheelPans (a
    /// plain scroll pans instead of scrolling the page).
    function makeZoomable(viewport, canvas, options) {
        var state = { s: 1, x: 0, y: 0 };
        var identity = { s: 1, x: 0, y: 0 };

        function isIdentity() { return state.s === 1 && state.x === 0 && state.y === 0; }

        function apply() {
            canvas.style.transform = isIdentity() ? '' :
                'translate(' + state.x + 'px, ' + state.y + 'px) scale(' + state.s + ')';
            viewport.classList.toggle('mermaid-zoomed', !isIdentity());
            viewport.dataset.zoom = String(Math.round(state.s * 1000) / 1000);
        }

        function set(next) {
            state = { s: next.s, x: next.x, y: next.y };
            apply();
        }

        /// Scale by `factor` keeping the point under (clientX, clientY) still.
        function zoomAt(factor, clientX, clientY) {
            var next = Math.min(options.maxScale, Math.max(options.minScale, state.s * factor));
            if (next === state.s) return;
            var rect = viewport.getBoundingClientRect();
            var px = clientX - rect.left - canvas.offsetLeft;
            var py = clientY - rect.top - canvas.offsetTop;
            var k = next / state.s;
            set({ s: next, x: px - (px - state.x) * k, y: py - (py - state.y) * k });
        }

        function zoomCenter(factor) {
            var rect = viewport.getBoundingClientRect();
            zoomAt(factor, rect.left + rect.width / 2, rect.top + rect.height / 2);
        }

        viewport.addEventListener('wheel', function (e) {
            if (e.ctrlKey || e.metaKey) {
                e.preventDefault();
                zoomAt(Math.exp(-e.deltaY * 0.01), e.clientX, e.clientY);
            } else if (options.wheelPans) {
                e.preventDefault();
                set({ s: state.s, x: state.x - e.deltaX, y: state.y - e.deltaY });
            }
        }, { passive: false });

        // A trackpad pinch in WebKit: gesturestart/change with a cumulative scale.
        var gestureStart = 1;
        viewport.addEventListener('gesturestart', function (e) {
            e.preventDefault();
            gestureStart = state.s;
        });
        viewport.addEventListener('gesturechange', function (e) {
            e.preventDefault();
            zoomAt(gestureStart * e.scale / state.s, e.clientX, e.clientY);
        });
        viewport.addEventListener('gestureend', function (e) { e.preventDefault(); });

        var drag = null;
        viewport.addEventListener('pointerdown', function (e) {
            if (e.button !== 0 || (!options.panAlways && isIdentity())) return;
            drag = { id: e.pointerId, x: e.clientX, y: e.clientY };
            try { viewport.setPointerCapture(e.pointerId); } catch (err) { /* not an active pointer */ }
            viewport.classList.add('mermaid-dragging');
            e.preventDefault();
        });
        viewport.addEventListener('pointermove', function (e) {
            if (!drag || e.pointerId !== drag.id) return;
            var dx = e.clientX - drag.x, dy = e.clientY - drag.y;
            drag.x = e.clientX;
            drag.y = e.clientY;
            set({ s: state.s, x: state.x + dx, y: state.y + dy });
        });
        function endDrag(e) {
            if (!drag || e.pointerId !== drag.id) return;
            drag = null;
            viewport.classList.remove('mermaid-dragging');
        }
        viewport.addEventListener('pointerup', endDrag);
        viewport.addEventListener('pointercancel', endDrag);

        apply();
        return {
            get: function () { return { s: state.s, x: state.x, y: state.y }; },
            set: set,
            reset: function () { set(identity); },
            zoomIn: function () { zoomCenter(1.25); },
            zoomOut: function () { zoomCenter(1 / 1.25); },
            zoomAt: zoomAt
        };
    }

    /// Wraps a rendered diagram's SVG for zooming and adds its toolbar.
    function addZoomControls(div) {
        var svg = div.querySelector('svg');
        if (!svg) return;
        var viewport = document.createElement('div');
        viewport.className = 'mermaid-viewport';
        var canvas = document.createElement('div');
        canvas.className = 'mermaid-canvas';
        div.insertBefore(viewport, svg);
        canvas.appendChild(svg);
        viewport.appendChild(canvas);
        div.classList.add('mermaid-zoomable');

        var zoom = makeZoomable(viewport, canvas, { minScale: 0.5, maxScale: 8, panAlways: false, wheelPans: false });
        div.markrawZoom = zoom;

        var toolbar = document.createElement('div');
        toolbar.className = 'mermaid-toolbar';
        var buttons = [
            [toolbarButton('zoom-in', 'Zoom in', ICONS.zoomIn), zoom.zoomIn],
            [toolbarButton('zoom-out', 'Zoom out', ICONS.zoomOut), zoom.zoomOut],
            [toolbarButton('zoom-reset', 'Reset zoom', ICONS.reset), zoom.reset],
            [toolbarButton('expand', 'Expand diagram', ICONS.expand), function (button) { openOverlay(svg, button); }]
        ];
        buttons.forEach(function (pair) {
            pair[0].addEventListener('click', function (e) {
                e.preventDefault();
                e.stopPropagation();
                pair[1](pair[0]);
            });
            toolbar.appendChild(pair[0]);
        });
        div.appendChild(toolbar);
    }

    /// Gives `node` the zoom `prev` had, when both show `source`.
    function carryZoom(prev, node, source) {
        node.markrawSource = source;
        if (!prev || prev.markrawSource !== source || !prev.markrawZoom || !node.markrawZoom) return;
        node.markrawZoom.set(prev.markrawZoom.get());
    }

    /// The first opaque background among the page's elements, for the
    /// expanded view (the theme's colors live on different elements in the
    /// app and in an exported file).
    function pageBackground() {
        var candidates = [document.getElementById('content'), document.body, document.documentElement];
        for (var i = 0; i < candidates.length; i++) {
            if (!candidates[i]) continue;
            var color = getComputedStyle(candidates[i]).backgroundColor;
            if (color && color !== 'transparent' && !/rgba\(.*,\s*0\)$/.test(color)) return color;
        }
        return 'Canvas';
    }

    var openOverlayState = null;

    /// Shows a copy of `svg` over the whole window, fitted to it.
    function openOverlay(svg, opener) {
        closeOverlay();
        var overlay = document.createElement('div');
        overlay.className = 'markdown-body mermaid-overlay';
        overlay.setAttribute('role', 'dialog');
        overlay.setAttribute('aria-modal', 'true');
        overlay.setAttribute('aria-label', 'Diagram');
        overlay.style.background = pageBackground();

        var viewport = document.createElement('div');
        viewport.className = 'mermaid-viewport';
        var canvas = document.createElement('div');
        canvas.className = 'mermaid-canvas';
        var copy = svg.cloneNode(true);
        var box = svg.viewBox && svg.viewBox.baseVal;
        var width = (box && box.width) || svg.getBoundingClientRect().width || 800;
        var height = (box && box.height) || svg.getBoundingClientRect().height || 600;
        copy.setAttribute('width', String(width));
        copy.setAttribute('height', String(height));
        copy.style.maxWidth = 'none';
        canvas.appendChild(copy);
        viewport.appendChild(canvas);
        overlay.appendChild(viewport);

        var zoom = makeZoomable(viewport, canvas, { minScale: 0.05, maxScale: 16, panAlways: true, wheelPans: true });
        function fit() {
            var w = viewport.clientWidth, h = viewport.clientHeight;
            var s = Math.min(w / width, h / height) * 0.92;
            zoom.set({ s: s, x: (w - width * s) / 2, y: (h - height * s) / 2 });
        }

        var toolbar = document.createElement('div');
        toolbar.className = 'mermaid-toolbar';
        var close = toolbarButton('close', 'Close', ICONS.close);
        [
            [toolbarButton('zoom-in', 'Zoom in', ICONS.zoomIn), zoom.zoomIn],
            [toolbarButton('zoom-out', 'Zoom out', ICONS.zoomOut), zoom.zoomOut],
            [toolbarButton('zoom-reset', 'Fit to window', ICONS.reset), fit],
            [close, closeOverlay]
        ].forEach(function (pair) {
            pair[0].addEventListener('click', function (e) {
                e.preventDefault();
                e.stopPropagation();
                pair[1]();
            });
            toolbar.appendChild(pair[0]);
        });
        overlay.appendChild(toolbar);

        function onKey(e) {
            if (e.key === 'Escape') {
                e.preventDefault();
                e.stopPropagation();
                closeOverlay();
            }
        }
        document.addEventListener('keydown', onKey, true);
        function onResize() { fit(); }
        window.addEventListener('resize', onResize);

        var root = document.documentElement;
        openOverlayState = {
            overlay: overlay, opener: opener, onKey: onKey, onResize: onResize,
            overflow: root.style.overflow, zoom: zoom
        };
        root.style.overflow = 'hidden';
        document.body.appendChild(overlay);
        fit();
        close.focus();
    }

    function closeOverlay() {
        var open = openOverlayState;
        if (!open) return;
        openOverlayState = null;
        document.removeEventListener('keydown', open.onKey, true);
        window.removeEventListener('resize', open.onResize);
        document.documentElement.style.overflow = open.overflow;
        open.overlay.remove();
        if (open.opener && open.opener.isConnected) open.opener.focus();
    }

    // ------------------------------------------------------------ rendering

    function renderMath(nodes) {
        nodes.forEach(function (el) {
            var display = el.classList.contains('math-display');
            try {
                global.katex.render(el.textContent, el, {
                    displayMode: display, throwOnError: false, trust: false
                });
            } catch (e) {
                // throwOnError:false reports TeX errors inline; anything that
                // still throws leaves the source visible (and searchable).
                el.classList.add('math-failed');
                return;
            }
            el.classList.add('math-rendered');
        });
    }

    // Rendered diagrams by source, so re-rendering a document (split-mode
    // typing) only renders diagrams that changed. Bounded, oldest first out.
    var diagramCache = new Map();
    var CACHE_LIMIT = 64;
    var mermaidInitialized = false;
    var mermaidQueue = Promise.resolve();
    var diagramSeq = 0;
    // The diagram nodes of the previous render, by position: shown (dimmed)
    // in place of a changed diagram until its new version is ready, so a
    // diagram being edited doesn't flash back to source on every keystroke.
    var previousDiagrams = [];

    function initMermaid() {
        if (mermaidInitialized) return;
        global.mermaid.initialize({
            startOnLoad: false,
            securityLevel: 'strict',
            theme: config.mermaidTheme,
            suppressErrorRendering: true
        });
        mermaidInitialized = true;
    }

    function cacheDiagram(source, entry) {
        diagramCache.delete(source);
        diagramCache.set(source, entry);
        if (diagramCache.size > CACHE_LIMIT) {
            diagramCache.delete(diagramCache.keys().next().value);
        }
    }

    function diagramNode(entry) {
        var div = document.createElement('div');
        if (entry.svg !== undefined) {
            div.className = 'mermaid-diagram';
            div.innerHTML = entry.svg;
            if (config.diagramZoom) addZoomControls(div);
        } else {
            div.className = 'mermaid-error';
            var title = document.createElement('div');
            title.className = 'mermaid-error-title';
            title.textContent = 'Mermaid syntax error';
            var msg = document.createElement('pre');
            msg.textContent = entry.error;
            div.appendChild(title);
            div.appendChild(msg);
        }
        return div;
    }

    /// Render `source` (serialized: mermaid.render isn't reentrant).
    function renderDiagram(source) {
        var job = mermaidQueue.then(function () {
            if (diagramCache.has(source)) return diagramCache.get(source);
            var id = 'markraw-mermaid-' + (++diagramSeq);
            return Promise.resolve()
                .then(function () { return global.mermaid.render(id, source); })
                .then(function (result) {
                    var entry = { svg: result.svg };
                    cacheDiagram(source, entry);
                    return entry;
                }, function (err) {
                    // Mermaid can leave its scratch element behind on failure.
                    var scratch = document.getElementById('d' + id);
                    if (scratch) scratch.remove();
                    var entry = { error: String((err && (err.message || err.str)) || err).trim() };
                    cacheDiagram(source, entry);
                    return entry;
                });
        });
        mermaidQueue = job.catch(function () {});
        return job;
    }

    /// Synchronously swaps in cached diagrams (no flicker), then renders the
    /// rest. `isCurrent()` is false once a newer render has replaced the DOM.
    function renderMermaid(nodes, isCurrent) {
        initMermaid();
        var pending = [];
        var current = [];
        nodes.forEach(function (pre, i) {
            var source = pre.textContent;
            var cached = diagramCache.get(source);
            if (cached) {
                var node = diagramNode(cached);
                pre.replaceWith(node);
                // The same diagram as before at this position (split-mode
                // typing elsewhere in the document): keep its zoom.
                carryZoom(previousDiagrams[i], node, source);
                current[i] = node;
                return;
            }
            var placeholder = pre;
            var prev = previousDiagrams[i];
            if (prev && prev.classList.contains('mermaid-diagram')) {
                placeholder = prev.cloneNode(true);
                placeholder.classList.add('mermaid-stale');
                pre.replaceWith(placeholder);
            }
            current[i] = placeholder;
            pending.push(renderDiagram(source).then(function (entry) {
                if (!isCurrent()) return;
                var node = diagramNode(entry);
                node.markrawSource = source;
                placeholder.replaceWith(node);
                current[i] = node;
            }));
        });
        previousDiagrams = current;
        return Promise.all(pending);
    }

    function withLib(name, fn) {
        if (LIBS[name].ready()) {
            try { return Promise.resolve(fn()); } catch (e) { return Promise.reject(e); }
        }
        return ensureLib(name).then(fn);
    }

    var generation = 0;
    var latest = Promise.resolve();

    /// Render the math and diagrams under `root` (call after every innerHTML
    /// update). Whatever can be done synchronously — math once KaTeX is
    /// loaded, cached diagrams — happens before this returns, so the next
    /// paint already shows it. Sets body[data-render-state] to "pending" /
    /// "done" for the PDF exporter.
    function render(root) {
        var gen = ++generation;
        var isCurrent = function () { return gen === generation; };
        document.body.dataset.renderState = 'pending';

        var jobs = [];
        var math = Array.prototype.slice.call(root.querySelectorAll('.math'));
        if (math.length) {
            jobs.push(withLib('katex', function () {
                if (isCurrent()) renderMath(math);
            }).catch(function (err) {
                // KaTeX didn't load: the TeX source stays, searchable.
                math.forEach(function (el) { el.classList.add('math-failed'); });
                throw err;
            }));
        }
        var diagrams = Array.prototype.slice.call(root.querySelectorAll('pre.mermaid'));
        if (diagrams.length) {
            jobs.push(withLib('mermaid', function () {
                if (isCurrent()) return renderMermaid(diagrams, isCurrent);
            }));
        } else {
            previousDiagrams = [];
        }

        var done = Promise.all(jobs.map(function (job) {
            return job.catch(function (err) {
                if (global.console) console.error('[markraw-render]', err);
            });
        })).then(function () {
            // KaTeX fonts are font-display:block — invisible until loaded —
            // so wait for them before declaring the page done (PDF capture).
            if (!math.length || !document.fonts) return;
            void root.offsetHeight; // style/layout so the font loads start
            return document.fonts.ready;
        }).then(function () {
            if (isCurrent()) document.body.dataset.renderState = 'done';
        });
        latest = done;
        return done;
    }

    /// Resolves once the most recent render (including any started while
    /// waiting) has finished — or after RENDER_WAIT_TIMEOUT_MS, so a hung
    /// render can't block search forever.
    function whenDone() {
        var timeout = new Promise(function (resolve) {
            setTimeout(resolve, RENDER_WAIT_TIMEOUT_MS);
        });
        return Promise.race([settled(), timeout]);
    }

    function settled() {
        var p = latest;
        return p.then(function () {
            return p === latest ? undefined : settled();
        });
    }

    /// `true` when `node` (an element) should be skipped by in-page search.
    function isSearchSkipped(el) {
        return el.nodeType === 1 && el.matches(SEARCH_SKIP);
    }

    /// Text nodes under `root` that search may match, skipping the subtrees
    /// above.
    function searchableTextNodes(root) {
        var walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
            acceptNode: function (node) {
                if (node.nodeType === 3) return NodeFilter.FILTER_ACCEPT;
                return isSearchSkipped(node) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_SKIP;
            }
        });
        var nodes = [];
        while (walker.nextNode()) nodes.push(walker.currentNode);
        return nodes;
    }

    /// textContent of `el` minus the skipped subtrees.
    function searchableText(el) {
        if (el.closest && el.closest(SEARCH_SKIP)) return '';
        return searchableTextNodes(el).map(function (n) { return n.nodeValue; }).join('');
    }

    global.MarkrawRender = {
        configure: function (opts) {
            Object.keys(opts || {}).forEach(function (k) { config[k] = opts[k]; });
        },
        install: install,
        render: render,
        whenDone: whenDone,
        ensureLib: ensureLib,
        searchableTextNodes: searchableTextNodes,
        searchableText: searchableText,
        closeDiagramOverlay: closeOverlay
    };
})(window);
