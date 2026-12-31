# Platform workarounds

Code that exists only because macOS, AppKit, SwiftUI or WebKit misbehaves. If Apple fixes the underlying bug, the code can go. This file is the list to work through when asking "are our workarounds still needed?", typically after a macOS major or point release.

Design rules that merely look odd (Quill's own sidebar toggle, the AppKit search field, the custom section picker) are not listed. They exist because the system control can't do what the design needs, not because of a bug. Their reasons are indexed in `Sources/QuillKit/Views/Sidebar/CLAUDE.md`, with the full text in `docs/swift-gotchas.md`.

## How to check one

1. Comment out or bypass the workaround. Change nothing else.
2. Build with the command in the root `CLAUDE.md`, then run the entry's test on a new local draft.
3. If the bug is gone, delete the code and its gotcha entry (the entry names where that is), then move the workaround to **Retired** below with the macOS version and commit.
4. If the bug is still there, restore the code and update **Last checked**.

Run every test with real clicks, with Quill frontmost. Background computer-use clicks miss the web view and do not focus AppKit fields (`docs/gotchas.md`). Several of these bugs only show for one or two frames. Confirm them with a screen recording (`screencapture -v`) read frame by frame, cropped to the region the bug affects. Looking at the screen is not enough.

## Active

### Inspector panel stops below the toolbar on reopen

- **Bug:** after the first open, AppKit keeps the editor pane's titlebar background at full window width on each reopen. It paints over the top 52pt of the inspector.
- **Code:** `InspectorTitlebarFix.trimContentTitlebar()` in `Views/Editor/InspectorTitlebarFix.swift`. It is attached in the `.inspector` content of `PostEditorView` and `MediaLibraryView`.
- **Test:** open Post Settings, close it, then open it again. The panel's background must reach the top edge of the window.
- **Detail:** `docs/gotchas.md`, "Re-expanding the inspector needs `InspectorTitlebarFix`".
- **Last checked:** macOS 27.0, 2026-09-19.

### Toolbar fades on inspector toggle

- **Bug:** while the inspector animates, SwiftUI swaps the sublayers of the toolbar's glass hosting view. Core Animation fades that swap in over 0.25s, so every glass toolbar button dims. Another developer reported the same bug as FB24782376 (<https://developer.apple.com/forums/thread/845735>).
- **Code:** `InspectorTitlebarFix.suppressToolbarFade()`, in the same file.
- **Test:** toggle Post Settings with a published post open. Record the toggle and crop to the Preview and Update buttons: their dark-pixel count must not dip.
- **Detail:** `docs/gotchas.md`, "The toolbar-wide fade on inspector toggle".
- **Last checked:** macOS 27.0, 2026-09-19.

### Opening the inspector makes the editor flash blank

- **Bug:** the inspector's split item uncollapses with AppKit's default `preferResizingSplitViewWithFixedSiblings`. The window cannot grow, so the inner split view grows past the window edge. On every animation frame, Auto Layout then squashes the editor pane to its 100pt minimum height and SwiftUI restores it. That squashes the web view from 552pt to 52pt about 15 times per open, and WebKit paints the post body blank on any frame that catches the squash.
- **Code:** `.background(SplitItemCollapseFix(behavior: .inspector))` in `PostEditorView` and `MediaLibraryView`, placed before `.inspector`. The helper is `Views/SplitItemCollapseFix.swift`. In the Media Library the same squash re-dequeues every visible grid cell on each frame, so thumbnails flash their placeholder and the panel pops in at the end of the animation instead of sliding.
- **Test:** with text in the editor, record an inspector open. The post text must never vanish, and the text column must narrow over several frames. Without the fix the width does not animate and the text blanks out on about 3 frames. For a more precise check, temporarily log `DroppableWebView.setFrameSize`: the height must stay constant during the open.
- **Detail:** `docs/gotchas.md`, "A split item's default uncollapse grows the split view".
- **Last checked:** macOS 27.0, 2026-10-05.

### Resizing the window makes the editor flash blank

- **Bug:** SwiftUI's split item wrappers have no engine constraint to their `NSSplitView`, so each window layout pass solves the detail column and the editor pane to their minimum sizes before the split view restores the real frames. The web view drops to 100×52 or 229×104 once per resize step, and WebKit paints the post body blank on those frames.
- **Code:** `.background(SplitItemSizePin())` on `detailContent` in `ContentView` and on the editor content in `PostEditorView`. The helper is `Views/SplitItemSizePin.swift`.
- **Test:** temporarily log `DroppableWebView.setFrameSize`, open a post, and step the window size with System Events (`set size of window 1`) with Post Settings never opened, open, and closed again. Each step must log one web view size; without the fix every step logs 100×52 or 229×104 first. Then drag-resize the window by its corner with text in the editor: the text must not blank out.
- **Detail:** `docs/gotchas.md`, "SwiftUI leaves a split item's size free in the layout engine".
- **Last checked:** macOS 27.0, 2026-10-12.

### Dragging the sidebar back out grows the window

- **Bug:** the same AppKit default as above, on the sidebar item. After a drag-collapse, dragging the sidebar back out adds its width to the window instead of taking it from the detail column.
- **Code:** `.background(SplitItemCollapseFix(behavior: .sidebar))` in `SidebarView`.
- **Test:** in a 900pt window, drag the sidebar closed, then drag it back out. The window width must not change.
- **Detail:** `docs/swift-gotchas.md`, the `SplitItemCollapseFix(behavior: .sidebar)` entry.
- **Last checked:** macOS 27.0, 2026-10-05.

### Toolbar dims when a post opens

- **Bug:** the automatic toolbar backdrop fades in and out on each view-graph update. A post load makes several updates, so the toolbar dimmed for about 200ms twice per open.
- **Code:** `.toolbarBackgroundVisibility(.hidden, for: .windowToolbar)` on `ContentView`.
- **Keep regardless:** this modifier also lets each column's background reach the top of the window, which the design depends on. Removing it changes the look, even if Apple fixes the fade. Test it only if the design itself is changing.
- **Possibly fixed:** on macOS 27.2 a build without the modifier showed no dim on post open or inspector open (60-frame captures, 2026-11-14). The modifier stays for the look; see the next entry for what that look costs.
- **Detail:** `Sources/QuillKit/Views/CLAUDE.md`, the `.toolbarBackgroundVisibility` entry.
- **Last checked:** macOS 27.2, 2026-11-14.

### Title-bar double-click does nothing

- **Bug:** the modifier above makes SwiftUI set `titlebarAppearsTransparent`, and a transparent title bar never runs the Desktop & Dock "Double-click a window's title bar" action. Over empty space the click passes through to the content (`NSWindow.h` documents this click-through); the toolbar's flexible spaces take the click and do nothing.
- **Code:** `TitlebarDoubleClick` in `Views/TitlebarDoubleClick.swift`, attached in `ContentView`. It reads `AppleActionOnDoubleClick` and calls `performMiniaturize` or `performZoom`. Fill zooms, because the Window menu's Fill is the private `_zoomFill:`. It stands aside whenever the title bar is not transparent, so a fix on Apple's side cannot double the action.
- **Native routes that fail:** removing the modifier gives the native double-click but changes the look: a 1px line under the toolbar over the editor, and the content's title-bar background painting over the inspector's top 52pt. SwiftUI registers an `NSTrackingSeparatorToolbarItem` only at the sidebar divider, never at the inspector's, even with `.inspector` on the `NavigationSplitView`. `.scrollEdgeEffectHidden(true, for: .top)` changes neither. All measured 2026-11-14.
- **Test:** remove `.background(TitlebarDoubleClick())` from `ContentView`, set Desktop & Dock to Minimize, and double-click empty toolbar space over the sidebar, the main pane and the open Post Settings panel. If the window minimizes every time, the bug is gone.
- **Detail:** `Sources/QuillKit/Views/CLAUDE.md`, the `TitlebarDoubleClick` entry.
- **Last checked:** macOS 27.2, 2026-11-14.

### Main window position and sidebar width are not restored after a reboot

- **Bug:** a `WindowGroup` without an `id` saves its window frame and its split-view widths under keys built from the full view type. That type includes a SwiftUI address that moves with the shared-cache slide on every boot, and the type also changes when `ContentView`'s modifier chain does, so both were lost after each reboot.
- **Code:** `id: "main"` on the `WindowGroup` in `QuillApp`, which makes the keys `NSWindow Frame main-AppWindow-1` and `NSSplitView Subview Frames main-AppWindow-1, SidebarNavigationSplitView`.
- **Test:** remove the `id`, move the window, drag the sidebar to about 295pt in a 1300pt window, quit, rebuild, relaunch, then reboot and relaunch. The window and the sidebar must come back as they were each time. Also check that `defaults read com.siolon.quill` has no new key containing `SwiftUI.WindowGroup<`.
- **Detail:** `Sources/QuillKit/App/CLAUDE.md`, the `WindowGroup` id entry.
- **Last checked:** macOS 27.0, 2026-10-25.

### Search field takes focus at launch and keeps it

- **Bug:** AppKit gives first responder to the only focusable control in a SwiftUI window. Clicking a SwiftUI `List` row doesn't take focus back, so the search field keeps it.
- **Code:** the `refusesFirstResponder` toggle in `ClickToFocusSearchField`, `Views/Sidebar/SidebarSearchField.swift`.
- **Test:** launch the app. The search field must not have focus, one click must focus it, and Tab must reach it.
- **Detail:** `docs/swift-gotchas.md`, the `ClickToFocusSearchField` entry.
- **Last checked:** macOS 27.0, 2026-09-20.

### `NSOpenPanel` cancels itself during a SwiftUI update

- **Bug:** `runModal()` called inside a view-graph update returns `.cancel` after about 0.3s, and no panel ever appears.
- **Code:** the `DispatchQueue.main.async` hop in `MediaLibraryView.startUpload()`.
- **Test:** call `uploadFromDisk()` directly, then use File → New Media. The open panel must appear.
- **Detail:** `docs/swift-gotchas.md`, the `NSOpenPanel.runModal()` entry.
- **Last checked:** macOS 27.0, 2026-09-19.

### An AppKit callback cannot open `.inspector(isPresented:)`

- **Bug:** setting the inspector flag from an AppKit callback updates the value, but SwiftUI never presents the inspector.
- **Code:** `appState.triggerShowMediaDetails` and its `.onChange` in `MediaLibraryView`.
- **Test:** make "Show Details" set `isMediaInspectorOpen` directly. The media inspector must open.
- **Detail:** `docs/swift-gotchas.md`, the "AppKit callback" entry.
- **Last checked:** macOS 27.0, 2026-09-19.

### Text fields in a reorderable `List` row barely take clicks

- **Bug:** in a `List` row with `.onMove`, the drag gesture claims mouse-down before the `TextField` can.
- **Code:** `.moveDisabled(expandedIDs.contains(sel.id))` in `GallerySheet`, plus the hover-cursor and collapse-on-hover logic that depends on it.
- **Test:** remove `.moveDisabled`, open the gallery sheet, expand a selected image and click its alt-text field. The field must focus on the first click.
- **Detail:** `docs/swift-gotchas.md`, the "`TextField` inside a `List` row" entry.
- **Last checked:** before macOS 27, 2026-08-13. The fix may already be unnecessary.

### WebKit drops keystrokes next to a widget decoration

- **Bug:** a `contenteditable="false"` widget next to the caret makes WebKit discard every character typed. Chromium and jsdom don't show the bug.
- **Code:** the `is-untitled` placeholders in `editor.html`, drawn with `::before`/`::after` instead of a `Decoration.widget`.
- **Keep regardless:** the CSS version is simpler than the widget it replaced. Revisit it only if a future feature needs a real widget decoration next to the caret.
- **Detail:** `docs/editor-gotchas.md`, "A widget decoration next to the caret".
- **Last checked:** before macOS 27, 2026-09-12.

### Section picker button slides up after leaving an open inspector

- **Bug:** when a section switch removes the view that owns an open inspector, SwiftUI removes the inspector's split item. In that same layout pass, AppKit places the sidebar's split item at its collapsed position (`{-260, 0}`) and sizes its `NSGlassEffectView` and hosting view to their fitting height (147pt instead of the window's 672pt). The next pass restores them. The newly selected picker segment is the only view with real glass, and its glass animates from the transient position, so it slides up into place. Our own `SplitItemCollapseFix` is not involved: the pass happens without it.
- **Code:** `AppState.switchSection(to:then:)`. It closes both inspectors with animations disabled (`isMediaInspectorOpen`, and `inspectorCloseToken`, which `PostEditorView` watches), then changes the section 10ms later, so the close and the switch land in separate layout passes. The sidebar picker, the + menu and the File menu all switch sections through it.
- **Test:** open Media, select an image, open Media Info, click Posts. The Posts segment must appear in place, with no slide. Repeat from a post with Post Settings open, clicking Media, and with + ▸ Upload Media…. To bypass the workaround, set `selectedSection` directly instead of calling `switchSection`. For a precise check, log the sidebar `NSGlassEffectView`'s frame: it must never drop below the window height.
- **Detail:** `docs/swift-gotchas.md`, "Section switches go through `AppState.switchSection`".
- **Last checked:** macOS 27.0, 2026-10-08.

### Stale caret in an emptied tab title

- **Bug:** in an editable `<button>`, WebKit draws the caret of an empty title above the text line and does not erase it once a character is typed, so a second caret stays on screen.
- **Code:** `TabButton.addNodeView` in `editor.html` renders the tab title as a `<span role="tab">` in the editor; saved markup keeps the `<button>`.
- **Test:** on a new local draft insert Tabs, select a tab title, delete it and type a few characters one at a time, then do the same in the other tab. Only one caret may show, after the typed text. To bypass, delete `addNodeView` from `TabButton` and change the tab CSS selectors back to `button[role="tab"]`.
- **Detail:** `docs/editor-gotchas.md`, "A tab title is edited as a `span`".
- **Last checked:** macOS 27.0, 2026-10-11.

### No autoscroll while dragging a block

- **Bug:** during a native drag, WebKit does not scroll `#editor-wrap` (the editor's scroll container; `body` is `overflow: hidden`) when the pointer is held at or above its top or bottom edge, so a block cannot be dragged past the visible part of a long post.
- **Code:** `autoscroll`, `scrollStep` and `stopAutoscroll` in `installBlockGrip` (`block-grip.js`). During a grip drag, a pointer within 48 px of the container's top or bottom edge scrolls it by up to 18 px per frame, in proportion to how far into that band it is. It stops on drop, `dragend`, or when the drag leaves the container.
- **Test:** on a new local draft, paste about 60 paragraphs, select a word near the bottom and drag it to the top edge of the editor area. Hold it there for several seconds. If the editor scrolls, the bug is gone. The workaround only acts on grip drags, so this text-drag test needs no bypass.
- **Detail:** found by the preflight check in `docs/superpowers/plans/2026-10-31-drag-to-reorder-blocks.md` (Task 0).
- **Last checked:** macOS 27.2, 2026-10-31.

### A click outside every line seats the caret at the block's start or end

- **Bug:** WebKit resolves a click in a block's padding or in the margin between two blocks to the start of the block below, or the end of the block above, whatever the click's x. TextEdit (AppKit's text view) does not do this: with 24pt before and after each paragraph, a click in the gap to the right of the text put the caret at the end of the nearest line (checked 2026-10-31), so this is WebKit's contenteditable behaviour, not the Mac convention. TextEdit puts paragraph spacing inside the line's own rectangle, so it is not a perfect analogue of a margin, and TextEdit has no inset above the first line to test.
- **Code:** `_seatForPress`, the `handleDOMEvents.mousedown` that applies it once ProseMirror has placed its caret (with `handleClick` for a press inside a selection), and `_holdSeatThroughJitter`, in `editor.html`; `clickSeatTarget` in `click-seat.js`. Buttons, image captions and tab, accordion and Details titles are deliberately not covered.
- **Test:** on a new local draft with a Pullquote, click the blank band above its text to the right of the text → the caret goes to the end of the line. Press in the same band, move the pointer a pixel or two and let go → the same. Click the margin between two paragraphs near the right edge → the caret goes to the end of the nearer one, not the start of the next. Since prosemirror-view 1.44.1 the margin case comes out right without the workaround (2026-12-08); the Pullquote band does not.
- **Detail:** `docs/editor-gotchas.md`, "A click outside every line of a block seats the caret at the block's start or end".
- **Last checked:** macOS 27.2, 2026-12-09, on prosemirror-view 1.44.3: the Pullquote band, with and without a small move. The margin case was last checked on 2026-12-08, on 1.44.2.

### Cut and Copy greyed out over a cell selection

- **Bug:** ProseMirror draws a table cell selection with decorations over a collapsed DOM selection, so WebKit's editor reports nothing to copy and the context menu (and Edit menu) disable Cut and Copy, though ⌘C and ⌘X work.
- **Code:** the `beforecopy`/`beforecut` listeners next to the copy and paste listeners in `editor.html`: they cancel the event while the focused editor holds a cell selection, which is WebKit's signal that the page handles the command.
- **Test:** drag across two table cells, right-click inside the selection. Cut and Copy must be enabled, and Copy then paste must bring back the cells.
- **Detail:** cpoteet/Quill#24, bug 15; `test-editor-containers.js` `'a cell selection enables Cut and Copy; a caret leaves them alone'`.
- **Last checked:** macOS 27.2, 2026-11-13.

### WebKit's own Backspace and Delete at an isolating edge

- **Bug:** where an isolating node (image, Buttons, tab or accordion panel, column, Group, table cell) leaves ProseMirror's join with nothing to do, the key is not handled and WebKit's native deletion runs across the boundary; beside the image frame it lost the caret.
- **Code:** `IsolatedEdgeKeys` (priority 1) and the edge rules in `TextblockEdges`, `editor.html`.
- **Test:** Backspace at the start of an image caption and at the start of the first paragraph in a tab panel, then type. Nothing is deleted and the text lands where the caret was.
- **Detail:** `docs/editor-gotchas.md`, "A container a paste or join must not cross is `isolating`".
- **Last checked:** macOS 27.2, 2026-11-13.

### A caret left beside the image frame

- **Bug:** WebKit's arrow keys can put the caret in the image wrapper itself, at the editing boundary beside the `contenteditable=false` frame. ProseMirror reads that as the caption's start or end and never rewrites it, so typed text lands outside the caption, where the node view ignores it, and is never saved.
- **Code:** the `selectionchange` listener that collapses such a caret into the figcaption, `editor.html`.
- **Test:** on a draft with a paragraph, an uncaptioned image and a paragraph, press → at the end of the first paragraph, ↓, and ← or ↑ from the start of the last, typing a letter after each. Every letter is in the caption in code view.
- **Detail:** `docs/editor-gotchas.md`, "An image caption must not be an editing host of its own"; `test-editor-keyboard.js` `'a caret WebKit leaves beside the image frame is moved into the caption'`.
- **Last checked:** macOS 27.2, 2026-11-13.

### Focus handed back to the editor loses the Outline's caret

- **Bug:** when the web view becomes first responder, WebKit restores the page's previous DOM selection, and ProseMirror reads it back over the caret the Outline placed while the pane had focus. Esc from the Outline then put the caret at the start of the post. Return or a double-click on a row did the same, a moment after the reveal (seen on an image row and a heading row, 2026-12-06): it made the web view first responder before placing the caret.
- **Code:** `window.outlineHoldSelection` / `window.outlineFocusEditor` in `editor.html`, called around `makeFirstResponder` by `PostEditorView.focusEditor()` (Esc, ⌃⌘O closing the pane, and Return or a double-click on a row: `revealOutlineRow` reveals without focus, then calls `focusEditor()`).
- **Test:** on a new local draft with a few headings and an image, open the Outline, click a heading row further down, press Esc and type a letter. It must land at the start of that heading. Then click an image row and press Return: the image is selected in the editor and the bar sits beside its row; Return on a paragraph row, then type, lands at its start.
- **Detail:** `docs/editor-gotchas.md`, "The Outline acts on the editor while keyboard focus is in the native pane".
- **Last checked:** macOS 27.0, 2026-12-06.

### A SwiftUI `List` row never receives a custom drop

- **Bug:** inside a `List`, a row with `.draggable` plus `.dropDestination` and `onDragSessionUpdated` / `onDropSessionUpdated` starts its drag but never gets the drop or the session updates, so a section drag cannot dim its rows or draw its own line.
- **Code:** `OutlinePanel.swift` uses the `List`'s own single-row `.onMove`. A section moves by ⌘ held at the drop (`NSEvent.modifierFlags` in `moveRow`, `OutlineGeometry.dragMove`): the heading row is dragged alone and the editor moves its whole section; the next snapshot redraws the list. Holding ⌘ before or during the drag keeps the selection and reaches `.onMove` (checked by hand, 2026-12-05).
- **Test:** swap `.onMove` for `.draggable` + `.dropDestination` on the rows and drag one with real clicks. If the drop lands, a drag that carries the section's rows visibly (the original spec's "Dragging in the Headings view") becomes possible.
- **Detail:** `docs/swift-gotchas.md`, "The Outline's ⌘ section drag is the List's own single-row `.onMove`".
- **Last checked:** macOS 27.0, 2026-12-05.

### A `List` row's drag image keeps a symbol's selected tint and redraws text in the light appearance

- **Bug:** the image the `List` drags is a snapshot of the row in which `Text` with a dynamic colour is redrawn in the unselected style and the light (aqua) appearance, while an `Image` (an SF Symbol, or a template `NSImage`) keeps the white it had on the selected row, and fixed colours stay as they are. In light the symbol vanished on the image's light background; in dark the text and symbols came out near-black on the dark list.
- **Code:** `OutlinePanel.blockLabel` draws glyph markers (the editor grip's SVGs as template images) as `Text(Image(nsImage:))`. The redraw is of an unselected row whose SwiftUI colour scheme is still dark, so in dark every row takes white from that scheme (`OutlinePanel.fixedInkOpacity`): 85% / 55% (100% / 75% under Increase Contrast), selected or not, since the selection is Quill's pale wash with normal text (next entry). Light keeps `.primary` / `.secondary`. Limiting the fixed ink to the selected row was tried and failed: the drag image is drawn as unselected.
- **Test:** on a new local draft with a table, select its Outline row and start a drag (mouse down, move, no drop); capture mid-drag in light and in dark. With `Image` markers, or `.primary` / `.secondary` in dark, the marker or text is unreadable; if both stay legible without them, the workaround can go. Not fixable from SwiftUI: the drag image is translucent, so in light it reads fainter than the row.
- **Detail:** `docs/swift-gotchas.md`, "The Outline's rows are drawn so the List's drag image stays legible, and the pane paints the window background".
- **Last checked:** macOS 27.0, 2026-12-05.

### A `List`'s selection is a solid accent fill with white text, muted differently by each list style

- **Bug:** not a defect so much as a look the system won't let us change: a `List` draws its selection as a solid fill derived from the accent, with white text, and `.listRowBackground` cannot replace it. Each style mutes the accent its own way, so the sidebar's and the Outline's selections did not match (the Outline's measured about #B37829 against the asset's #C77700), and white on #C77700 is about 3.5:1. The inset style also stays emphasized with Quill in the background; the sidebar style turns grey.
- **Code:** `ListSelectionBackground` (`Views/ListSelection.swift`) is each selectable row's `.listRowBackground` in the post list, the Media filter list and the Outline. Its `TableProbe` walks up from the row to its own `NSTableView`, sets `selectionHighlightStyle = .none`, and watches the window's `firstResponder` (KVO) and key state; the row background draws `Color.amberWash(.selection)` while that table, or a view inside it, is first responder of the key window — AppKit's own test for an emphasized selection — and `unemphasizedSelectedContentBackgroundColor` otherwise. With the highlight off, SwiftUI leaves the row's text in its normal colour.
- **Test:** select a row in each list with Quill frontmost, in light and dark: a pale amber wash with dark (light: black) text means it holds; a solid fill with white text means SwiftUI reset the highlight style, which would also show if a later macOS draws the selection outside `NSTableRowView`. Click into the editor: the row turns grey. Arrow keys, a drag in the Outline and ⌘Z must still work.
- **Detail:** `docs/swift-gotchas.md`, "Quill draws its lists' selection: a pale amber wash, not the system's solid fill"; design in `docs/superpowers/specs/2026-12-06-amber-selection-tint-design.md`.
- **Last checked:** macOS 27.0, 2026-12-06, light and dark.

### An inspector holding a `List` shows the sidebar's material, which in dark is not Post Settings' grey

- **Bug:** with a `List` (scroll background hidden) the inspector column shows the sidebar's material: rgb(235,238,238) in light and a wallpaper-tinted rgb(41,36,40) in dark, the same as the left sidebar. Post Settings, a `ScrollView` with no background of its own, shows rgb(235,238,238) in light too, but an opaque rgb(30,30,30) (#1E1E1E) in dark. `windowBackgroundColor` is that #1E1E1E in dark but white in light, so it can't be applied in both.
- **Code:** `OutlinePanel`'s root has `.background(colorScheme == .dark ? Color(nsColor: .windowBackgroundColor) : Color.clear)`.
- **Test:** pixel-scan the Outline and Post Settings with Quill frontmost (`docs/gotchas.md`, "Judge a surface colour from a native-resolution pixel scan"), in light and in dark. If they match in dark without the background, it can go; if light stops matching, the inspector's own surface changed.
- **Detail:** as above.
- **Last checked:** macOS 27.0, 2026-12-05.

### The system calendar ignores a click on a gray day

- **Bug:** in `NSDatePicker`'s calendar, including the pop-up behind SwiftUI's `DatePicker`, clicking a gray day of the next or previous month shows that month but keeps the old date selected. A second click is needed to pick the day.
- **Code:** `Views/Settings/SchedulePicker.swift`: `MonthCalendar` replaces the pop-up, and `DateField` turns AppKit's own off, which SwiftUI can't.
- **Test:** put a plain SwiftUI `DatePicker` in a window, open its calendar and click a gray day once. The field must change to that day. Quill's calendar was also chosen for its looks, so ask before removing it even if this is fixed.
- **Detail:** `Sources/QuillKit/Views/Settings/CLAUDE.md`, "`SchedulePicker` draws its own calendar".
- **Last checked:** macOS 27.3, 2026-12-30.

### Letter-spacing takes WebKit off its fast text path

- **Bug:** any non-zero `letter-spacing` on body text makes WebKit measure it about 14 times slower: 82 ms instead of 6 to lay out a 500-block post.
- **Code:** `.ProseMirror` in `editor.html` sets none; `test-editor.js` fails if it returns.
- **Test:** in Safari's console on a long page of plain paragraphs, time `document.body.offsetHeight` after `innerHTML` is set again, with and without `letter-spacing: -0.003em`. If they match, the spacing could come back.
- **Detail:** `docs/editor-gotchas.md`, "Body text has no letter-spacing".
- **Last checked:** macOS 27.3, 2026-12-30.

### SwiftUI sometimes keeps a removed representable's host view for good

- **Bug:** after a section switch or ⌘W, some `AppKitPlatformViewHost`s of the removed editor stay in memory with the `NSView` they hosted, about a third of them and not the same ones each run.
- **Code:** `EditorContainerView` (`EditorView.swift`) is what SwiftUI hosts; `dismantleNSView` takes the web view out of it.
- **Test:** return the web view itself from `makeNSView`, go to Media and back 16 times, and count `com.apple.WebKit.WebContent` processes. If none are left over in several runs, the container can go.
- **Detail:** `docs/swift-gotchas.md`, "A closed editor's web view is freed by hand".
- **Last checked:** macOS 27.3, 2026-12-30.

## Retired

- **Custom sidebar-width save** (`sidebarWidth` defaults key, written from `onGeometryChange` in `ContentView`) — removed 2026-10-25 on macOS 27.0, once `id: "main"` gave SwiftUI's own split-view key a stable name. Without it a dragged sidebar came back at its width after a quit, a rebuild and a reboot.
- **`Picker` appearance workaround** — removed in `4bc933a` once macOS 27 fixed the stale appearance (`docs/superpowers/plans/2026-09-18-native-ui.md`, Task 9).
