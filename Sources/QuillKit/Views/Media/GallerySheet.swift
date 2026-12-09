import SwiftUI

/// One gallery row; alt and caption are this gallery's only, and `media` is nil for an image the library did not return.
public struct GallerySelection: Identifiable {
    public var media: WPMedia?
    public var existing: GalleryImage?
    public var alt: String
    public var caption: String
    public let id: Int

    public init(media: WPMedia, alt: String, caption: String) {
        self.media = media
        self.alt = alt
        self.caption = caption
        self.id = media.id
    }

    public init(existing: GalleryImage, media: WPMedia?, id: Int) {
        self.existing = existing
        self.media = media
        self.alt = existing.alt
        self.caption = existing.caption
        self.id = id
    }

    var thumbnailURL: String {
        media?.thumbnailURL ?? existing?.url ?? ""
    }

    var title: String {
        media?.title.decodedTitle ?? URL(string: existing?.url ?? "")?.lastPathComponent ?? ""
    }
}

public struct GallerySheet: View {
    var editing: GalleryEdit?
    var onInsert: (_ images: [GallerySelection], _ columns: Int?, _ cropped: Bool, _ linkTo: String, _ sizeSlug: String, _ grid: Bool, _ columnCount: Int?) -> Void
    var onCancel: (() -> Void)?

    @EnvironmentObject private var appState: AppState
    @State private var mediaItems: [WPMedia] = []
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var isUploading = false
    @State private var uploadError: String?
    @State private var hasMore: Bool = false
    @State private var isLoadingMore = false
    @State private var selected: [GallerySelection] = []
    @State private var expandedIDs: Set<Int> = []
    @State private var columns: Int?
    @State private var cropped: Bool
    /// WordPress 7.2's Gallery Grid layout in place of the flexible rows.
    @State private var grid: Bool
    /// The grid's column count; nil fits as many columns as the width allows.
    @State private var columnCount: Int?
    /// The count Fit to width gives back when it is turned off again.
    @State private var lastColumnCount: Int?
    @State private var linkTo: String
    @State private var sizeSlug: String
    @State private var isLoadingSelection: Bool
    @State private var selectionError: String?

    public init(
        editing: GalleryEdit? = nil,
        onInsert: @escaping (_ images: [GallerySelection], _ columns: Int?, _ cropped: Bool, _ linkTo: String, _ sizeSlug: String, _ grid: Bool, _ columnCount: Int?) -> Void,
        onCancel: (() -> Void)? = nil
    ) {
        self.editing = editing
        self.onInsert = onInsert
        self.onCancel = onCancel
        _columns = State(initialValue: editing == nil ? 3 : editing?.columns)
        _cropped = State(initialValue: editing?.cropped ?? true)
        _grid = State(initialValue: editing?.grid ?? false)
        _columnCount = State(initialValue: editing?.columnCount)
        _lastColumnCount = State(initialValue: editing?.columnCount)
        _sizeSlug = State(initialValue: editing?.initialSizeSlug ?? "large")
        _isLoadingSelection = State(initialValue: editing != nil)
        let initialLink: String
        if let editing {
            initialLink = editing.showsKeepLinks ? "keep" : (editing.linkTo == "media" ? "media" : "none")
        } else {
            initialLink = "none"
        }
        _linkTo = State(initialValue: initialLink)
    }

