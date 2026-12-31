# Editor views (PostEditorView, EditorView, EditorCoordinator, DroppableWebView, TitleTextField, LinkPickerView, CodeTextView, CustomHTMLSheet, EditorBanner, BlockRiskAlarm, InspectorTitlebarFix, OutlinePanel, OutlineModel)

Implementation gotchas specific to this directory. See the root `CLAUDE.md` for architecture, build/test commands, and cross-cutting conventions.

## Known gotchas

Entries shown as a title only have their full text in `docs/swift-gotchas.md`, one line each, so `grep -F` with a phrase from the title prints just that entry (titles hold backticks, so quote it with single quotes). Read it before changing the code it describes: most of these fail silently.

- **WKWebView editor loading** — `editor.html` is loaded via `loadFileURL(_:allowingReadAccessTo:)` pointing to the Resources directory in the app bundle. Do NOT use `loadHTMLString` — there is no longer a CDN import that needs a non-null origin.
- Dark mode needs both `applyColorScheme()` on load and `DroppableWebView.viewDidChangeEffectiveAppearance()` for a live change
- New categories and tags wait in `newCategoryNames`/`newTagNames` and are created on save
- `loadItem()` refetches the taxonomies when a post names an ID the cache lacks
- `contentLoadFailed` blocks every write after a failed load, and all per-post `@State` is reset in `loadItem()`
- `.task(id: item.id)` starts BEFORE `.onChange(of: item.id)` fires, so per-post resets belong in `loadItem()`
- Inside async work, check for a post switch with `loadedItem`, never `item`
- The editor's 500ms `contentChanged` debounce is flushed before anything reads `htmlContent`
- Toasts go through `presentToast`, which keys the dismiss timer on a token, never on the message text
- The web view's context menu is built by `DroppableWebView.rightMouseDown`, bypassing WebKit's menu path
- A spelling replacement's end comes from `posAtDOM`, never `from + word.length`
- **`NSSpellChecker` checking must run on the main thread** — use `requestChecking(of:range:types:options:inSpellDocumentWithTag:completionHandler:)`, which handles threading internally and delivers results on the main thread. Do NOT call `checkSpelling(of:...)` from a background queue — it is main-thread-only and will silently misbehave or crash.
- External links open only for `http`, `https` and `mailto` (`isAllowedExternalURL`); do not broaden it
- The title field is an `NSTextView` (`RestrictedTextView`) so it can show its own Cut/Copy/Paste menu
- **Link picker uses `ObservableObject`, not `@State`, for async search results** — `LinkPickerView` is hosted in an `NSHostingController`/`NSPopover`. `@State` mutations from async `Task {}` closures do NOT trigger SwiftUI re-renders in this context. `LinkPickerModel: ObservableObject` with `@Published` properties uses Combine's `objectWillChange` which reliably triggers re-renders. Do not revert `LinkPickerModel` to `@State` properties on the view.
- A popover whose content grows needs `sizingOptions = .preferredContentSize`
- **Link picker popover anchors to text selection rect, not toolbar button** — JS sends `showLinkPicker` with `window.getSelection().getRangeAt(0).getBoundingClientRect()` (falls back to the toolbar button rect when nothing is selected). WKWebView is flipped (Y-down, same as JS), so no coordinate conversion is needed — pass the JS rect directly to `NSPopover.show(relativeTo:of:preferredEdge:)` with `preferredEdge: .maxY`.
- `requestMediaSizes` falls back from the `mediaItems` cache to `fetchMediaItem`, asynchronously; keep both
- **Every message the page posts needs both a registration in `EditorView` and a `case` in `EditorCoordinator`** — a `window.webkit.messageHandlers.<name>` that is never registered (`userContentController.add`) or never handled silently goes nowhere, and every jsdom suite still passes because they stub all handlers. `EditorCoordinatorTests.everyHandlerThePagePostsToIsRegisteredAndHandled` scans `Resources/*.html` and `*.js` and fails on either gap.
- `evaluationTask` must be cancelled on post switch and view disappear
- A closed editor's web view is freed by hand, or its web process stays until quit
- `onDisappear` cancels `autosaveTask` again after its flush
- An AI-generated post sets `contentSyncPending` so `syncContentToSwift` reports the content back
- Confirmation dialogs are native `.alert`s, and the roles carry the styling
- **`PostPayload.encode(to:)` is hand-written, so a new payload field is silently not sent** — the side-door decode that puts `core/footnotes` bodies in `meta` forced a custom encoder; adding a property to `PostPayload` does nothing until it is also written there, and the failure is a field quietly missing from the REST request rather than a compile error. `everyOtherFieldStillEncodesAlongsideMeta` in `Tests/QuillTests/PostPayloadTests.swift` is the guard to extend.
- **`EditorCoordinator.setContent` dedupes on the HTML *and* the footnotes** — footnote bodies live in post meta, so two posts can share a body and differ only in their notes. `EditorPushState` holds both halves; `contentChanged` records the HTML and `footnotesChanged` records the notes, so neither handler can leave the other stale.
- `LinkPickerView`'s field follows the house text-field style
- **The block-risk banner's "Save anyway" button is a plain `.bordered` button** — it was hand-drawn with an explicit background, under a comment saying the app's amber accent made `.bordered` invisible. The workaround was removed on 2026-09-19, but the amber accent is still the app's accent (root `CLAUDE.md`), so if this button ever reads as invisible, that comment is where to start.
- **The inspector's `.background(InspectorTitlebarFix())` is load-bearing** — without it the panel's background stops below the toolbar on every reopen after the first, and the whole toolbar fades for 0.25s on every toggle. Full explanation of both in `docs/gotchas.md`.
- **No inspector toggle is wrapped in `withAnimation`** — the closed inspector keeps its last pane mounted (`lastInspectorPane`), and inside `withAnimation` that pane faded out over the one opening. The slide is the split view's and plays the same without it. Full explanation in `docs/gotchas.md`.
- **`PostEditorView`'s `.background(SplitItemCollapseFix(behavior: .inspector))` is load-bearing and must stay before `.inspector`** — without it every inspector open squashes the web view to 52pt on each animation frame and the post text flashes blank. It has to sit in the editor pane, not the inspector content, so it runs before the first open. Full explanation in `docs/gotchas.md`.
- **`PostEditorView`'s `.background(SplitItemSizePin())` is load-bearing** — without it every window resize step lays the editor pane out at its minimum and the web view drops to 100×52 or 229×104 for one pass, so a drag-resize blanks the post body repeatedly. It pins the inspector split's editor item; `ContentView` pins the detail column with the same helper, and both are needed. Full explanation in `docs/gotchas.md`.
- **No `.fixedSize(horizontal: false, vertical: true)` on wrapping text in the editor column** — it turns the text's wrapped height into the column's minimum height, so every split-view width change moves the minimum and AppKit aborts with an update-constraints loop (`_postWindowNeedsUpdateConstraints`). The block-risk banner crashed Quill on every post with an unsupported block until it was removed (2026-09-21); plain `Text` in a `VStack` already wraps.
- Pasted images reach Swift as data URLs through `uploadPastedImages`
- A dropped or pasted image goes only to the post it was dropped on
- A featured image dropped on Post Settings uses the same guard and has the same limit
- Settings count toward `isDirty`; only the body goes in the autosave stash
- `CodeTextView` switches tabs through `document`, never `.id`
- In an async context, call `evaluateJavaScript` as `_ = try? await`, not with `completionHandler: nil`
- The Outline pane trusts nothing it hasn't just been sent
- The Outline's ⌘ section drag is the List's own single-row `.onMove`
- The Outline's rows are drawn so the List's drag image stays legible, and the pane paints the window background
- Quill draws its lists' selection: a pale amber wash, not the system's solid fill
- **The Outline list answers Edit → Undo / Redo itself** — it is outside the web view's responder chain, so without `OutlinePanel`'s `.onCommand(undo:/redo:)` the menu items grey out and ⌘Z does nothing there. They call `window.undoFromOutline` and are enabled from the page's `historyChanged` message; a `nil` action greys the item.
- **Refresh reloads the open post** — `SidebarView`'s refresh bumps `appState.editorReloadToken`; `PostEditorView.reloadIfClean()` fetches the post and applies it only when nothing is unsaved, no save is running and the server copy changed (`applyRemotePost`). A post load is hidden behind `EditorLoadingCover` (private to `PostEditorView.swift`).

## Cross-cutting gotchas that apply here

Full text: `docs/gotchas.md`.

- **The block-risk banner only blocks saving once the body has been edited**
- **`_reportBlocksAtRisk` posts its list on every load and code-view edit, empty list included**
- **Anything that writes `uploadStatus` must go through `dropTask`**
- **A section switch rebuilds `PostEditorView`, so async work checks `appState.selectedItem` as well as `loadedItem`**
