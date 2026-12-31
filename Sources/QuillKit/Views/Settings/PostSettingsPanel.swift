import SwiftUI

public enum PostStatus: String, CaseIterable, Equatable {
    case draft = "draft"
    case pending = "pending"
    case publish = "publish"
    case future = "future"
    case `private` = "private"
}

public struct PostSettings: Equatable {
    public var status: PostStatus = .draft
    public var publishDate: Date? = nil
    public var categoryIDs: Set<Int> = []
    public var tagIDs: Set<Int> = []
    public var featuredMediaID: Int = 0
    public var excerpt: String = ""
    public var slug: String = ""
    public var commentStatus: String = "open"
    public var parentID: Int = 0
    public var newTagNames: [String] = []
    public var newCategoryNames: [String] = []

    public init() {}

    public init(post: WPPost) {
        let status = PostStatus(rawValue: post.status) ?? .draft
        self.status = status
        categoryIDs = Set(post.categories)
        tagIDs = Set(post.tags)
        featuredMediaID = post.featuredMedia
        slug = post.slug
        commentStatus = post.commentStatus
        parentID = post.parent
        excerpt = post.excerpt.excerptText
        publishDate = status == .future ? Self.parseWPDate(post.dateGmt.isEmpty ? post.date : post.dateGmt) : nil
    }

    // date_gmt comes with or without a zone suffix depending on the WordPress version; either is UTC.
    static func parseWPDate(_ iso: String) -> Date? {
        zonedDateFormatter.date(from: iso) ?? utcDateFormatter.date(from: iso)
    }

    nonisolated(unsafe) private static let zonedDateFormatter = ISO8601DateFormatter()
    private static let utcDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter
    }()

    /// A name typed before the site's list arrived stays pending even once the list has that tag, so both go.
    mutating func removeTag(named name: String, from tags: [WPTag]) {
        if let tag = tags.first(where: { $0.name == name }) { tagIDs.remove(tag.id) }
        newTagNames.removeAll { $0 == name }
    }

    // Manages the same publishDate/status invariant as statusDidChange(), but
    // driven by the Schedule toggle in the UI rather than the status picker.
    public mutating func setScheduled(_ enabled: Bool, timeZone: TimeZone = .current) {
        if enabled {
            if publishDate == nil { publishDate = Self.suggestedPublishDate(timeZone: timeZone) }
            status = .future
        } else {
            publishDate = nil
            if status == .future { status = .draft }
        }
    }

    /// Keeps publishDate consistent with the chosen status: entering "future"
    /// seeds `suggestedPublishDate`; every other status (including
    /// "private", which WordPress cannot schedule) clears it.
    public mutating func statusDidChange(timeZone: TimeZone = .current) {
        if status == .future {
            if publishDate == nil { publishDate = Self.suggestedPublishDate(timeZone: timeZone) }
        } else {
            publishDate = nil
        }
    }

    /// The first half hour on the site's clock at least an hour away.
    static func suggestedPublishDate(now: Date = Date(), timeZone: TimeZone) -> Date {
        let earliest = now.addingTimeInterval(3600)
        let offset = TimeInterval(timeZone.secondsFromGMT(for: earliest))
        let local = earliest.timeIntervalSinceReferenceDate + offset
        return Date(timeIntervalSinceReferenceDate: (local / 1800).rounded(.up) * 1800 - offset)
    }

    // WordPress publishes a "future" post immediately when its date is under a minute away.
    public func scheduledDateHasPassed(now: Date = Date()) -> Bool {
        guard let publishDate else { return false }
        return publishDate.timeIntervalSince(now) < 60
    }
}

/// Live word/character counts reported by the JS editor. Reading time uses
/// the common 238 words-per-minute average, rounded up, minimum 1 minute.
public struct PostStats: Equatable {
    public var words: Int
    public var characters: Int

    public init(words: Int = 0, characters: Int = 0) {
        self.words = words
        self.characters = characters
    }