    public var body: some View {
        VStack(spacing: 0) {
            Text(editing == nil ? "Insert Gallery" : "Edit Gallery")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 12)
            Divider()
            HStack(spacing: 0) {
                mediaPane
                selectionPane
            }
            Divider()
            actionBar
        }
        .task { await loadSelection() }
        .task { await loadMedia() }
        .alert(
            "Upload Failed",
            isPresented: Binding(
                get: { uploadError != nil },
                set: { if !$0 { uploadError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { uploadError = nil }
        } message: {
            Text(uploadError ?? "")
        }
    }

    private var actionBar: some View {
        HStack(spacing: 12) {
            Button("Upload…") { uploadFromDisk() }
                .disabled(isUploading || isLoadingSelection)
            if isUploading {
                ProgressView().controlSize(.small)
            }
            Spacer()
            Button("Cancel") { onCancel?() }
                .keyboardShortcut(.cancelAction)
            Button(editing == nil ? "Insert Gallery" : "Update Gallery") {
                onInsert(selected, columns, cropped, linkTo, sizeSlug, grid, columnCount)
            }
            .buttonStyle(.borderedProminent)
            .disabled(selected.isEmpty || isLoadingSelection || selectionError != nil)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var mediaPane: some View {
        Group {
            if isLoading {
                ProgressView("Loading media…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = loadError {
                PaneError(title: "Couldn't load media", message: error) { Task { await loadMedia() } }
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(imageItems) { media in
                            MediaThumbnail(media: media, isSelected: selected.contains(where: { $0.id == media.id }), size: 80)
                                .contentShape(Rectangle())
                                .onTapGesture { toggle(media) }
                                .onAppear {
                                    guard media.id == imageItems.last?.id else { return }
                                    Task { await loadMoreMedia() }
                                }
                        }
                    }
                    .padding(12)
                    .allowsHitTesting(!isLoadingSelection)
                    .opacity(isLoadingSelection ? 0.5 : 1)
                    if isLoadingMore {
                        ProgressView()
                            .controlSize(.small)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 12)
                    }
                }
            }
        }
        .frame(minWidth: 340)
    }

    private var selectionPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("Selected (\(selected.count))")
                    .padding(.top, 12)
                    .padding(.horizontal, 12)

                if isLoadingSelection {
                    ProgressView()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                } else if let selectionError {
                    VStack(alignment: .leading, spacing: 8) {
                        InlineError(message: selectionError)
                            .font(.callout)
                        Button("Retry") {
                            isLoadingSelection = true
                            Task { await loadSelection() }
                        }
                    }
                    .padding(.horizontal, 12)
                } else if selected.isEmpty {
                    Text("Select images to add them to the gallery.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                } else {
                    List {
                        ForEach($selected) { $sel in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Image(systemName: "line.3.horizontal")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.tertiary)
                                        .frame(width: 14, height: 22)
                                        .contentShape(Rectangle())
                                        .onHover { hovering in
                                            // Reaching for the grip means intent to drag, and an
                                            // expanded row is moveDisabled. Collapsing on hover —
                                            // rather than on press — means the click that follows
                                            // starts a real drag, instead of being spent collapsing
                                            // a row whose drag was already ruled out at mouse-down.
                                            guard hovering else { return }
                                            expandedIDs.remove(sel.id)
                                            NSCursor.openHand.set()
                                        }
                                    AsyncImage(url: URL(string: sel.thumbnailURL)) { phase in
                                        if case .success(let image) = phase {
                                            image.resizable().aspectRatio(contentMode: .fill)
                                        } else {
                                            Rectangle().fill(.quaternary)
                                        }
                                    }
                                    .frame(width: 32, height: 32)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                    Text(sel.title)
                                        .font(.callout)
                                        .lineLimit(1)
                                    Spacer()
                                    // Chevron only — the row body stays free for drag-to-reorder.
                                    // Both buttons get a padded hit area and sit far enough apart
                                    // that expanding a row can't be mistaken for removing it.
                                    HStack(spacing: 14) {
                                        Button {
                                            if expandedIDs.contains(sel.id) {
                                                expandedIDs.remove(sel.id)
                                            } else {
                                                expandedIDs.insert(sel.id)
                                            }
                                        } label: {
                                            Image(systemName: expandedIDs.contains(sel.id) ? "chevron.down" : "chevron.right")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(.secondary)
                                                .frame(width: 18, height: 22)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .help("Alt text and caption")
                                        Button {
                                            expandedIDs.remove(sel.id)
                                            selected.removeAll { $0.id == sel.id }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(.secondary)
                                                .frame(width: 18, height: 22)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .help("Remove from gallery")
                                        .accessibilityLabel("Remove from gallery")
                                    }
                                    // Buttons are click targets, not drag surfaces — keep the
                                    // arrow over them, and hand the open hand back on the way out
                                    // (only if this row is actually draggable).
                                    .onHover { hovering in
                                        if hovering {
                                            NSCursor.arrow.set()
                                        } else if !expandedIDs.contains(sel.id) {
                                            NSCursor.openHand.set()
                                        }
                                    }
                                }
                                .onHover { hovering in
                                    // An expanded row is moveDisabled, so it must not advertise
                                    // itself as draggable.
                                    if hovering && !expandedIDs.contains(sel.id) {
                                        NSCursor.openHand.set()
                                    } else {
                                        NSCursor.arrow.set()
                                    }
                                }

                                if expandedIDs.contains(sel.id) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        SectionLabel("Alt Text")
                                        TextField("", text: $sel.alt)
                                            .textFieldStyle(.roundedBorder)
                                            .controlSize(.small)
                                        SectionLabel("Caption")
                                        TextField("", text: $sel.caption)
                                            .textFieldStyle(.roundedBorder)
                                            .controlSize(.small)
                                    }
                                    .padding(.leading, 19)
                                    .padding(.bottom, 4)
                                }
                            }
                            // A row in a List with .onMove is draggable, and the drag gesture
                            // claims mouse-down before a TextField inside it can take focus.
                            // Reorder is meaningless while typing anyway, so an expanded row
                            // opts out; collapsing it restores dragging.
                            .moveDisabled(expandedIDs.contains(sel.id))
                        }
                        .onMove { indices, newOffset in
                            selected.move(fromOffsets: indices, toOffset: newOffset)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)

            Divider()
                .padding(.horizontal, 12)
                .padding(.vertical, 12)

            gallerySettings
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
        }
        .frame(minWidth: 260, maxWidth: 300)
    }

