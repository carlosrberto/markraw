// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Browser View (activity bar + sidebar + detail)

struct BrowserView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    @State private var searchInFileQuery = ""
    @State private var searchNavigation: SearchNavigation = .idle
    @State private var matchCount: Int = 0
    @State private var activeMatchIndex: Int = -1
    @AppStorage("showTOC") private var showTOC = true
    @State private var sidebarWidth: CGFloat = 260

    var body: some View {
        HStack(spacing: 0) {
            ActivityBarView()

            if appState.isSidebarVisible {
                Divider()

                sidebarContent
                    .frame(width: sidebarWidth)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("sidebar")
                    .transition(.move(edge: .leading).combined(with: .opacity))

                DraggableDivider(width: $sidebarWidth, minWidth: 200, maxWidth: 400)
            }

            Divider()

            VStack(spacing: 0) {
                TabBarView()
                    .zIndex(1)

                detailContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay {
            if appState.showCommandPalette {
                QuickOpenView()
            }
        }
        // Invisible ⌘= alias for "Increase Font Size" so both ⌘+ and ⌘= zoom
        // in (browser/Preview convention). A menu item allows only one key
        // equivalent, so the alias lives here as a hidden shortcut.
        .background {
            Button("") { appState.increaseActiveFontSize() }
                .keyboardShortcut("=", modifiers: [.command])
                .disabled(appState.activeTab == nil)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .animation(.easeInOut(duration: 0.2), value: appState.isSidebarVisible)
        .toolbar {
            ToolbarItemGroup(placement: .automatic) {
                Picker("View Mode", selection: $appState.viewMode) {
                    ForEach(ViewMode.allCases, id: \.self) { mode in
                        Label(mode.label, systemImage: mode.icon)
                            .tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(appState.activeTab == nil)
                .help("Switch view mode (⌘ E)")
                .padding(.horizontal, 4)
            }

            ToolbarItem(placement: .automatic) {
                HStack(spacing: 6) {
                    Button {
                        appState.saveCurrentFile()
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "square.and.arrow.down")
                            if appState.hasUnsavedChanges {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 6, height: 6)
                                    .offset(x: 3, y: -3)
                            }
                        }
                    }
                    .disabled(!appState.hasUnsavedChanges)
                    .help("Save (⌘ S)")

                    Button { showTOC.toggle() } label: {
                        Image(systemName: "list.bullet.indent")
                    }
                    .disabled(appState.activeTab == nil)
                    .help("Toggle Table of Contents (⌘ ⇧ T)")


                    SearchInFileField(
                        query: $searchInFileQuery,
                        matchCount: matchCount,
                        activeMatchIndex: activeMatchIndex,
                        onNextMatch: { searchNavigation = SearchNavigation(direction: .next, token: searchNavigation.token + 1) },
                        onPrevMatch: { searchNavigation = SearchNavigation(direction: .prev, token: searchNavigation.token + 1) }
                    )
                        .disabled(appState.activeTab == nil)
                        .help("Search in file")
                }
                .padding(.horizontal, 6)
            }
        }
    }

    @ViewBuilder
    private var sidebarContent: some View {
        switch appState.activeSidebarPanel {
        case .explorer:
            SidebarView()
        case .search:
            GlobalSearchView()
        case .favorites:
            FavoritesPanelView()
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        if appState.selectedFileURL != nil {
            VStack(spacing: 0) {
                // Unsaved changes — no banner, handled in toolbar

                if let tab = appState.activeTab, tab.hasExternalChange {
                    ExternalChangeBanner(tab: tab)
                }

                HStack(spacing: 0) {
                    switch appState.viewMode {
                    case .preview:
                        MarkdownPreviewView(
                            themeColors: themeColors,
                            searchQuery: searchInFileQuery,
                            searchNavigation: searchNavigation,
                            onMatchUpdate: { count, active in
                                matchCount = count
                                activeMatchIndex = active
                            }
                        )

                    case .edit:
                        editView

                    case .split:
                        editView

                        Divider()

                        MarkdownPreviewView(
                            themeColors: themeColors,
                            searchQuery: searchInFileQuery,
                            searchNavigation: searchNavigation,
                            onMatchUpdate: { count, active in
                                matchCount = count
                                activeMatchIndex = active
                            }
                        )
                    }

                    if showTOC && !appState.tableOfContents.isEmpty && appState.viewMode != .edit {
                        Divider()
                        TOCView()
                            .frame(minWidth: 180, idealWidth: 250, maxWidth: 350)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: showTOC)
                .animation(.easeInOut(duration: 0.2), value: appState.tableOfContents.isEmpty)
            }
            .alert("Unsaved Changes", isPresented: $appState.showCloseTabAlert) {
                Button("Save and Close", role: nil) {
                    appState.savePendingTabsAndClose()
                }
                Button("Discard", role: .destructive) {
                    appState.discardPendingTabsAndClose()
                }
                Button("Cancel", role: .cancel) {
                    appState.cancelPendingClose()
                }
            } message: {
                // The quit guard's count + file names, so the prompt names the
                // file even when it isn't the one on screen.
                let unsaved = appState.pendingUnsavedCloseTabs
                Text(verbatim: AppDelegate.unsavedChangesMessage(
                    count: unsaved.count,
                    fileNames: unsaved.map { $0.fileURL.lastPathComponent }.joined(separator: ", ")
                ))
            }
            .alert("Unsaved Changes", isPresented: $appState.showRenameAlert) {
                Button("Save and Rename") {
                    appState.completeRenameForActiveFile(saveFirst: true)
                }
                Button("Discard and Rename", role: .destructive) {
                    appState.completeRenameForActiveFile(saveFirst: false)
                }
                Button("Cancel", role: .cancel) {
                    appState.cancelPendingRename()
                }
            } message: {
                Text("This file has unsaved changes. What would you like to do before renaming?")
            }
        } else {
            GeometryReader { geo in
                WelcomeView()
                    .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }

    @ViewBuilder
    private var editView: some View {
        MarkdownEditorView(
            text: Binding(
                get: { appState.selectedContent },
                set: { newValue in
                    appState.selectedContent = newValue
                    appState.checkUnsavedChanges()
                    appState.tableOfContents = TOCItem.extract(from: newValue)
                }
            ),
            searchQuery: searchInFileQuery,
            documentURL: appState.selectedFileURL,
            searchNavigation: searchNavigation,
            onMatchUpdate: { count, active in
                matchCount = count
                activeMatchIndex = active
            }
        )
    }
}

// MARK: - External Change Banner

/// Shown when the active tab's file changed on disk while it had unsaved edits.
/// Lets the user reload the disk version (discarding edits) or keep their edits.
struct ExternalChangeBanner: View {
    @ObservedObject var tab: TabState

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)

            Text("This file changed on disk while you had unsaved edits.")
                .font(.callout)

            Spacer()

            Button("Reload") {
                tab.reloadFromDisk()
            }
            .help("Discard your edits and load the version on disk")

            Button("Keep My Version") {
                tab.keepLocalVersion()
            }
            .help("Keep your edits; saving will overwrite the version on disk")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
        .overlay(alignment: .bottom) { Divider() }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

// MARK: - Draggable Divider for sidebar resize

struct DraggableDivider: View {
    @Binding var width: CGFloat
    let minWidth: CGFloat
    let maxWidth: CGFloat
    @State private var dragStartWidth: CGFloat?

    var body: some View {
        Rectangle()
            .fill(Color(.separatorColor).opacity(0.01))
            .frame(width: 3)
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        if dragStartWidth == nil { dragStartWidth = width }
                        let newWidth = (dragStartWidth ?? width) + value.translation.width
                        width = min(max(newWidth, minWidth), maxWidth)
                    }
                    .onEnded { _ in
                        dragStartWidth = nil
                    }
            )
    }
}
