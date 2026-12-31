import Combine
import Foundation
import SwiftUI

public enum SidebarSection: String, Hashable, CaseIterable {
    case posts = "Posts"
    case pages = "Pages"
    case localDrafts = "Local Drafts"
    case media = "Media"

    var icon: String {
        switch self {
        case .posts: return "doc.text"
        case .pages: return "doc.plaintext"
        case .localDrafts: return "pencil"
        case .media: return "photo"
        }
    }

    var shortTitle: String {
        switch self {
        case .posts: return "Posts"
        case .pages: return "Pages"
        case .localDrafts: return "Drafts"
        case .media: return "Media"
        }
    }
}

public enum PostStatusFilter: String, Hashable, CaseIterable {
    case all, publish, draft, future, pending, `private`

    func title(in section: SidebarSection) -> String {
        self == .all ? "All \(section.shortTitle)" : PostListRow.statusLabel(rawValue)
    }

    func matches(_ post: WPPost) -> Bool {
        self == .all || post.status == rawValue
    }
}

private extension WPPost {
    // `date` is the site's wall clock, which runs backwards when clocks go back.
    var publishSortKey: String { dateGmt.isEmpty ? date : dateGmt }
}

public enum PostItem: Identifiable, Hashable {
    case remote(WPPost)
    case local(LocalDraft)

    public var id: String {
        switch self {
        case .remote(let p): return "remote-\(p.id)"
        case .local(let d): return "local-\(d.id)"
        }
    }

    public var isRemote: Bool {
        if case .remote = self { return true }
        return false
    }

    public var isPage: Bool {
        switch self {
        case .remote(let p): return p.type == "page"
        case .local(let d): return d.type == "page"
        }
    }

    public var title: String {
        switch self {
        case .remote(let p): return p.title.rendered.isEmpty ? "Untitled" : p.title.decodedTitle
        case .local(let d): return d.title.isEmpty ? "Untitled" : d.title
        }
    }

    public var statusBadge: String {
        switch self {
        case .remote(let p): return p.status
        case .local(let d): return "local-\(d.type)"
        }
    }
}

public final class AppState: ObservableObject {
    @Published public var selectedSection: SidebarSection = .posts
    @Published public var selectedItem: PostItem?
    /// Mirrors `ContentView.detailContent`: the editor shows outside Media whenever an item is selected,
    /// and only once `PostEditorView` is on screen — onboarding can hold a selection (File → New Post)
    /// with no editor, and a trigger set then would stay `true` with nothing to clear it.
    public var editorIsMounted: Bool { editorOnScreen && selectedSection != .media && selectedItem != nil }
    /// Set by `PostEditorView` on appear and disappear.
    @Published public var editorOnScreen: Bool = false
    /// The open post has loaded into a ready editor (the loading cover is gone). Commands the page
    /// undoes on `setContent` — code view, the find bar — wait for it. Mirrored from PostEditorView.
    @Published public var editorContentReady: Bool = false
    @Published public var searchText: String = ""
    @Published private var postStatusFilter: PostStatusFilter = .all
    @Published private var pageStatusFilter: PostStatusFilter = .all
    @Published public var credentials: Credentials?
    /// Asked once per connection, the first time the Custom HTML sheet opens; nil until WordPress answers.
    @Published public var canPostUnfilteredHTML: Bool?
    @Published public var currentUserID: Int?
    @Published public var siteName: String?
    @Published public var siteIcon: NSImage?
    /// The site's timezone, which Post Settings shows dates in, as Gutenberg does; nil until the site says.
    @Published public var siteTimeZone: TimeZone?
    @Published public var confirmedMissed: Set<MissedKey> = []
    private var checkedMissed: Set<MissedKey> = []

    @Published public var posts: [WPPost] = []
    @Published public var pages: [WPPost] = []
    @Published public var localDrafts: [LocalDraft] = []
    @Published private var categoriesStorage: [WPCategory] = []
    @Published private var tagsStorage: [WPTag] = []

