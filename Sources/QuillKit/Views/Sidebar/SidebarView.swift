import AppKit
import SwiftUI

struct SidebarToggleButton: View {
    @Binding var columnVisibility: NavigationSplitViewVisibility

    private var isHidden: Bool { columnVisibility == .detailOnly }

    var body: some View {
        Button {
            withAnimation { columnVisibility = isHidden ? .all : .detailOnly }
        } label: {
            Image(systemName: "sidebar.left")
        }
        .help(isHidden ? "Show Sidebar" : "Hide Sidebar")
        .accessibilityLabel(isHidden ? "Show Sidebar" : "Hide Sidebar")
    }
}

public struct SidebarView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var services: AppServices
    @State private var itemPendingDelete: PostItem? = nil
    @State private var deleteError: String? = nil

    @Binding private var columnVisibility: NavigationSplitViewVisibility
    @State private var isFullyOnScreen = true
    /// Finds the sidebar's own list for `focusSidebarList`.
    @State private var sidebarAnchor = NearestTableAnchor()

    public init(columnVisibility: Binding<NavigationSplitViewVisibility>) {
        _columnVisibility = columnVisibility
    }

    private var sectionSelection: Binding<SidebarSection> {
        Binding(
            get: { appState.selectedSection },
            set: { section in
                guard section != appState.selectedSection else { return }
                appState.switchSection(to: section) {
                    appState.selectedItem = nil
                    appState.selectedMedia = nil
                    appState.searchText = ""
                    appState.mediaSearchText = ""
                }
            }
        )
    }

    // A save replaces the cached post but not `selectedItem`, so rows match the selection by id.
    private var itemSelection: Binding<PostItem.ID?> {
        Binding(
            get: { appState.selectedItem?.id },
            set: { id in
                guard id != appState.selectedItem?.id else { return }
                appState.selectedItem = appState.filteredItems.first { $0.id == id }
            }
        )
    }

    /// The WKWebView keeps first responder across a row click, which leaves the selection drawn unemphasized.
    private func focusPostList() {
        guard appState.selectedSection != .media else { return }
        focusSidebarList()
    }

    private func focusSidebarList() {
        guard let window = NSApp.keyWindow, let table = sidebarAnchor.nearestTable() else { return }
        window.makeFirstResponder(table)
    }

    private func releaseSearchFocus() {
        guard let window = NSApp.keyWindow else { return }
        guard window.firstResponder is NSText || window.firstResponder is NSSearchField else { return }
        window.makeFirstResponder(nil)
    }

    private var searchBinding: Binding<String> {
        appState.selectedSection == .media ? $appState.mediaSearchText : $appState.searchText
    }

    private var searchPrompt: String {
        "Search \(appState.selectedSection.shortTitle)"
    }

    public var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 16) {
                SidebarSectionPicker(selection: sectionSelection)

                HStack(spacing: 6) {
                    SidebarSearchField(text: searchBinding, prompt: searchPrompt)
                        .frame(height: 24)
                    if appState.selectedSection == .posts || appState.selectedSection == .pages {
                        SidebarStatusFilterButton()
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)

            if appState.selectedSection != .media {
                postList
            } else {
                MediaSidebarSection()
            }
        }
        .toolbar(removing: .sidebarToggle)
        .background(SplitItemCollapseFix(behavior: .sidebar).frame(width: 0, height: 0))
        .background(NearestTableAnchorView(anchor: sidebarAnchor).frame(width: 0, height: 0))
        // Adding toolbar items while the column is still sliding in overflows them into a » menu.
        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).minX >= 0 } action: { isFullyOnScreen = $0 }
        .onChange(of: appState.selectedItem) { _, _ in
            releaseSearchFocus()
            focusPostList()
        }
        .onChange(of: appState.selectedSection) { _, _ in releaseSearchFocus() }
        .onChange(of: appState.mediaFilter) { _, _ in
            guard appState.selectedSection == .media else { return }
            releaseSearchFocus()
            focusSidebarList()
        }
        .onChange(of: appState.triggerRefresh) { _, newValue in
            guard newValue else { return }
            appState.triggerRefresh = false
            Task { await refresh() }
        }
        .toolbar {
            ToolbarItem {
                SidebarToggleButton(columnVisibility: $columnVisibility)
            }

            if isFullyOnScreen && columnVisibility != .detailOnly {
                ToolbarSpacer(.flexible)

                ToolbarItem {
                    Button {
                        Task { await refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .help("Refresh (\u{2318}R)")
                    .accessibilityLabel("Refresh")
                }

                ToolbarItem {
                    Menu {
                        Button("New Post", systemImage: "note.text.badge.plus") {
                            appState.createNewDraft(type: "post", draftStore: services.draftStore)
                        }
                        Button("New Page", systemImage: "book.badge.plus") {
                            appState.createNewDraft(type: "page", draftStore: services.draftStore)
                        }
                        Button("Upload Media\u{2026}", systemImage: "photo.badge.plus") {
                            appState.switchSection(to: .media) { appState.triggerMediaUpload = true }
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .help("New")
                    .accessibilityLabel("New")
                }
            }
        }
        .alert(
            "Confirm Delete",
            isPresented: Binding(
                get: { itemPendingDelete != nil },
                set: { if !$0 { itemPendingDelete = nil } }
            ),
            presenting: itemPendingDelete
        ) { item in
            Button("Cancel", role: .cancel) { itemPendingDelete = nil }
            Button(deleteActionLabel(for: item), role: .destructive) {
                let target = item
                itemPendingDelete = nil
                Task { await performDelete(target) }
            }
        } message: { item in
            Text(deleteMessage(for: item))
        }
        .alert(
            "Delete Failed",
            isPresented: Binding(
                get: { deleteError != nil },
                set: { if !$0 { deleteError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { deleteError = nil }
        } message: {
            Text(deleteError ?? "")
        }
        .task(id: appState.credentials) {
            guard appState.credentials != appState.lastLoadedCredentials else { return }
            await loadAllSections()
        }
        .task {
            guard !appState.hasCheckedForUpdate else { return }
            // Only latch hasCheckedForUpdate on success (whether or not an update was found),
            // mirroring lastLoadedCredentials above — a transient network failure should retry
            // on the next remount, not be silently skipped for the rest of the session. Using
            // `try?` here would collapse "checked, no update" and "check failed" into the same
            // nil result, so an explicit do/catch is needed to tell them apart.
            do {
                appState.updateAvailable = try await UpdateChecker.check()
                appState.hasCheckedForUpdate = true
            } catch {
                // Leave hasCheckedForUpdate false so a later remount retries.
            }
        }
    }

    private var postList: some View {
        let items = appState.filteredItems
        let selectedID = appState.selectedItem?.id
        let timeZone = appState.siteTimeZone ?? .current
        return List(selection: itemSelection) {
            if let update = appState.updateAvailable {
                updateRow(update)
            }
            if let error = appState.sectionListError {
                SidebarErrorRow(failure: error)
            }
            ForEach(items) { item in
                SidebarRow(item: item, isSelected: item.id == selectedID, timeZone: timeZone, itemPendingDelete: $itemPendingDelete)
                    .tag(item.id)
            }
        }
        .listStyle(.sidebar)
        .overlay {
            if items.isEmpty && appState.hasLoadedList && !appState.isLoadingList
                && appState.sectionListError == nil {
                SectionEmptyState(section: appState.selectedSection,
                                  statusFilter: appState.statusFilter,
                                  isSearching: !appState.searchText.isEmpty)
            } else if !appState.hasLoadedList || appState.isLoadingList {
                ProgressView().controlSize(.small)
            }
        }
    }

    private func updateRow(_ update: UpdateInfo) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.up.circle.fill")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Button("Quill \(update.version) available") {
                NSWorkspace.shared.open(update.url)
            }
            .buttonStyle(.link)
            Spacer()
            Button {
                UpdateChecker.dismiss(update.version)
                appState.updateAvailable = nil
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .help("Dismiss")
            .accessibilityLabel("Dismiss update notice")
        }
        .font(.subheadline)
        .padding(.vertical, 2)
    }

    private func loadAllSections() async {
        guard let creds = appState.credentials else {
            appState.isLoadingList = false
            appState.hasLoadedList = true
            return
        }
        appState.isLoadingList = true
        appState.listError = nil

        let client = WordPressClient(credentials: creds)
        let postsKey = "\(creds.siteKey) posts"
        let pagesKey = "\(creds.siteKey) pages"
        let postPages = ListPageCount.last(for: postsKey)
        let pagePages = ListPageCount.last(for: pagesKey)
        // Called on the client directly: a main-actor wrapper would wait for the window's first layout.
        async let posts = client.fetchAllPosts(expectedPages: postPages)
        async let pages = client.fetchAllPages(expectedPages: pagePages)
        // Clear taxonomy cache only when the WordPress site URL changes.
        // Clearing unconditionally on every launch defeats the 24-hour TTL.
        let siteKey = "TaxonomyCacheLastSiteURL"
        let currentSite = creds.siteURL.absoluteString
        if UserDefaults.standard.string(forKey: siteKey) != currentSite {
            try? services.taxonomyCache.clearAll()
            UserDefaults.standard.set(currentSite, forKey: siteKey)
        }
        try? services.autosaveStore.adoptUnsited(site: creds.siteKey)
        async let terms: Void = loadTaxonomies()
        appState.localDrafts = (try? services.draftStore.fetchAll()) ?? []
        do {
            appState.posts = try await posts
            appState.pages = try await pages
            ListPageCount.record(items: appState.posts.count, for: postsKey)
            ListPageCount.record(items: appState.pages.count, for: pagesKey)
            appState.hasLoadedList = true
            appState.isLoadingList = false
            await terms
            guard !Task.isCancelled else { return }
            appState.lastLoadedCredentials = creds
        } catch is CancellationError {
            appState.isLoadingList = false
        } catch {
            appState.listError = LoadFailure(error)
            appState.hasLoadedList = true
            appState.isLoadingList = false
        }
    }

    private func refresh() async {
        appState.editorReloadToken += 1
        if appState.credentials != appState.lastLoadedCredentials {
            if appState.selectedSection == .media { appState.mediaRefreshToken += 1 }
            await loadAllSections()
        } else {
            await loadCurrentSection()
        }
    }

    func loadCurrentSection() async {
        guard let creds = appState.credentials else { return }
        appState.isLoadingList = true
        appState.listError = nil

        let client = WordPressClient(credentials: creds)
        do {
            switch appState.selectedSection {
            case .posts:
                appState.posts = try await client.fetchAllPosts(expectedPages: ListPageCount.last(for: "\(creds.siteKey) posts"))
            case .pages:
                appState.pages = try await client.fetchAllPages(expectedPages: ListPageCount.last(for: "\(creds.siteKey) pages"))
            case .localDrafts:
                appState.localDrafts = (try? services.draftStore.fetchAll()) ?? []
            case .media:
                appState.mediaRefreshToken += 1
            }
            appState.hasLoadedList = true
            appState.isLoadingList = false
            await loadTaxonomies()
        } catch is CancellationError {
            appState.isLoadingList = false
        } catch {
            appState.listError = LoadFailure(error)
            appState.hasLoadedList = true
            appState.isLoadingList = false
        }
    }

    private func deleteActionLabel(for item: PostItem) -> String {
        switch item {
        case .remote: return "Move to Trash"
        case .local: return "Delete"
        }
    }

    private func deleteMessage(for item: PostItem) -> String {
        switch item {
        case .remote: return "\"\(item.title)\" will be moved to the WordPress Trash."
        case .local: return "\"\(item.title)\" will be permanently deleted."
        }
    }

    private func performDelete(_ item: PostItem) async {
        do {
            switch item {
            case .remote(let post):
                guard let creds = appState.credentials else { return }
                let client = WordPressClient(credentials: creds)
                if post.type == "page" {
                    try await client.trashPage(id: post.id)
                    appState.pages.removeAll { $0.id == post.id }
                } else {
                    try await client.trashPost(id: post.id)
                    appState.posts.removeAll { $0.id == post.id }
                }
            case .local(let draft):
                try services.draftStore.delete(id: draft.id)
                appState.localDrafts.removeAll { $0.id == draft.id }
            }
            if appState.selectedItem?.id == item.id {
                appState.selectedItem = nil
            }
        } catch {
            deleteError = error.localizedDescription
        }
    }

    /// Shows the cached terms at once, however old, and refetches the lists past their 24 hours.
    private func loadTaxonomies() async {
        let cache = services.taxonomyCache
        appState.categories = (try? cache.loadCategories()) ?? []
        appState.tags = (try? cache.loadTags()) ?? []
        await appState.refreshTaxonomies(cache: cache,
                                         categories: (try? cache.isCategoryStale()) != false,
                                         tags: (try? cache.isTagStale()) != false)
    }
}

/// A view of its own, so a selection change rebuilds the two rows it touches rather than the whole list.
private struct SidebarRow: View {
    let item: PostItem
    let isSelected: Bool
    let timeZone: TimeZone
    @Binding var itemPendingDelete: PostItem?

    var body: some View {
        PostListRow(item: item, timeZone: timeZone)
            .listRowBackground(ListSelectionBackground(isSelected: isSelected, cornerRadius: 8))
            .contextMenu {
                Button(role: .destructive) {
                    itemPendingDelete = item
                } label: {
                    switch item {
                    case .remote: Label("Move to Trash", systemImage: "trash")
                    case .local: Label("Delete Draft", systemImage: "trash")
                    }
                }
            }
    }
}

/// How many REST pages each list took last time, so the next load can ask for them together.
enum ListPageCount {
    private static let defaultsKey = "ListPageCounts"

    static func last(for key: String, defaults: UserDefaults = .standard) -> Int {
        max((defaults.dictionary(forKey: defaultsKey) as? [String: Int])?[key] ?? 1, 1)
    }

    static func record(items: Int, perPage: Int = 100, for key: String, defaults: UserDefaults = .standard) {
        var counts = defaults.dictionary(forKey: defaultsKey) as? [String: Int] ?? [:]
        let pages = max((items + perPage - 1) / perPage, 1)
        guard counts[key] != pages else { return }
        counts[key] = pages
        defaults.set(counts, forKey: defaultsKey)
    }
}

struct SidebarErrorRow: View {
    let failure: LoadFailure
    @EnvironmentObject private var appState: AppState
    @Environment(\.openSettings) private var openSettings

    nonisolated private static let capHeight = NSFont.preferredFont(forTextStyle: .subheadline).capHeight

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
                .imageScale(.large)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + Self.capHeight / 2 }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(failure.message)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Button("Retry") { appState.triggerRefresh = true }
                    if failure.needsSettings {
                        Button("Open Blog Settings…") { openSettings() }
                    }
                }
                .controlSize(.small)
            }
        }
        .font(.subheadline)
        .padding(.vertical, 6)
    }
}

