# Document outline: see a post's structure and move its parts

> **Revised** by `2026-12-05-outline-single-view-design.md`: one Blocks view, ⌘ on a heading row moves its section, rows name each block's type. That spec wins where they differ.

Issue: [cpoteet/Quill#32](https://github.com/cpoteet/Quill/issues/32). Builds on drag-to-reorder ([cpoteet/Quill#23](https://github.com/cpoteet/Quill/issues/23), `2026-10-31-drag-to-reorder-blocks-design.md`) and change-bar moves (`2026-11-14-change-bars-moves-design.md`).

## Why

A long post has no overview: the only way to see its structure is to read it, and the only way to reach a section is to scroll. Rearranging a long post is worse. The block grip already moves a block or (with ⌘) a whole section, but only by dragging it through the page, so moving the last section to the top means dragging past everything in between.

Navigation alone was judged not worth a release. The value is in moving: see the whole post at once and move any section or top-level block anywhere in one short drag. Gutenberg can't do that: its Outline tab lists headings but moves nothing, and its List View moves blocks but has no idea of a section, so dragging a heading leaves its text behind.

## Goals

- An **Outline** pane in the inspector, with two views:
  - **Headings:** every heading in the post, indented by level. Dragging a top-level heading moves its section.
  - **Blocks:** every top-level block, each labelled with its marker and first line. Dragging one moves it.
- Clicking a row scrolls the editor to that heading or block and puts the caret there.
- The row for where you are is highlighted, following the editor's scroll and the caret.
- The pane updates as the post changes: typing, changing a heading's level, paste, undo, a move from the grip.
- Move Section Up / Move Section Down (and Move Block Up / Down in the Blocks view) from the keyboard and the right-click menu.
- One move is one undo step, shows in the change bars as a move, and renumbers footnotes, exactly as a grip move does.
- Usable with VoiceOver and from the keyboard alone.

## Non-goals

- Moving a block into or out of a container (a paragraph into a Column, an image out of a Group, a list item within a list). Containers move as one unit, as they do with the grip. Chris: "I only care about top-level blocks."
- Changing a heading's level from the outline (promote/demote).
- Word counts per section, or heading-level warnings such as a skipped level. *(My call: Gutenberg's Outline has these; they can come later without changing anything here.)*
- Selecting several rows and moving them together.
- Showing Post Settings or Evaluate at the same time as the outline. The inspector shows one pane at a time.

## Anti-goals

- A move that lands the wrong block or section. Any doubt about whether the pane's list still matches the post means refusing the move, never guessing.
- Typing that lags in a long post because the pane is open.
- Any change to a block's saved HTML caused by moving it from the outline. A block moved from the pane must save exactly as one moved with the grip.
- A new JS dependency.

## Constraints

- **Move logic is reused, not rewritten.** `moveTopLevelBlocks`, `sectionEnd`, `isNoOpMove`, `movableCount` and `generatedTrailingIndex` in `block-move.js`; `_trackMove`, `_selectAfterMove` and `_blockMoveAllowed` in `editor.html`. The outline's entry point must go through the same path as `_dropGripDrag` and `window.moveBlock`, so undo, change bars, footnote renumbering and the code-view / AI-operation / overlay guards come for free.
- **What counts as a section** is the existing rule (drag-to-reorder spec, "Section drag"): a top-level heading and every following top-level block up to the next top-level heading of the same or a higher level, the footnotes list, or the end. A heading inside a container never starts a section.
- **What is listed in the Blocks view** is what the grip can move: top-level blocks up to `movableCount(doc)`, without the generated trailing paragraph (`generatedTrailingIndex`) and without the footnotes list.
- **A new Resources file:** classic `<script>` after `block-move.js` in `editor.html`, with `function` declarations only (gotcha: a top-level `const` is not reachable as `window.x`). `build.sh` already copies the whole Resources directory.
- **macOS 27 / SwiftUI only.** No availability gates.

## Approaches

Three ways were considered for where the outline lives and how a drag is built.

| | Approach | Trade-off |
|---|---|---|
| **A (chosen)** | Native SwiftUI pane in the inspector; the editor sends the list to Swift, and Swift sends moves back | Native accessibility and keyboard; stays visible while writing. Costs: the list can go stale across the bridge, and dragging an H2 that carries its H3 rows needs custom work |
| B | HTML outline inside the editor page, in the left margin | Reuses the grip's drag card and drop line, and can't go stale. But it fights the grip and change bars for the margin, vanishes in narrow windows, and needs hand-built accessibility |
| C | Native pane that moves only from the keyboard | Cheapest, but not the drag Chris asked for, and moving a section across a long post takes many key presses |

Chris chose A. A's two costs are contained: a stale list is refused and redrawn, and the multi-row drag lives in one view with a fallback (see "Dragging in the Headings view").

## The design

### Opening it

- An **Outline** button (`list.bullet.indent` or similar) in the window toolbar, just left of the Post Settings button. It toggles `inspectorPane` between `.outline` and `nil`. *(My call: same pattern as Post Settings.)*
- **View → Show Outline**, shortcut ⌃⌘O, mirrors the button. *(My call: neither the app's menus nor `editor.html` bind ⌃⌘O today.)*
- The menu title that follows focus needs focus state Swift can see. `AppState` gets an "outline has focus" flag that the pane sets, and `QuillApp` reads it.
- `InspectorPane` gains `.outline`. Opening it replaces Settings or Evaluate, as those replace each other today.
- The pane remembers its last view (Headings or Blocks) for the session; Headings on first open. *(My call.)*

### The pane

- Title "Outline", then a segmented **Headings | Blocks** switch, then the list.
- **Headings rows:** heading text, indented by level (H1 flush, each level about 16pt further). An empty heading shows "Empty heading" in secondary text. Headings inside a container are listed in document order with a small container glyph and secondary text; they can be clicked but not dragged, and their tooltip says they move with their container.
- **Blocks rows:** the block's marker from `blockMarker` (¶, h2, Image, Table, Columns, Synced pattern…) and its first line of text, cut off with an ellipsis. Blocks with no text show the marker's label alone ("Image", "Separator"). Headings in this view are in the primary text weight, so sections are still visible in a long list. *(My call.)*
- **Footer:** count ("8 headings" / "143 blocks").
- **Empty state:** Headings view with no headings: "Headings you add appear here." plus a hint that ⌥⌘2 makes a heading. Blocks view is never empty while the editor has content.
- **Two markers, kept visually apart:**
  - **Selected row:** the native list selection, in the accent fill. Keyboard moves and the right-click menu act on it.
  - **Current row:** a 3pt accent bar at the row's leading edge, with no fill. It marks the section the caret is in while you type, or the section at the top of the editor's viewport while you scroll, whichever changed last. In the Blocks view it marks the block rather than the section.
  - Only top-level rows carry the current bar. Headings inside a container sit in their section, so the bar goes on that section's row.
  - After a click on a top-level row the two are on the same row. After a click on a heading inside a container, the selection is on that heading and the bar on its section's row. Otherwise they separate only when you scroll the editor or move the selection with the arrow keys. *(My call.)*

### Navigation

- **Clicking a row:**
  - selects the row;
  - scrolls the editor to that heading or block;
  - puts the caret at its start, using `firstTextblockPos` for blocks with no direct text and a node selection for atoms (images, embeds, separators);
  - **leaves keyboard focus in the pane**, so ⌃⌘↑/↓ then moves that section, as in the prototype Chris tried.
- **Return or a double-click** on a row does the same and then hands keyboard focus to the editor, so you can type there. Going to the editor needs `makeFirstResponder` on the web view first, as Evaluate's `onFindingSelected` does.
- **↑ / ↓** move the selection in the list without moving the editor, as a native list does. *(My call; differs from the prototype, where arrows also jumped.)*
- **⌃⌘O** opens the pane with keyboard focus in the list, and pressing it again while the pane is focused closes it. Esc in the pane hands focus back to the editor. *(My call: this is how the outline is reachable from the keyboard.)*

### Moving

- **Drag:** dragging a movable row shows a drop line between rows; the dragged rows dim. Dropping calls the editor's move. Dropping inside the dragged section (or on its own position) does nothing and adds no undo step.
- **Where drops can land**
  - Headings view: only before a top-level heading of the same or a higher level than the one being dragged, or after the last row (the end of the post, before the footnotes list). An H3 can land before an H3 or an H2. An H2 can land only before an H2 or H1, so it never splits another H2's subsections. The keyboard uses the same set of positions. The intro above the first heading isn't a row, so dropping above the first row puts the section right after the intro. *(My call: moving a section above the intro is rare, and the grip can still do it.)*
  - Blocks view: between any two rows, or after the last.
- **Keyboard**
  - With the pane focused, ⌃⌘↑ / ⌃⌘↓ move the selected row's section (Headings) or block (Blocks) one place.
    - A block moves past the block beside it (`adjacentGap`).
    - A section moves to the nearest drop position, up or down, that would change the order. Only positions before a heading of the same or a higher level count, plus the end of the post. So an H2 swaps with the neighbouring H2 section. An H3 swaps with a neighbouring H3. At the edge of its H2, an H3 crosses into the next H2's section, just after that section's intro text, or into the end of the previous H2's section. *(My call: this keeps an H2 from landing inside another H2's subsections, and makes Up and Down mirror each other. The earlier prototype was cruder.)*
  - With the editor focused, the same keys keep moving the block the caret is in, as now.
  - The Edit menu items stay "Move Block Up / Down" when the editor has focus and read "Move Section Up / Down" when the Headings view has focus. *(My call: one shortcut, its meaning follows focus, and the menu title says which.)*
- **Right-click menu on a row:** Go to Heading (or Go to Block), Move Section Up, Move Section Down (Block in the Blocks view), with unavailable moves disabled.
- **After a move:** one undo step; the change bars mark it as a move; footnotes renumber; the editor scrolls to show the moved section or block and places the caret at its start; **keyboard focus stays in the pane** with the moved row selected, so the shortcut can be pressed again. *(My call.)*
- **Heading levels never change** on a move.
- **When a move is refused** (code view, an AI operation, an open overlay, or a stale list): the system beep, nothing changes, and the editor sends a fresh list.

### The bridge

New Resources file `outline.js` (pure functions, tested in Node), plus thin wiring in `editor.html`.

- **One snapshot per view.** Each view gets its own snapshot, so typing in a paragraph doesn't send anything while the Headings view is showing.
  - **`headingsSnapshot(doc)`:** one entry per heading in document order, with `text`, `level`, `topIndex` (the top-level block it's in), `movable` (true only for top-level headings), and `sectionEnd` for movable ones. It also carries `movableCount`, because a block added or removed elsewhere shifts every `topIndex`.
  - **`blocksSnapshot(doc)`:** one entry per movable top-level block, with `index`, marker `{kind, value, label}`, `text` (first line, plain, trimmed to about 120 characters), and `level` for headings.
  - **`rev`:** both carry it, as a counter the wiring bumps each time it sends a snapshot that differs from the last one.
- **Sending:**
  - Swift calls `window.setOutlineActive(view)` with `"headings"`, `"blocks"` or `null` when the pane opens, switches view or closes. Opening or switching sends a snapshot at once.
  - After a transaction that changes the document, the wiring builds the active view's snapshot and posts `outlineChanged` only if it differs from the last one sent.
  - **Building**, not just posting, runs inside a 250ms throttle. `blockMarker` parses the source of every passthrough block, which matters on a long post.
  - Nothing is built or sent while the pane is closed. *(My call: no cost to typing when the pane isn't open.)*
- **Current row:** a scroll listener (rAF-throttled) and the selection-update hook post `outlineCurrent` with a top-level index, only when it changes. Both are attached only while the pane is open.
- **Row IDs in Swift:** rows need IDs that survive typing, so SwiftUI doesn't rebuild the list on each keystroke. Use the top-level index plus a per-block key that the snapshot keeps stable across text edits (for example, matching the previous snapshot by index and node type when the block count is unchanged). *(Left to the builder: any scheme that keeps IDs stable while typing and correct after a move.)*
- **Moves:** Swift calls `window.moveFromOutline(rev, from, to, gap)`. The editor:
  1. refuses if `_blockMoveAllowed()` is false or `rev` isn't the last one sent;
  2. **rebuilds the active view's snapshot from the live document at call time** and refuses if it differs from the last one sent. This catches a change made inside the 250ms throttle window, before any new `rev` existed: the Blocks view has no other check, since its `to` is always `from + 1`;
  3. runs `moveTopLevelBlocks`, `_trackMove`, dispatch and `_selectAfterMove`, exactly as `_dropGripDrag` does, but keeps keyboard focus in the pane. `_selectAfterMove` calls `.focus()`, so the outline path has to skip that or hand focus back;
  4. on success, posts the new snapshot at once, outside the throttle, and returns `true`, so a quick second ⌃⌘↑ carries the new `rev` and isn't refused. On refusal it returns `false` and posts a fresh snapshot.
- **Navigation:** `window.revealTopLevel(index)` for blocks and section headings, and `window.revealHeading(n)` (nth heading in document order) for headings inside containers.
- **Keyboard moves and drop positions** are computed in Swift from the snapshot (`OutlineGeometry` in the plan): the block rule mirrors `adjacentGap`, and the section rule is the drop-position rule under "Moving". The editor recomputes the section range with `sectionEnd` before it moves anything. *(Changed while planning: the drag already needs these positions in Swift, so one implementation serves both.)*

### Dragging in the Headings view

Dragging an H2 row should visibly carry its H3 rows. SwiftUI's `onMove` moves single rows, so this needs a custom drag (for example, `draggable` / `dropDestination` with the section's rows dimmed and a hand-drawn drop line).

**Fallback** if the custom drag proves awkward: use `onMove` on the heading row alone and send the section move. The editor moves the whole section, the list redraws from the next snapshot, and the result is correct; only the drag itself looks rougher. Try the custom drag first; the fallback is acceptable for a first release. The Blocks view is a flat list and uses `onMove` directly.

### Accessibility

- Rows are list rows with the heading text (or the marker label and first line) as their label, and "Heading 2" etc. as their value.
- Custom accessibility actions on movable rows: Move Up, Move Down, Go to.
- After a move, a VoiceOver announcement: "Moved section Duet: a Native Wrapper above Humidor" (or the block's label). *(My call.)*

## Testing

- **Node** (`Scripts/test-editor-outline.js`, added to `test.sh`):
  - `outlineSnapshot`: headings and blocks for a post with an intro, nested levels, empty headings, headings inside Columns / Accordion / Tabs / Group, a final table with its generated trailing paragraph, and a footnotes list.
  - `moveFromOutline`:
    - an old `rev` is refused;
    - **a document changed after the last snapshot was sent, with the throttle not yet fired, is refused even though the `rev` is current**, in both views;
    - code view is refused;
    - a valid move produces the same document and saved HTML as the grip moving the same range;
    - a successful move posts a new snapshot at once, and a second move using its `rev` succeeds.
  - `headingsSnapshot` doesn't change when typing inside a paragraph, so nothing is posted. `blocksSnapshot` does change.
  - Drop positions in the Headings view: an H2 is never offered a position before an H3.
- **Swift:** drop positions and keyboard targets at the top, bottom and middle, and for an H3 at the edge of its H2; decoding the snapshot, grouping the rows a section drag carries, and the ID-stability rule.
- **Manual pass** (`docs/testing-plan.md` §7, on a new local draft):
  - drag a section and a block both ways in a long post;
  - drop inside its own section;
  - ⌃⌘↑/↓ with focus in the pane and then in the editor;
  - click a heading row and press ⌃⌘↑ twice: the section moves both times (focus didn't leave the pane);
  - ⌃⌘O, then the arrow keys, Return and Esc, with no mouse;
  - the menu title changing with focus;
  - a move while code view is open;
  - typing in a post of a few hundred blocks with the Blocks view open, with no visible lag;
  - VoiceOver through the list and its actions.
- The real-WebKit fixture harness isn't needed: nothing here parses loaded or pasted HTML.
- Update the counts in `docs/testing-plan.md`.

## Docs

- Read `site/CLAUDE.md` before editing the guide, and `Sources/QuillKit/Views/Editor/CLAUDE.md` before adding the pane's Swift file (record any new gotcha there).
- `site/docs.html`: a new "Outline" section near the block-moving text ("Drag the marker to move the block…"), and Keyboard Shortcuts gains ⌃⌘O and the focus-dependent ⌃⌘↑/↓.
- `Sources/QuillKit/Resources/CLAUDE.md`: add `outline.js` to the file list.
- Root `CLAUDE.md`: add `outline.js` to the Resources list.

## Left to the builder

- The exact SF Symbol for the toolbar button.
- The row-ID scheme, within the rule above.
- Throttle intervals, if 250ms proves too slow or too fast on a long post.
- Whether the custom Headings drag or the `onMove` fallback ships first.