    private var gallerySettings: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Layout")
                Picker("", selection: $grid) {
                    Text("Rows").tag(false)
                    Text("Grid").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if grid {
                gridSettings
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("Columns")
                    Stepper("\(shownColumns)", value: Binding(get: { shownColumns }, set: { columns = $0 }), in: 1...8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("Crop")
                    Toggle("Square", isOn: $cropped)
                        .toggleStyle(.switch)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Link To")
                Picker("", selection: $linkTo) {
                    if editing?.showsKeepLinks == true {
                        Text("Keep Current Links").tag("keep")
                    }
                    Text("None").tag("none")
                    Text("Full Image").tag("media")
                }
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Size")
                Picker("", selection: $sizeSlug) {
                    if sizeSlug == "mixed" {
                        Text("Mixed").tag("mixed")
                    } else if !Self.standardSizes.contains(sizeSlug) {
                        Text(Self.sizeName(sizeSlug)).tag(sizeSlug)
                    }
                    Text("Thumbnail").tag("thumbnail")
                    Text("Medium").tag("medium")
                    Text("Large").tag("large")
                    Text("Full Size").tag("full")
                }
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// A grid's columns: fit to width (no count), or a fixed count, which a minimum column width set in
    /// WordPress turns into a maximum. Grids never crop, so the crop switch gives way to a note.
    @ViewBuilder private var gridSettings: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(editing?.capsColumns == true ? "Max. Columns" : "Columns")
            Toggle("Fit to width", isOn: Binding(
                get: { columnCount == nil },
                set: { columnCount = Self.gridColumnCount(fitToWidth: $0, last: lastColumnCount) }
            ))
            .toggleStyle(.switch)
            if let count = columnCount {
                Stepper(
                    "\(count)",
                    value: Binding(get: { count }, set: { columnCount = $0; lastColumnCount = $0 }),
                    in: Self.gridColumnRange
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }

        Text("Grids don't crop images.")
            .font(.callout)
            .foregroundStyle(.secondary)
    }

    /// Core's grid takes up to 16 columns (block-editor's grid layout control).
    static let gridColumnRange = 1...16

    /// The grid's count after Fit to width changes: none while it is on, else the last count chosen, else 3.
    static func gridColumnCount(fitToWidth: Bool, last: Int?) -> Int? {
        fitToWidth ? nil : (last ?? 3)
    }

    private func toggle(_ media: WPMedia) {
        if let idx = selected.firstIndex(where: { $0.id == media.id }) {
            // Drop the expanded state too, or re-selecting this image later brings
            // its row back already expanded (and moveDisabled) with no user action.
            expandedIDs.remove(media.id)
            selected.remove(at: idx)
        } else {
            selected.append(
                GallerySelection(media: media, alt: media.altText, caption: media.captionText)
            )
        }
    }

    private let perPage = 50

    private static let standardSizes: Set<String> = ["thumbnail", "medium", "large", "full"]

    /// A theme's own size slug as a menu title, e.g. `medium_large` → "Medium Large".
    private static func sizeName(_ slug: String) -> String {
        slug.split(whereSeparator: { $0 == "_" || $0 == "-" }).map { $0.capitalized }.joined(separator: " ")
    }

    /// Core's default layout shows up to three columns until the user picks a count.
    private var shownColumns: Int {
        columns ?? min(max(selected.count, 1), 3)
    }

    /// An image the library does not return, or a repeat, keeps its own URL and gets a negative id.
    private func loadSelection() async {
        guard let editing, isLoadingSelection else { return }
        defer { isLoadingSelection = false }
        selectionError = nil
        var library: [Int: WPMedia] = [:]
        let ids = editing.images.compactMap(\.id)
        if !ids.isEmpty {
            guard let creds = appState.credentials else {
                selectionError = APIError.notConnected.errorDescription
                return
            }
            do {
                let items = try await WordPressClient(credentials: creds).fetchMedia(ids: ids)
                library = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            } catch {
                selectionError = error.localizedDescription
                return
            }
        }
        var used: Set<Int> = []
        var nextOrphanID = -1
        selected = editing.images.map { image in
            let media = image.id.flatMap { library[$0] }
            let id: Int
            if let mediaID = media?.id, !used.contains(mediaID) {
                id = mediaID
            } else {
                id = nextOrphanID
                nextOrphanID -= 1
            }
            used.insert(id)
            return GallerySelection(existing: image, media: media, id: id)
        }
    }

    private func uploadFromDisk() {
        guard let creds = appState.credentials else { return }
        guard let url = pickImageFromDisk() else { return }
        isUploading = true
        Task {
            defer { isUploading = false }
            do {
                let uploaded = try await uploadPickedImage(url, credentials: creds)
                mediaItems.insert(uploaded, at: 0)
                selected.append(
                    GallerySelection(media: uploaded, alt: uploaded.altText, caption: uploaded.captionText)
                )
            } catch {
                uploadError = error.localizedDescription
            }
        }
    }

    private func loadMedia() async {
        guard let creds = appState.credentials else {
            isLoading = false
            loadError = APIError.notConnected.errorDescription
            return
        }
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        do {
            let items = try await WordPressClient(credentials: creds).fetchMedia(page: 1, perPage: perPage, mediaType: "image")
            mediaItems = items
            hasMore = items.count == perPage
        } catch {
            loadError = error.localizedDescription
        }
    }

    private var imageItems: [WPMedia] {
        mediaItems.filter { $0.mediaType == "image" }
    }

    private func loadMoreMedia() async {
        guard hasMore, !isLoadingMore, let creds = appState.credentials else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            // Offset, like the library: an upload inserted at the top would make a page cursor repeat an item.
            let items = try await WordPressClient(credentials: creds)
                .fetchMedia(perPage: perPage, mediaType: "image", offset: mediaItems.count)
            mediaItems.append(contentsOf: items)
            hasMore = items.count == perPage
        } catch {
            loadError = error.localizedDescription
        }
    }
}