/// In the sidebar it is plain text, since the masthead beside it carries the feather and the New Post button.
/// Media has no masthead, so its gallery passes `onUpload` and gets the feather, the hint and an Upload button.
struct SectionEmptyState: View {
    let section: SidebarSection
    var mediaFilter: MediaFilter = .all
    var statusFilter: PostStatusFilter = .all
    let isSearching: Bool
    var onUpload: (() -> Void)?

    private var isFiltered: Bool {
        (section == .media && mediaFilter != .all) || statusFilter != .all
    }

    private var message: String {
        if section == .media, mediaFilter != .all {
            return "No \(mediaFilter.title.lowercased())"
        }
        if statusFilter != .all {
            return "No \(statusFilter.title(in: section).lowercased()) \(section.shortTitle.lowercased())"
        }
        switch section {
        case .posts: return "No posts yet"
        case .pages: return "No pages yet"
        case .localDrafts: return "No drafts yet"
        case .media: return "No media yet"
        }
    }

    private var hint: String? {
        if section == .media, mediaFilter != .all {
            return "Choose All Media to see everything in your library"
        }
        if statusFilter != .all {
            return "Choose \(PostStatusFilter.all.title(in: section)) to see everything"
        }
        return section == .media ? "Images and files you upload to your site appear here" : nil
    }