    // Sorted on assignment so PostSettingsPanel never sorts per render — see docs/gotchas.md.
    public var categories: [WPCategory] {
        get { categoriesStorage }
        set { categoriesStorage = newValue.sortedByName() }
    }

    public var tags: [WPTag] {
        get { tagsStorage }
        set { tagsStorage = newValue.sortedByName() }
    }

    @Published public var isLoadingList: Bool = true
    @Published public var hasLoadedList: Bool = false
    @Published public var listError: LoadFailure?
    // Set only after a successful loadAllSections() — lets SidebarView skip
    // refetching everything when it remounts (sidebar hide/show) with unchanged credentials.
    @Published public var lastLoadedCredentials: Credentials?
    @Published public var hasCheckedForUpdate: Bool = false

    @Published public var mediaItems: [WPMedia] = []
    @Published public var selectedMedia: WPMedia?
    @Published public var isLoadingMedia: Bool = true
    @Published public var hasLoadedMedia: Bool = false
    @Published public var mediaError: LoadFailure?

    @Published public var aiSettings: AISettings?
    @Published public var triggerMediaUpload: Bool = false
    @Published public var mediaFilter: MediaFilter = .all
    @Published public var mediaSearchText: String = ""
    @Published public var mediaRefreshToken: Int = 0
    @Published public var isMediaInspectorOpen: Bool = false
    @Published public var inspectorCloseToken: Int = 0
    @Published public var triggerShowMediaDetails: Bool = false
    @Published public var triggerFindBar: Bool = false
    @Published public var triggerMoveBlockUp: Bool = false
    @Published public var triggerMoveBlockDown: Bool = false
    /// The Outline list holds keyboard focus: ⌃⌘↑/↓ move its selected row.
    @Published public var outlineHasFocus: Bool = false
    /// The focused Outline list has a heading selected whose section can move that way:
    /// Edit → Move → Section Up / Down (⇧⌃⌘↑/↓) apply.
    @Published public var outlineSectionMoveUpEnabled: Bool = false
    @Published public var outlineSectionMoveDownEnabled: Bool = false
    @Published public var triggerMoveSectionUp: Bool = false
    @Published public var triggerMoveSectionDown: Bool = false
    /// The sidebar column, shared by the split view, the toolbar's sidebar button and View → Show/Hide Sidebar.
    @Published public var sidebarVisibility: NavigationSplitViewVisibility = .all
    /// Post Settings is the pane showing: the View menu says Hide Post Settings. Mirrored from PostEditorView.
    @Published public var postSettingsShowing: Bool = false
    @Published public var triggerTogglePostSettings: Bool = false
    /// The open post is in code view: the View menu says Hide Code View. Mirrored from the editor page.
    @Published public var editorInCodeView: Bool = false
    @Published public var triggerToggleCodeView: Bool = false
    @Published public var triggerFindNext: Bool = false
    @Published public var triggerFindPrevious: Bool = false
    /// ⌃⌘O would close the pane (it has focus, or nothing to focus): the View menu says Hide.
    @Published public var outlineToggleCloses: Bool = false
    @Published public var triggerToggleOutline: Bool = false
    @Published public var triggerPasteMarkdown: Bool = false
    @Published public var triggerSave: Bool = false
    @Published public var triggerPublish: Bool = false
    @Published public var triggerPreview: Bool = false
    @Published public var triggerRevert: Bool = false
    @Published public var triggerRefresh: Bool = false
    @Published public var editorReloadToken: Int = 0

    // Mirrored from PostEditorView so the File menu can enable its items; the editor is
    // the only writer.
    @Published public var editorIsDirty: Bool = false
    @Published public var editorIsSaving: Bool = false
    @Published public var editorPreviewShowsEdits: Bool = true
    @Published public var editorPublishTitle: String = "Publish"
    @Published public var updateAvailable: UpdateInfo?

