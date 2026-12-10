# Media views (MediaPickerView, GallerySheet, MediaLibraryView, MediaGalleryView, MediaPreviewOverlay, MediaSidebarSection, MediaDetailView)

Implementation gotchas specific to this directory. See the root `CLAUDE.md` for architecture, build/test commands, and cross-cutting conventions.

## Known gotchas

Entries shown as a title only have their full text in `docs/swift-gotchas.md`, one line each, so `grep -F` with a phrase from the title prints just that entry (titles hold backticks, so quote it with single quotes). Read it before changing the code it describes: most of these fail silently.

- A `TextField` inside a `List` row with `.onMove` barely takes focus — the drag gesture claims mouse-down first
- `GallerySheet.toggle(_:)` must clear `expandedIDs` when it deselects, not just when it collapses a row
- **`GallerySheet.selected` is `[GallerySelection]`, not `[WPMedia]`** — each entry carries the media item plus the `alt`/`caption` destined for *this* gallery, seeded from `media.altText`/`media.captionText` and sent as the `alt`/`caption` keys in the insert payload. Edits are block-local and never write back to the media library. `GallerySelection` is `public` because `GallerySheet.init` is public.
- Gallery editing: `PostEditorView.galleryPayload` is the only place the payload is built, and it sends back every key the sheet does not show
- Rows | Grid (WordPress 7.2's Gallery Grid): the sheet sends only the choice, `grid` and `columnCount` (nil = fit to width), on every payload; the editor builds the `layout` object with `galleryLayoutFor`, because a Swift dictionary can't keep its keys in core's order. A new grid sends `columns: null` when the sheet still holds its default 3 columns, as core's inserter leaves them unset, but keeps a column count or crop setting the user changed, which core carries through the Grid transform. `GalleryEdit.capsColumns` (the layout has a `minimumColumnWidth`) relabels Columns "Max. Columns".
- Gallery `image.url` is the display-size URL, not the full-resolution original — `image.fullUrl` carries the latter
- Picker uploads from disk go through the shared `pickImageFromDisk()` / `uploadPickedImage(_:credentials:)`
- `MediaThumbnail` is the one picker grid cell; extend its parameters rather than copy it (`MediaGalleryThumbnail` is a deliberate exception)
- **`MediaPickerView` is picker-only** — The `.browser` case and `MediaPickerMode` enum have been removed. `MediaPickerView` is now a sheet-only picker used for inserting images into the editor. The media sidebar (`MediaSidebarSection`) handles browsing. Do not add a `mode:` parameter back.
- `MediaLibraryView` reloads on `.task(id: reloadKey)`, and `reloadKey` is filter + search + refresh token
- Thumbnail views anchor layout with `Color.clear`, never with `AsyncImage` directly
- `MediaPickerView`'s grid uses three fixed `.flexible()` columns, never `.adaptive(minimum:)`, so a tap lands on the image under it
- **`MediaGalleryView` syncs selection in both directions, and `Coordinator.isApplyingSelection` is what stops the loop** — SwiftUI pushes `selection` into the `NSCollectionView` in `apply(items:selection:)`, and the collection view pushes user clicks back out through `didSelectItemsAt`. Without the flag, a SwiftUI-driven selection echoes back as if the user had made it, and the two sides ping-pong. Do not remove it.
- **`MediaGalleryView` reconfigures visible cells whose title changed when the list's IDs are unchanged** — `apply(items:selection:)` otherwise only swaps the array, so a tile kept its old caption after an inspector Title save until the list reloaded. Cells built later read the new array themselves; only on-screen ones need the explicit `configure(with:)`.
- `MediaGalleryView` uses `StretchingFlowLayout`, which sizes the tiles to the width, and the size comes from the delegate, not `itemSize`
- `MediaGalleryView` pages from the last cell being displayed, not from scroll notifications
- `NSOpenPanel.runModal()` bails silently if called during a SwiftUI view update
- **`appState.mediaItems` now holds the *filtered* list, and the editor reads it as a size cache** — `PostEditorView` looks there first for an image's `mediaDetails.sizes` to draw the Thumb/Medium/Large/Full buttons. Under a filter the array can miss an image the editor wants, and the editor falls back to `WordPressClient.fetchMediaItem`. The buttons still appear; the cost is one request. That fallback is load-bearing — do not "optimise" it away.
- **Background computer-use clicks do not select items in `MediaGalleryView`** — the same limitation the editor's `CLAUDE.md` records for the `WKWebView`. `NSCollectionView` selection needs real mouse input, and the accessibility tree exposes the items as plain `AXGroup`s with no press action. Verifying selection, arrow keys or the preview overlay requires full-screen control, not the `app_*` background tools.
- `.inspector(isPresented:)` takes a plain binding to one flag; do not give it a derived `get`
- An AppKit callback can set an ordinary `@Published` value, but it cannot drive `.inspector(isPresented:)` directly
- `MediaLibraryView`'s `.task(id: reloadKey)` must sit outside its `.inspector`, so the inspector is attached inside the view's own `body`, never by `ContentView`
- `MediaLibraryView`'s `.background(SplitItemCollapseFix(behavior: .inspector))` before `.inspector`, and `InspectorTitlebarFix` on the inspector content, are load-bearing
- `MediaLibraryView`'s `.background(SplitItemSizePin())` stops the thumbnails flashing on a window resize
- Three media grids exist, and that is a decision, not drift
- All three media grids page on scroll; none has a Load More button
- All three media grids page by offset, not page number
- **Both sheets use the macOS bottom action bar** — `MediaPickerView` and `GallerySheet` put the title top-leading, `Upload…` bottom-leading, and Cancel (plus Insert Gallery) bottom-trailing. They used an iOS-style top header bar until 2026-09-19. See `docs/gotchas.md` for the rule.
- The title, alt-text and caption saves report failure and find the item by ID afterwards

## Cross-cutting gotchas that apply here

Full text: `docs/gotchas.md`.

- **WordPress's REST `media_type` takes one value, so the Documents filter cannot also cover text files**
- **Media paging sends an offset, not a page number — the local item count is the window into the server's filtered list**