    public var readingMinutes: Int {
        guard words > 0 else { return 0 }
        return max(1, Int((Double(words) / 238.0).rounded(.up)))
    }
}

public struct PostSettingsPanel: View {
    @Binding var settings: PostSettings
    let postType: String
    let isLocalDraft: Bool
    let categories: [WPCategory]
    let tags: [WPTag]
    let pages: [WPPost]
    let stats: PostStats
    let featuredImageUploading: Bool
    let onFeaturedImageDrop: (NSItemProvider) -> Void
    let siteTimeZone: TimeZone?

    @State private var categorySearch = ""
    @State private var tagSearch = ""

    public init(
        settings: Binding<PostSettings>,
        postType: String,
        isLocalDraft: Bool = false,
        categories: [WPCategory],
        tags: [WPTag],
        pages: [WPPost] = [],
        stats: PostStats = PostStats(),
        featuredImageUploading: Bool = false,
        onFeaturedImageDrop: @escaping (NSItemProvider) -> Void = { _ in },
        siteTimeZone: TimeZone? = nil
    ) {
        self._settings = settings
        self.postType = postType
        self.isLocalDraft = isLocalDraft
        self.categories = categories
        self.tags = tags
        self.pages = pages
        self.stats = stats
        self.featuredImageUploading = featuredImageUploading
        self.onFeaturedImageDrop = onFeaturedImageDrop
        self.siteTimeZone = siteTimeZone
    }

    /// "Site time: Asia/Kolkata (GMT+5:30)" when the site's zone differs from the Mac's at that date.
    nonisolated static func siteTimeNote(for date: Date, site: TimeZone?, mac: TimeZone = .current) -> String? {
        guard let site, site.secondsFromGMT(for: date) != mac.secondsFromGMT(for: date) else { return nil }
        let seconds = site.secondsFromGMT(for: date)
        let sign = seconds < 0 ? "-" : "+"
        let h = abs(seconds) / 3600, m = abs(seconds) % 3600 / 60
        let offset = m == 0 ? "GMT\(sign)\(h)" : String(format: "GMT%@%d:%02d", sign, h, m)
        let name = site.identifier.hasPrefix("GMT") ? "" : site.identifier + " "
        return name.isEmpty ? "Site time: \(offset)" : "Site time: \(name)(\(offset))"
    }

