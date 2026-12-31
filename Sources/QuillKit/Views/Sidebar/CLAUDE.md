# Sidebar views (SidebarView, PostListRow)

Implementation gotchas specific to this directory. See the root `CLAUDE.md` for architecture, build/test commands, and cross-cutting conventions.

## Known gotchas

Entries shown as a title only have their full text in `docs/swift-gotchas.md`, one line each, so `grep -F` with a phrase from the title prints just that entry (titles hold backticks, so quote it with single quotes). Read it before changing the code it describes: most of these fail silently.

- The sidebar post list is a real `List(selection:)` that compares selection by id; never go back to `ScrollView`+`LazyVStack`
- Quill draws its lists' selection: a pale amber wash, not the system's solid fill
- The search field is an AppKit wrapper so the picker can sit above it, and that is the only reason
- `SidebarSectionPicker` is custom SwiftUI, and `.glassEffect()` is what makes that non-negotiable
- **The picker no longer claims first responder the way `NSSegmentedControl` did — re-verify the search-focus guard after touching it** — the `ClickToFocusSearchField` entry below depends on nothing else in the sidebar taking first responder back. That reasoning was written against `NSSegmentedControl`, which never claims it by design; the picker is now SwiftUI buttons. Scripted clicks cannot test this (see the scripted-clicks gotcha in `docs/gotchas.md`), so it needs real clicks.
- `ClickToFocusSearchField` refuses first responder only while AppKit is assigning it, and that guard is load-bearing
- The sidebar toggle is Quill's own `SidebarToggleButton`, and Refresh/+ appear only once the column is fully on screen
- **Removing the system sidebar toggle also removes the system's View → Show/Hide Sidebar, so Quill adds its own (⌃⌘S)** — the column's visibility is `AppState.sidebarVisibility`, shared by `ContentView`'s split view, `SidebarToggleButton` and the View menu item in `QuillApp`. Keep it in `AppState`: a `@State` in `ContentView` can't be reached from `commands`.
- `.navigationSplitViewColumnWidth` goes on `SidebarView` in `ContentView`, not inside `SidebarView`'s body
- The list never waits for the taxonomies, and its pages are fetched together
- **A list row is `SidebarRow`, a view of its own** — with the background and context menu built in the `ForEach` closure, every selection change rebuilt them for the whole list.
- **Taxonomy cache `clearAll()` is gated on site URL change** — `SidebarView.loadAllSections()` compares a stored `UserDefaults` site URL before calling `clearAll()`. Normal launches serve from the 24-hour SQLite cache; only a site URL change triggers a fresh fetch. Do NOT call `clearAll()` unconditionally — it defeats the cache on every launch.
- `SplitItemCollapseFix(behavior: .sidebar)` sets the sidebar item's `collapseBehavior` to `.useConstraints`; without it a drag-collapse followed by dragging the sidebar back out grows the window
- `.task(id:)` reruns on every view remount, so `lastLoadedCredentials` and `hasCheckedForUpdate` guard the launch loads
- **Delete state in SidebarView** — `itemPendingDelete: PostItem?` drives the confirmation alert; `deleteError: String?` drives the error alert. Both are `@State` locals in `SidebarView`. Setting `itemPendingDelete` non-nil triggers the alert; the confirm button clears it and calls `performDelete` in a `Task`.
- Section switches go through `AppState.switchSection`, never a direct `selectedSection` write, or the picker's selected button slides up
- In Media, `SidebarView` swaps the post list for `MediaSidebarSection()`, below the picker and search field
- **`focusSidebarList` finds the sidebar's table from `NearestTableAnchor`, never by searching the window** — the Outline pane holds a `List` too, and a whole-window search found it first whenever the pane was open. A post clicked while typing in the editor then focused the Outline's table, which the post load tears down, so no list held focus and the new row stayed grey (found 2026-12-06). The anchor sits in the sidebar's own hosting view, so the nearest table above it is the sidebar's.
- **`UpdateChecker` runs once on launch via `.task` in `SidebarView`** — reads the latest release from the GitHub API, strips the tag's `v` prefix, compares with `CFBundleShortVersionString`, and sets `appState.updateAvailable` if newer. `dismiss()` saves the version to `UserDefaults` so it won't reappear. The ephemeral `URLSession` is invalidated after use via `defer { session.invalidateAndCancel() }`.
- **`updateRow` must stay the FIRST row in the `postList` List** — it sat after the `ForEach` until 2026-09-20, which put it below every post. The banner rendered correctly and was visible for the second before the list loaded, then vanished off the bottom of a hundred-row list. Nothing fails and no test catches it.