    // Registered by the open editor; awaited before Quill quits and before the site changes.
    var persistOpenPost: (owner: UUID, run: @MainActor () async -> Void)?

    public var aiEnabled: Bool {
        guard let settings = aiSettings, !settings.apiKey.isEmpty else { return false }
        return true
    }

    public init() {
        aiSettings = try? AISettingsStore.load()
    }

    // Without a model list every AI call falls back to no thinking, so it's fetched as soon as there's a key.
    @MainActor public func loadAIModelsIfNeeded(
        fetch: (String) async throws -> [AIModelInfo] = { try await AnthropicClient(apiKey: $0).listModels() },
        save: (AISettings) throws -> Void = { try AISettingsStore.save($0) }
    ) async {
        guard let settings = aiSettings, !settings.apiKey.isEmpty, settings.models.isEmpty,
              let models = try? await fetch(settings.apiKey),
              let current = aiSettings, current.apiKey == settings.apiKey, current.models.isEmpty else { return }
        let next = current.applyingFetchedModels(models).0
        aiSettings = next
        try? save(next)
    }

    private var categoryRefresh: (site: String, task: Task<Void, Never>)?
    private var tagRefresh: (site: String, task: Task<Void, Never>)?

    /// The sidebar, an opening post and Post Settings can all ask at once; they share one fetch per site.
    @MainActor func refreshCategories(
        cache: TaxonomyCache,
        fetch: @escaping @MainActor (Credentials) async throws -> [WPCategory] = { try await WordPressClient(credentials: $0).fetchAllCategories() }
    ) async {
        await refreshOnce(\.categoryRefresh) { creds in
            guard let categories = try? await fetch(creds), self.credentials?.siteKey == creds.siteKey else { return }
            try? cache.saveCategories(categories)
            self.categories = categories
        }
    }

    @MainActor func refreshTags(
        cache: TaxonomyCache,
        fetch: @escaping @MainActor (Credentials) async throws -> [WPTag] = { try await WordPressClient(credentials: $0).fetchAllTags() }
    ) async {
        await refreshOnce(\.tagRefresh) { creds in
            guard let tags = try? await fetch(creds), self.credentials?.siteKey == creds.siteKey else { return }
            try? cache.saveTags(tags)
            self.tags = tags
        }
    }

    @MainActor func refreshTaxonomies(cache: TaxonomyCache, categories: Bool = true, tags: Bool = true) async {
        let categoryTask = categories ? Task { @MainActor in await self.refreshCategories(cache: cache) } : nil
        let tagTask = tags ? Task { @MainActor in await self.refreshTags(cache: cache) } : nil
        await categoryTask?.value
        await tagTask?.value
    }

    @MainActor private func refreshOnce(
        _ slot: ReferenceWritableKeyPath<AppState, (site: String, task: Task<Void, Never>)?>,
        _ work: @escaping @MainActor (Credentials) async -> Void
    ) async {
        guard let creds = credentials else { return }
        if let running = self[keyPath: slot], running.site == creds.siteKey { return await running.task.value }
        let task = Task { @MainActor in
            await work(creds)
            if self[keyPath: slot]?.site == creds.siteKey { self[keyPath: slot] = nil }
        }
        self[keyPath: slot] = (creds.siteKey, task)
        await task.value
    }

    // The open post is saved while the old site is still current, so its stash is keyed to that site.
    @MainActor public func connect(_ newCredentials: Credentials) async {
        if let current = credentials, current.siteKey != newCredentials.siteKey {
            await persistOpenPost?.run()
            selectedItem = nil
            posts = []
            pages = []
            // Until the sidebar's reload starts, the emptied lists would read as an empty site.
            isLoadingList = true
            mediaItems = []
            selectedMedia = nil
            siteName = nil
            siteIcon = nil
            confirmedMissed = []
            checkedMissed = []
        }
        credentials = newCredentials
        canPostUnfilteredHTML = nil
        currentUserID = nil
    }

