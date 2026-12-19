// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Tab Bar View
// The tabs share the bar's width: when they don't all fit at their natural
// width, the widest ones narrow first (`ShrinkingTabsLayout`), down to
// `minTabWidth`; past that the bar scrolls sideways. So the bar never asks for
// more width than the window has (a plain HStack did, and pushed the sidebar off
// screen). The active tab is scrolled into view whenever it changes.

struct TabBarView: View {
    @EnvironmentObject var appState: AppState

    /// The narrowest a tab gets before the bar scrolls: the icon, a few letters
    /// of the name, the extension and the close button.
    static let minTabWidth: CGFloat = 120

    var body: some View {
        if !appState.tabs.isEmpty {
            // A horizontal ScrollView proposes no width to its content, so the
            // layout gets the bar's width from the GeometryReader instead.
            GeometryReader { geo in
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        ShrinkingTabsLayout(availableWidth: geo.size.width, minTabWidth: Self.minTabWidth) {
                            ForEach(appState.tabs) { tab in
                                TabItemView(tab: tab, isActive: tab.id == appState.activeTabID)
                                    .id(tab.id)
                            }
                        }
                    }
                    .onAppear { scrollToActive(proxy, animated: false) }
                    .onChange(of: appState.activeTabID) { _ in scrollToActive(proxy, animated: true) }
                    .onChange(of: appState.tabs.count) { _ in scrollToActive(proxy, animated: true) }
                }
            }
            .frame(height: 34)
            .background(Color(.windowBackgroundColor))
            .overlay(Divider(), alignment: .bottom)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("tab-bar")
        }
    }

    private func scrollToActive(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let id = appState.activeTabID else { return }
        // Deferred a tick so a tab that was just added has been laid out.
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) }
            } else {
                proxy.scrollTo(id)
            }
        }
    }
}

// MARK: - Shrinking Tabs Layout
// Lays the tabs out in a row. Each tab gets its natural width while they all
// fit in `availableWidth`; otherwise every tab wider than a common cap is
// narrowed to it, the cap chosen so the row fills the width exactly, but never
// below `minTabWidth` (then the row is wider than the bar, and it scrolls).

struct ShrinkingTabsLayout: Layout {
    var availableWidth: CGFloat
    var minTabWidth: CGFloat

    /// The width of each tab, in order. Pure, so it's unit-tested
    /// (`TabBarLayoutTests`).
    static func widths(natural: [CGFloat], available: CGFloat, minWidth: CGFloat) -> [CGFloat] {
        guard !natural.isEmpty, natural.reduce(0, +) > available else { return natural }
        // Fill from the narrowest: a tab narrower than its share keeps its
        // width and leaves the rest to the others; the first one wider than
        // its share sets the cap.
        var remaining = available
        var cap = available / CGFloat(natural.count)
        for (index, width) in natural.sorted().enumerated() {
            let share = remaining / CGFloat(natural.count - index)
            if width <= share {
                remaining -= width
            } else {
                cap = share
                break
            }
        }
        cap = max(cap, minWidth)
        return natural.map { min($0, cap) }
    }

    private func widths(of subviews: Subviews) -> [CGFloat] {
        Self.widths(
            natural: subviews.map { $0.sizeThatFits(.unspecified).width },
            available: availableWidth,
            minWidth: minTabWidth
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = proposal.height ?? subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: widths(of: subviews).reduce(0, +), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(of: subviews)) {
            subview.place(
                at: CGPoint(x: x, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: width, height: bounds.height)
            )
            x += width
        }
    }
}

// MARK: - Tab Item View
// Uses two SIBLING Buttons (not nested) to avoid SwiftUI gesture conflicts.

struct TabItemView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var favoritesStore: FavoritesStore
    @ObservedObject var tab: TabState
    let isActive: Bool
    @State private var isHovered = false

    /// A long file name is truncated at this width, so one tab can't fill the bar.
    static let maxTitleWidth: CGFloat = 200

    var body: some View {
        HStack(spacing: 0) {
            // Tab select button
            Button {
                appState.selectTab(tab)
            } label: {
                HStack(spacing: 6) {
                    // Orange dot for any tab with unsaved changes
                    if tab.content != tab.contentOnDisk {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                    } else {
                        Image(systemName: "doc.text")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Text(tab.fileURL.deletingPathExtension().lastPathComponent)
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: Self.maxTitleWidth, alignment: .leading)
                        .layoutPriority(-1)

                    Text("." + tab.fileURL.pathExtension)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .fixedSize()
                }
                .padding(.leading, 12)
                .padding(.trailing, 4)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tab-\(tab.fileURL.lastPathComponent)")

            // Close button — separate sibling, not nested
            Button {
                appState.closeTabWithCheck(tab)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.secondary)
                    .frame(width: 16, height: 16)
                    .background(isHovered ? Color.primary.opacity(0.08) : .clear)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .opacity(isHovered || isActive ? 1 : 0)
            .padding(.trailing, 8)
            .help("Close tab")
        }
        .frame(height: 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isActive ? Color(.controlBackgroundColor) : Color.clear)
        .overlay(
            Rectangle()
                .fill(isActive ? Color.accentColor : .clear)
                .frame(height: 2),
            alignment: .bottom
        )
        .overlay(
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1),
            alignment: .trailing
        )
        .onHover { isHovered = $0 }
        .contextMenu {
            if favoritesStore.isFavorite(tab.fileURL) {
                Button("Remove from Favorites") { favoritesStore.removeFavorite(tab.fileURL) }
            } else {
                Button("Add to Favorites") { favoritesStore.toggle(tab.fileURL) }
            }
            Divider()
            Button("Close") { appState.closeTabWithCheck(tab) }
            Button("Close Others") { appState.closeOtherTabs(tab) }
                .disabled(appState.tabs.count <= 1)
            Button("Close All") { appState.closeAllTabs() }
        }
        .help(tab.fileURL.path)
    }
}