    var body: some View {
        if isSearching {
            ContentUnavailableView.search
        } else if let onUpload {
            ContentUnavailableView {
                Label {
                    Text(message)
                } icon: {
                    QuillMark.emptyStateIcon
                }
            } description: {
                if let hint { Text(hint) }
            } actions: {
                if !isFiltered {
                    Button("Upload Media\u{2026}", action: onUpload)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .help("Upload Media (\u{2325}\u{2318}N)")
                }
            }
        } else {
            ContentUnavailableView {
                Text(message)
            } description: {
                if let hint { Text(hint) }
            }
        }
    }
}

/// Finds the table nearest a view placed in the sidebar: up from the anchor, the first ancestor
/// holding a table holds the sidebar's own list. Searching the whole window instead found the
/// Outline's list when that pane was open, and a sidebar click then focused a list that the
/// post load tears down, leaving no list focused and the new row grey.
final class NearestTableAnchor {
    weak var view: NSView?

    func nearestTable() -> NSTableView? {
        var ancestor = view?.superview
        while let current = ancestor {
            if let table = Self.firstTableView(in: current) { return table }
            ancestor = current.superview
        }
        return nil
    }

    private static func firstTableView(in view: NSView) -> NSTableView? {
        if let table = view as? NSTableView { return table }
        for sub in view.subviews {
            if let found = firstTableView(in: sub) { return found }
        }
        return nil
    }
}

struct NearestTableAnchorView: NSViewRepresentable {
    let anchor: NearestTableAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        anchor.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        anchor.view = nsView
    }
}

