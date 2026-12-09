# 0032. Each window owns one preview web view, which SwiftUI's views only contain

- Status: accepted
- Date: 2026-12-09

## Context

Each `WKWebView` runs its page in a Web Content process of its own, alive
as long as the web view. A copy of Markraw 1.14.1 that had run for ten days
with one window in preview mode had five "Markraw Web Content" processes,
about 830 MB together, started on different days. In the unified log one
of them was the window's preview. WebKit still reported the other four as
live pages whose view was in no window (`PageClientImpl isViewVisible():
viewWindow 0x0`), with no `WebPageProxy::close`. The first was the preview
created at launch. WebKit's process cache and back/forward cache weren't
involved: the log says the process cache is off because process swapping
is off, and every tab switch kept its process ("Navigation within the same
non-HTTP(s) protocol").

`MarkdownWebView` was an `NSViewRepresentable` whose view was the
`WKWebView`. SwiftUI makes a new one each time the preview is rebuilt: view
mode changes, and the theme's `.id` in `ThemedWindowContent`. Markraw's own
code holds the web view only weakly (`TabState.webView`, the coordinator,
the navigation delegate), and `dismantleNSView` removes the script message
handlers. Most rebuilds in the log released their web view and process. In
the four cases above, something in AppKit or SwiftUI kept the replaced view
after it left the window, and the web view and its process with it.
Real-`WKWebView` tests of every rebuild path, of pending JavaScript calls,
of first responder and selection, and of PDF export didn't reproduce the
retention. In a real `WindowGroup` window in the test host, a closed window
stayed alive (held from `NSApplication`'s `_respondersWeAreNextFor` through
SwiftUI's `AppKitWindowController`), and its web view and process with it.
So which AppKit or SwiftUI path kept the four web views is unknown, and so
is when it happens.

## Decision

- `PreviewWebViewHost` (`Services/PreviewWebViewHost.swift`) owns a
  window's preview web view, its `PreviewSchemeHandler` and its script
  message handlers. `AppState.previewHost` holds it, and
  `MarkdownPreviewView` passes it to `MarkdownWebView` as `host`.
- `MarkdownWebView`'s view is a `PreviewContainerView`. `makeNSView` puts
  the host's web view into the new container (moving it out of the one it
  was in), and `dismantleNSView` takes it out. A replaced container that
  something keeps alive therefore holds no web view. A new coordinator
  starts with nothing loaded, so its first update loads the page into the
  same web view.
- The script message handlers are added once per web view, to a relay that
  holds the current coordinator weakly. A coordinator being dismantled
  leaves the web view's delegates alone when a newer view already uses
  them.
- When the window closes (`WindowRootView.onDisappear`),
  `AppState.windowDidClose()` calls `PreviewWebViewHost.tearDown()`, which
  takes the web view out of its container and releases it, even if
  something still holds the window. A preview still updated after that
  gets a new web view from the host instead of showing nothing.
- A `MarkdownWebView` without a host makes its own and tears it down when
  dismantled.
- `WebContentLifetimeTests` keeps every replaced preview view alive while
  switching view modes and themes, and checks that one web view is left. It
  also checks that tab switches reuse the web view, that closing the
  window releases it while the window's views are kept, that a preview
  still shown after that gets a new one, and that a view without a host
  releases its own. Before this change the first test had
  six live web views for one window.

## Alternatives

- Finding and fixing the retaining path in AppKit or SwiftUI. It isn't
  known, it isn't Markraw's code, and it can change with the OS. Owning the
  web view puts a bound on it whatever the path is.
- Loading `about:blank` in `dismantleNSView`. It frees the page's memory
  but keeps the process, and it does nothing when `dismantleNSView` isn't
  called.
- Killing a web view's process. There's no public API for it.

## Consequences

- One preview web view, and one Web Content process, per window, even with
  views kept by AppKit or SwiftUI. A PDF export still uses a web view of its
  own while it runs (`LiveWebViewPDFRenderer`; tests show it released after
  each export).
- In edit mode the window keeps its web view with the last page loaded
  (before, edit mode ended it), so returning to preview or split mode
  reuses it.
- A closed window that AppKit or SwiftUI keeps alive still keeps its
  `AppState` and views, but no web view or process.