    private var isPage: Bool { postType == "page" }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if isLocalDraft { localDraftNote }
                statusSection
                if settings.status != .private { scheduleSection }
                if isPage { parentSection }
                if !isPage { categoriesSection }
                if !isPage { tagsSection }
                FeaturedImageSection(
                    mediaID: $settings.featuredMediaID,
                    isUploading: featuredImageUploading,
                    onDropImage: onFeaturedImageDrop
                )
                slugSection
                if !isPage { excerptSection }
                discussionSection
                statsSection
            }
            .padding(16)
        }
    }

    // MARK: - Local draft note

    private var localDraftNote: some View {
        Label("Settings aren't saved for local drafts. Save to WordPress to keep them.", systemImage: "info.circle")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Status

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Status")
            Picker("Status", selection: $settings.status) {
                Text("Draft").tag(PostStatus.draft)
                Text("Pending Review").tag(PostStatus.pending)
                Text("Published").tag(PostStatus.publish)
                Text("Scheduled").tag(PostStatus.future)
                Text("Private").tag(PostStatus.private)
            }
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: settings.status) { settings.statusDidChange(timeZone: siteTimeZone ?? .current) }
        }
    }

    // MARK: - Schedule

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(
                "Schedule",
                isOn: Binding(
                    get: { settings.publishDate != nil },
                    set: { settings.setScheduled($0, timeZone: siteTimeZone ?? .current) }
                )
            )
            .toggleStyle(.switch)
            if settings.publishDate != nil {
                // Shown and edited in the site's zone, as Gutenberg does (2026-12-09 #16); the saved
                // instant is the same whichever zone it is shown in.
                SchedulePicker(
                    date: Binding(
                        get: { settings.publishDate ?? Date() },
                        set: { if settings.publishDate != nil { settings.publishDate = $0 } }
                    ),
                    timeZone: siteTimeZone ?? .current
                )
                if let note = Self.siteTimeNote(for: settings.publishDate ?? Date(), site: siteTimeZone) {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                TimelineView(.everyMinute) { context in
                    if settings.scheduledDateHasPassed(now: context.date) {
                        Label {
                            Text("This time has passed. The post will publish immediately.")
                        } icon: {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(.orange)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - Categories

    private var filteredCategories: [WPCategory] {
        let q = categorySearch.trimmingCharacters(in: .whitespaces)
        let pool = q.isEmpty ? categories : categories.filter { $0.name.localizedCaseInsensitiveContains(q) }
        let selected = pool.filter { settings.categoryIDs.contains($0.id) }
        let unselected = pool.filter { !settings.categoryIDs.contains($0.id) }
        return selected + unselected
    }

    private var hasExactCategoryMatch: Bool {
        let q = categorySearch.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return true }
        return categories.contains { $0.name.lowercased() == q }
            || settings.newCategoryNames.contains { $0.lowercased() == q }
    }

    private func addCategoryFromSearch() {
        let q = categorySearch.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        if let match = categories.first(where: { $0.name.lowercased() == q.lowercased() }) {
            settings.categoryIDs.insert(match.id)
        } else if !settings.newCategoryNames.contains(where: { $0.lowercased() == q.lowercased() }) {
            settings.newCategoryNames.append(q)
        }
        categorySearch = ""
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Categories")
            searchField(placeholder: "Filter or add categories…", text: $categorySearch, onSubmit: addCategoryFromSearch)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(settings.newCategoryNames, id: \.self) { name in
                        newTaxonomyRow(name: name) {
                            settings.newCategoryNames.removeAll { $0 == name }
                        }
                    }

                    ForEach(filteredCategories) { cat in
                        Toggle(
                            cat.name,
                            isOn: Binding(
                                get: { settings.categoryIDs.contains(cat.id) },
                                set: { on in
                                    if on {
                                        settings.categoryIDs.insert(cat.id)
                                    } else {
                                        settings.categoryIDs.remove(cat.id)
                                    }
                                }
                            )
                        )
                        .toggleStyle(.checkbox)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                    }

                    let trimmed = categorySearch.trimmingCharacters(in: .whitespaces)
                    if !trimmed.isEmpty && !hasExactCategoryMatch {
                        addNewRow(label: trimmed) { addCategoryFromSearch() }
                    }

                    if filteredCategories.isEmpty && settings.newCategoryNames.isEmpty
                        && categorySearch.trimmingCharacters(in: .whitespaces).isEmpty
                    {
                        emptyLabel("No categories")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 168)
            .scrollIndicators(.visible)
            .listSurface()
        }
    }

    // MARK: - Tags

    private var selectedTagNames: [String] {
        tags.filter { settings.tagIDs.contains($0.id) }
            .map { $0.name }
            + settings.newTagNames
    }

    private var filteredUnselectedTags: [WPTag] {
        let q = tagSearch.trimmingCharacters(in: .whitespaces)
        let unselected = tags.filter { !settings.tagIDs.contains($0.id) }
        return q.isEmpty ? unselected : unselected.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    private var hasExactTagMatch: Bool {
        let q = tagSearch.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return true }
        return tags.contains { $0.name.lowercased() == q }
            || settings.newTagNames.contains { $0.lowercased() == q }
    }

    private func addTagFromSearch() {
        let q = tagSearch.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        if let match = tags.first(where: { $0.name.lowercased() == q.lowercased() }) {
            settings.tagIDs.insert(match.id)
        } else if !settings.newTagNames.contains(where: { $0.lowercased() == q.lowercased() }) {
            settings.newTagNames.append(q)
        }
        tagSearch = ""
    }

    private func removeTagName(_ name: String) {
        settings.removeTag(named: name, from: tags)
    }

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Tags")
            if !selectedTagNames.isEmpty {
                TagChipGrid(names: selectedTagNames, onRemove: removeTagName)
            }
            searchField(placeholder: "Filter or add tags…", text: $tagSearch, onSubmit: addTagFromSearch)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(filteredUnselectedTags) { tag in
                        Button(tag.name) {
                            settings.tagIDs.insert(tag.id)
                            tagSearch = ""
                        }
                        .buttonStyle(TaxonomyRowStyle())
                    }

                    let trimmed = tagSearch.trimmingCharacters(in: .whitespaces)
                    if !trimmed.isEmpty && !hasExactTagMatch {
                        addNewRow(label: trimmed) { addTagFromSearch() }
                    }

                    if filteredUnselectedTags.isEmpty
                        && tagSearch.trimmingCharacters(in: .whitespaces).isEmpty
                        && tags.isEmpty
                    {
                        emptyLabel("No tags")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 156)
            .scrollIndicators(.visible)
            .listSurface()
        }
    }

    // MARK: - Parent Page

    private var parentSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Parent Page")
            Picker("Parent", selection: $settings.parentID) {
                Text("None (top-level)").tag(0)
                ForEach(pages) { page in
                    Text(page.title.decodedTitle).tag(page.id)
                }
            }
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Slug

    private var slugSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Slug")
            TextField("", text: $settings.slug)
                .textFieldStyle(.roundedBorder)
        }
    }

    // MARK: - Excerpt

    private var excerptSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Excerpt")
            TextField("", text: $settings.excerpt, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(3...6)
        }
    }

    // MARK: - Discussion

    private var discussionSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Discussion")
            Toggle(
                "Allow comments",
                isOn: Binding(
                    get: { settings.commentStatus == "open" },
                    set: { settings.commentStatus = $0 ? "open" : "closed" }
                )
            )
            .toggleStyle(.switch)
        }
    }

    // MARK: - Stats

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Stats")
            VStack(alignment: .leading, spacing: 3) {
                Text("\(stats.words.formatted()) words · \(stats.characters.formatted()) characters")
                if stats.readingMinutes > 0 {
                    Text("\(stats.readingMinutes) min read")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Shared subviews

    private func searchField(placeholder: String, text: Binding<String>, onSubmit: @escaping () -> Void) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.roundedBorder)
            .onSubmit(onSubmit)
    }

    private func newTaxonomyRow(name: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.square.fill")
                .foregroundStyle(Color.accentColor)
            Text(name)
                .font(.body)
            Spacer()
            Text("new")
                .font(.subheadline)
                .foregroundStyle(Color.accentColor)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(name)")
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }

    private func addNewRow(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label("Add \"\(label)\"", systemImage: "plus")
                .font(.body)
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
    }

    private func emptyLabel(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
    }
}

// MARK: - Supporting views

private struct TagChipGrid: View {
    let names: [String]
    let onRemove: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 4) {
            ForEach(names, id: \.self) { name in
                HStack(spacing: 3) {
                    Text(name)
                        .lineLimit(1)
                    Button {
                        onRemove(name)
                    } label: {
                        Image(systemName: "xmark")
                            .imageScale(.small)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(name)")
                }
                .font(.subheadline)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.quaternary, in: Capsule())
            }
        }
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(subviews: subviews, in: proposal.replacingUnspecifiedDimensions().width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(subviews: subviews, in: bounds.width)
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private struct LayoutResult {
        var frames: [CGRect] = []
        var size: CGSize = .zero
    }

    private func layout(subviews: Subviews, in maxWidth: CGFloat) -> LayoutResult {
        var result = LayoutResult()
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            result.frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        result.size = CGSize(width: maxWidth, height: y + rowHeight)
        return result
    }
}

private extension View {
    /// Matches the fill macOS gives a `.roundedBorder` field in an inspector, so a list reads as one of them.
    func listSurface() -> some View {
        background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 6))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

private struct TaxonomyRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(configuration.isPressed ? Color.primary.opacity(0.06) : .clear)
            .contentShape(Rectangle())
    }
}