    @MainActor public func loadUnfilteredHTMLCapability() async {
        guard canPostUnfilteredHTML == nil, let creds = credentials else { return }
        let user = try? await WordPressClient(credentials: creds).currentUser()
        guard credentials == creds else { return }
        canPostUnfilteredHTML = user?.canPostUnfilteredHTML
        currentUserID = user?.id
    }

    // A failed icon download keeps the old icon under its old URL, so the next refresh tries the new one again.
    @MainActor public func refreshSiteProfile(
        store: SiteProfileStore = SiteProfileStore(),
        fetch: (Credentials) async throws -> SiteProfile = { try await WordPressClient(credentials: $0).fetchSiteProfile() },
        loadIcon: (URL) async -> Data? = { await SiteDiscovery().loadIconData($0) }
    ) async {
        guard let creds = credentials else { return }
        let key = creds.siteKey
        let stored = store.profile(for: key)
        show(stored)
        var fetched: SiteProfile
        do { fetched = try await fetch(creds) } catch { return }
        if let url = fetched.iconURL {
            if url == stored?.iconURL, let data = stored?.iconData {
                fetched.iconData = data
            } else if let data = await loadIcon(url), NSImage(data: data) != nil {
                fetched.iconData = data
            } else {
                fetched.iconURL = stored?.iconURL
                fetched.iconData = stored?.iconData
            }
        }
        guard credentials?.siteKey == key else { return }
        show(fetched)
        try? store.setProfile(fetched, for: key)
    }

    @MainActor private func show(_ profile: SiteProfile?) {
        siteName = profile?.name
        siteIcon = profile?.iconData.flatMap(NSImage.init(data:))
        siteTimeZone = profile?.timeZone
    }

    // The list isn't refreshed on a timer, so a post WP-Cron published on time still reads "future" until it's fetched.
    @MainActor public func confirmMissedSchedules(
        now: Date = .now,
        fetch: @escaping @MainActor (Credentials, WPPost) async throws -> WPPost = { creds, post in
            let client = WordPressClient(credentials: creds)
            return post.type == "page" ? try await client.fetchPage(id: post.id) : try await client.fetchPost(id: post.id)
        }
    ) async {
        guard let creds = credentials else { return }
        let listed = posts + pages
        var checks: [Task<Void, Never>] = []
        for key in Masthead.missedCandidates(posts: listed, now: now) where !checkedMissed.contains(key) {
            guard let post = listed.first(where: { $0.id == key.id }) else { continue }
            checkedMissed.insert(key)
            checks.append(Task { @MainActor in await self.confirmMiss(key, of: post, on: creds, fetch: fetch) })
        }
        for check in checks { await check.value }
    }

    // Unstructured, so it finishes even when the view task that started it is replaced; the replacement skips checked keys.
    @MainActor private func confirmMiss(_ key: MissedKey, of post: WPPost, on creds: Credentials,
                                        fetch: @MainActor (Credentials, WPPost) async throws -> WPPost) async {
        guard let fetched = try? await fetch(creds, post) else {
            checkedMissed.remove(key)
            return
        }
        guard credentials?.siteKey == creds.siteKey else { return }
        if fetched.status == "future" && fetched.dateGmt == key.dateGmt {
            confirmedMissed.insert(key)
        } else if let index = posts.firstIndex(of: post) {
            posts[index] = fetched
        } else if let index = pages.firstIndex(of: post) {
            pages[index] = fetched
        }
    }

    // Looked up by ID after the request, since the list can change while it runs.
    public func updateMedia(id: Int, fromSite site: String, _ change: (inout WPMedia) -> Void) {
        guard credentials?.siteKey == site else { return }
        if let index = mediaItems.firstIndex(where: { $0.id == id }) { change(&mediaItems[index]) }
        if var selected = selectedMedia, selected.id == id {
            change(&selected)
            selectedMedia = selected
        }
    }

    @MainActor public func createNewDraft(type: String, draftStore: DraftStore) {
        guard let id = try? draftStore.create(title: "", content: "", excerpt: "", type: type) else { return }
        guard let updated = try? draftStore.fetchAll(),
              let newDraft = updated.first(where: { $0.id == id }) else { return }
        localDrafts = updated
        switchSection(to: .localDrafts) {
            self.searchText = ""
            self.selectedItem = .local(newDraft)
        }
    }

    // Clears only the search or filter that would hide the item in the sidebar.
    @MainActor public func openFromMasthead(_ item: PostItem, in section: SidebarSection) {
        switchSection(to: section) {
            if !self.searchText.isEmpty, !item.title.localizedCaseInsensitiveContains(self.searchText) {
                self.searchText = ""
            }
            if case .remote(let post) = item, !self.statusFilter.matches(post) { self.statusFilter = .all }
            self.selectedItem = item
        }
    }

    // An inspector torn down in the same layout pass as a section switch makes the sidebar picker slide — see Views/Sidebar/CLAUDE.md.
    @MainActor public func switchSection(to section: SidebarSection, then: @escaping @MainActor () -> Void = {}) {
        guard section != selectedSection else { return then() }
        var closing = Transaction()
        closing.disablesAnimations = true
        withTransaction(closing) {
            isMediaInspectorOpen = false
            inspectorCloseToken += 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(10)) {
            self.selectedSection = section
            then()
        }
    }

    public var sectionIsEmpty: Bool {
        switch selectedSection {
        case .posts: return posts.isEmpty
        case .pages: return pages.isEmpty
        case .localDrafts: return localDrafts.isEmpty
        case .media: return mediaItems.isEmpty
        }
    }

    // Local Drafts load from SQLite, so a failed network load says nothing about them.
    public var sectionListError: LoadFailure? {
        selectedSection == .localDrafts ? nil : listError
    }

    private var sectionPosts: [WPPost] {
        switch selectedSection {
        case .posts: return posts
        case .pages: return pages
        case .localDrafts, .media: return []
        }
    }

    public var availableStatusFilters: [PostStatusFilter] {
        PostStatusFilter.allCases.filter { filter in
            switch filter {
            case .pending, .private: return statusCount(filter) > 0
            default: return true
            }
        }
    }

    // Reads back as All once no post has the stored status, without forgetting the choice.
    public var statusFilter: PostStatusFilter {
        get {
            let stored: PostStatusFilter
            switch selectedSection {
            case .posts: stored = postStatusFilter
            case .pages: stored = pageStatusFilter
            case .localDrafts, .media: return .all
            }
            return availableStatusFilters.contains(stored) ? stored : .all
        }
        set {
            switch selectedSection {
            case .posts: postStatusFilter = newValue
            case .pages: pageStatusFilter = newValue
            case .localDrafts, .media: break
            }
        }
    }

    public func statusCount(_ filter: PostStatusFilter) -> Int {
        sectionPosts.count(where: filter.matches)
    }

    public var filteredItems: [PostItem] {
        let items: [PostItem]
        switch selectedSection {
        case .posts, .pages:
            let filter = statusFilter
            var matching = sectionPosts.filter(filter.matches)
            if filter == .future { matching.sort { $0.publishSortKey < $1.publishSortKey } }
            items = matching.map { .remote($0) }
        case .localDrafts: items = localDrafts.map { .local($0) }
        case .media: return []
        }
        guard !searchText.isEmpty else { return items }
        return items.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
    }
}

public struct LoadFailure: Equatable {
    public let message: String
    public let needsSettings: Bool

    public init(_ error: Error) {
        message = error.localizedDescription
        needsSettings = (error as? APIError)?.isFixedInSettings ?? false
    }
}
