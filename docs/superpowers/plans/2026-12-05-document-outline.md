# Document Outline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An Outline pane in the inspector that lists a post's headings (or its top-level blocks), jumps to them, and moves sections and blocks by drag, keyboard and right-click menu.

**Architecture:** The editor builds a snapshot of the active view in a new `outline.js` (pure functions) and posts it to Swift; a native SwiftUI `OutlinePanel` renders it and sends moves back through `window.moveFromOutline`, which refuses anything stale and then runs the same move path the block grip uses. Drop positions and keyboard targets are computed once, in Swift (`OutlineGeometry`), from the snapshot; the editor recomputes the section range itself before moving.

**Tech Stack:** Swift 6.4 / SwiftUI (macOS 27), WKWebView, Tiptap 3 / ProseMirror in `editor.html`, Node `node:test` + jsdom, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-05-document-outline-design.md`

## Global Constraints

- **No commits.** Chris's `CLAUDE.md`: "Don't commit unless I explicitly ask." Every task ends at a checkpoint that reports what changed; nothing is committed. When Chris asks to commit, run the Codex review first, as `~/.claude/CLAUDE.md` describes.
- After every Swift or Resources change, build with exactly: `pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && open Quill.app`. Report a build failure instead of opening.
- `outline.js` uses `function` declarations only at top level, never a top-level `const`/`let` (root `CLAUDE.md` gotcha: a `const` isn't reachable as `window.x`).
- No new JS dependency; no edit to `bundle-tiptap.sh` or the lockfile.
- Moving must go through `moveTopLevelBlocks`, `_trackMove`, `editor.view.dispatch` and the guard `_blockMoveAllowed()`, exactly as `_dropGripDrag` does. A block moved from the outline must save byte-identical to the same move made with the grip.
- Sections: a top-level heading plus following top-level blocks up to the next top-level heading of the same or a higher level, the footnotes list, or the end (`sectionEnd`). A heading inside a container never starts a section and is never draggable.
- The Blocks view lists top-level blocks `0 ..< movableCount(doc)` except `generatedTrailingIndex(doc, TRAILING_PARAGRAPH_AFTER)`.
- Headings-view drop positions: before a top-level heading whose level ≤ the dragged heading's level, or at the end (`movableCount`); never a no-op position (`isNoOpMove`).
- Nothing is built, posted or listened for while the pane is closed.
- Building and posting a snapshot runs inside a 250ms throttle, except right after a successful outline move and when the pane opens or switches view (immediate).
- Testing-plan counts: if you touch a suite, rerun it and correct its count in `docs/testing-plan.md`.
- Computer-use testing only on a new local draft ("+ New Post"), discarded afterwards.

## Review Focus

1. **Edit, then move before the throttle fires.** Type in a block, then within 250ms drop a row whose `rev` is still current: the move must be refused and a fresh snapshot posted, in both views. (Task 2, `moveFromOutline refuses a document changed since the last post`.)
2. **Two quick keyboard moves.** ⌃⌘↑ twice in the pane must move the section twice: the first success must post the new snapshot immediately so the second carries a current `rev`, and focus must stay in the pane. (Task 2 test `a successful move returns the new rev and posts at once`; Task 6's in-flight guard; Task 7 manual step.)
3. **A post whose only content is an intro, or whose last block is a final table with its generated paragraph.** The Blocks view must not list the generated paragraph, and moving the table down must be a no-op. (Task 1 `blocksSnapshot skips the generated trailing paragraph`; Task 3 `adjacentBlockGap at the last listed block`.)
4. **Headings inside Columns, Accordion, Tabs or Group.** They're listed, clickable, never offered as drag sources, and their `topIndex` is the container's. (Task 1 `headingsSnapshot lists container headings as not movable`; Task 3 `container headings are never drag sources`.)
5. **Switching posts with the pane open.** Selecting another post must show its headings at once, not the previous post's rows or a stale selection. A move made right after the switch must not use the old post's `rev`. (Task 2 `setContent while active posts the new post's snapshot`; Task 4 re-sends `setOutlineActive` on editor ready; Task 5 resets state in `loadItem()`, blocks the pane until `contentLoaded`, re-requests the snapshot when loading finishes, and adds manual steps.)

---

## File Structure

| File | Responsibility |
|---|---|
| Create `Sources/QuillKit/Resources/outline.js` | Pure snapshot builders: `headingsSnapshot`, `blocksSnapshot`, `outlineFirstLine` |
| Modify `Sources/QuillKit/Resources/editor.html` | `<script src="./outline.js">` after `block-move.js`; bridge wiring: `setOutlineActive`, posting, `outlineCurrent`, `moveFromOutline`, `revealTopLevel`, `revealHeading` |
| Create `Scripts/test-editor-outline.js` | Node suite: snapshots and bridge |
| Modify `test.sh` | Run the new suite |
| Create `Sources/QuillKit/Views/Editor/OutlineModel.swift` | `Decodable` snapshot types, `OutlineGeometry` (drop positions, keyboard targets, section rows), stable row IDs |
| Create `Tests/QuillTests/OutlineModelTests.swift` | Swift tests for the above |
| Create `Sources/QuillKit/Views/Editor/OutlinePanel.swift` | The pane: switch, rows, markers, empty state, footer, selection, current bar, drag, context menu, accessibility |
| Modify `Sources/QuillKit/Views/Editor/EditorCoordinator.swift`, `EditorView.swift` | `outlineChanged` / `outlineCurrent` handlers and callbacks |
| Modify `Sources/QuillKit/Views/Editor/PostEditorView.swift` | `InspectorPane.outline`, toolbar button, inspector branch, JS calls, beep on refusal, focus routing |
| Modify `Sources/QuillKit/App/AppState.swift`, `QuillApp.swift` | `triggerToggleOutline`, `outlineHasFocus`, `outlineView`; View → Show Outline (⌃⌘O); Edit menu titles following focus |
| Modify `site/docs.html`, `docs/testing-plan.md`, `Sources/QuillKit/Resources/CLAUDE.md`, `Sources/QuillKit/Views/Editor/CLAUDE.md`, `CLAUDE.md` | Docs |

**Where the gap rule lives:** every drop position and keyboard target is computed in Swift (`OutlineGeometry`), because the drag needs them there and one rule in one place can't drift. The spec has been updated to match. The editor still recomputes `to` with `sectionEnd` and validates the snapshot before moving.

---

### Task 1: Snapshot builders in `outline.js`

**Files:**
- Create: `Sources/QuillKit/Resources/outline.js`
- Modify: `Sources/QuillKit/Resources/editor.html:1744` (add `<script src="./outline.js"></script>` after `block-move.js`)
- Create: `Scripts/test-editor-outline.js`
- Modify: `test.sh` (add `run "JS outline tests"  node --test Scripts/test-editor-outline.js` after the block move line)

**Interfaces:**
- Consumes (from `block-move.js`): `movableCount(doc)`, `sectionEnd(doc, index)`, `generatedTrailingIndex(doc, trailingAfter)`, `blockMarker(node)`.
- Produces:
  - `outlineSectionEnd(doc, index, trailingAfter) -> number`: `sectionEnd(doc, index)`, less one when the section's last block is the generated trailing paragraph. This mirrors `sectionEndFor` in `block-grip.js:163-166`, so an outline move covers exactly the range the grip's ⌘-drag covers, and `_trackMove` marks the same blocks.
  - `headingsSnapshot(doc, trailingAfter) -> { view: 'headings', movableCount: number, headings: [{ text: string, level: number, topIndex: number, movable: boolean, sectionEnd?: number }] }`, where `sectionEnd` comes from `outlineSectionEnd`. Headings in document order, including those nested in containers (`movable: false`, `topIndex` = the container's top-level index, no `sectionEnd`).
    - **Which nested nodes count as headings:** `heading` nodes inside a container, and `accordionHeading` nodes (an Accordion item's title: its own node type, defined in `editor.html` around line 3003, with a `level` attribute defaulting to 3). Tab buttons (`tabButton`) are not headings.
    - Footnotes list contents are never included.
  - `blocksSnapshot(doc, trailingAfter) -> { view: 'blocks', movableCount: number, blocks: [{ index: number, marker: {kind, value, label}, text: string, level?: number }] }`.
  - `outlineFirstLine(node) -> string`: the text of the node's first textblock, read child by child and stopped at the first `hardBreak`. It can't be `node.textContent`: a hard break contributes no text, so `One<br>Two` reads `OneTwo`. Whitespace is collapsed and trimmed, and text longer than 120 characters is cut to 120 ending in `…`. Nodes with no text give an empty string.

- [ ] **Step 1: Write the failing tests** in `Scripts/test-editor-outline.js`. Copy the jsdom `before`/`after` setup, `load`, `block`, `P`, `H`, `SEP`, `FOOTNOTES`, `ACCORDION`, `TABS` and the table/group samples from `Scripts/test-editor-block-move.js:1-133`. **Snapshots are built in the jsdom window's realm, and `node:assert/strict` compares prototypes, so a `.map` over a snapshot array fails `deepEqual` even with correct values. Build every compared array in Node: `Array.from(s.headings, h => [...])`.** The `.map` calls below are shorthand for that. Tests (`describe('headingsSnapshot')`, `describe('blocksSnapshot')`):

```js
test('headingsSnapshot lists top-level headings with level, topIndex and sectionEnd', () => {
  load([P('Intro'), H(2, 'A'), P('a'), H(3, 'A1'), P('a1'), H(2, 'B'), P('b')].join('\n\n'))
  const s = win.headingsSnapshot(doc(), TRAILING())
  assert.equal(s.view, 'headings')
  assert.deepEqual(s.headings.map(h => [h.text, h.level, h.topIndex, h.movable, h.sectionEnd]),
    [['A', 2, 1, true, 5], ['A1', 3, 3, true, 5], ['B', 2, 5, true, 7]])
  assert.equal(s.movableCount, 7)
})
test('headingsSnapshot lists container headings as not movable', () => {
  load([H(2, 'A'), ACCORDION, block('group', `<div class="wp-block-group">${H(3, 'In group')}</div>`)].join('\n\n'))
  const nested = win.headingsSnapshot(doc(), TRAILING()).headings.filter(h => !h.movable)
  assert.deepEqual(nested.map(h => [h.text, h.level, h.topIndex, 'sectionEnd' in h]), [['One', 3, 1, false], ['In group', 3, 2, false]])
})
test('headingsSnapshot does not list tab buttons', () => { /* load([H(2, 'A'), TABS]) -> only 'A' */ })
test('a last section ending in a separator stops before the generated paragraph', () => { /* H2 A, H2 B, separator (+ generated paragraph): B's sectionEnd === index of the generated paragraph, not movableCount */ })
test('headingsSnapshot stops before the footnotes list', () => { /* last sectionEnd === movableCount, and no entry has topIndex >= movableCount */ })
test('headingsSnapshot keeps an empty heading with text ""', () => { /* H(2, '') listed, text '' */ })
test('headingsSnapshot is unchanged by typing inside a paragraph', () => {
  load([H(2, 'A'), P('a')].join('\n\n'))
  const before = JSON.stringify(win.headingsSnapshot(doc(), TRAILING()))
  editor.commands.insertContentAt(doc().child(1).nodeSize + doc().child(0).nodeSize - 1, 'more')
  assert.equal(JSON.stringify(win.headingsSnapshot(doc(), TRAILING())), before)
})
test('blocksSnapshot labels each top-level block with blockMarker and its first line', () => {
  load([P('First line'), H(2, 'Head'), SEP].join('\n\n'))
  const s = win.blocksSnapshot(doc(), TRAILING())
  assert.deepEqual(s.blocks.map(b => [b.index, b.marker.label, b.text, b.level]),
    [[0, 'Paragraph', 'First line', undefined], [1, 'Heading 2', 'Head', 2], [2, 'Separator', '', undefined]])
})
test('blocksSnapshot skips the generated trailing paragraph', () => { /* a final table: the generated paragraph's index is absent, movableCount still counts it */ })
test('blocksSnapshot changes when typing inside a paragraph', () => { /* text differs after insertContentAt */ })
test('outlineFirstLine stops at a hard break and cuts at 120 characters', () => {
  /* '<p>One<br>Two</p>' -> 'One'; a 200-character paragraph -> 120 characters ending in '…' */
})
```

- [ ] **Step 2: Run to confirm failure.** `node --test Scripts/test-editor-outline.js` → FAIL, `win.headingsSnapshot is not a function`.
- [ ] **Step 3: Implement** the four functions in `outline.js` (header comment pointing at the spec) and add the script tag. Walk the document with `doc.forEach` for top level and `node.descendants` inside containers to find nested headings.
- [ ] **Step 4: Run to confirm it passes.** `node --test Scripts/test-editor-outline.js` → all pass. Also `node --test Scripts/test-editor-block-move.js` → still 122 pass.
- [ ] **Step 5: Checkpoint.** Report the files changed; do not commit.

---

### Task 2: The editor bridge

**Files:**
- Modify: `Sources/QuillKit/Resources/editor.html` (new block of functions next to `window.moveBlock`, around line 8217; hook into `editor.on('update')` and the selection-update path)
- Test: `Scripts/test-editor-outline.js` (`describe('bridge')`)

**Interfaces:**
- Consumes: Task 1's snapshot builders and `outlineSectionEnd`; `moveTopLevelBlocks`, `_trackMove`, `_blockMoveAllowed`, `_selectAfterMove`, `firstTextblockPos`, `topLevelPos`, `TRAILING_PARAGRAPH_AFTER`.
- Produces (all on `window`):
  - `setOutlineActive(view: 'headings' | 'blocks' | null) -> void`: sets the active view; a non-null view posts a snapshot at once; `null` cancels any pending throttled build and detaches the scroll/selection listeners.
  - Message `outlineChanged`, body `{ rev: number, snapshot: <headingsSnapshot or blocksSnapshot>, moved?: { from: number, to: number, newFrom: number } }`.
    - `rev` increments each time a posted snapshot differs (by `JSON.stringify`) from the last posted one, **and after every successful move even when the snapshot is identical.** Swapping two sections with the same title and the same number of blocks leaves the Headings snapshot unchanged, but the rows now point at different text.
    - Posted only when it differs, except that `setOutlineActive` with a view always posts.
    - `moved` is present only on the snapshot posted right after a successful `moveFromOutline`, and always is, even when the snapshot itself is identical. `newFrom` is `topLevelIndexAt(newDoc, result.start)`; `result.start` is a document position, not an index. Swift uses `moved` to keep row identity across the move.
  - **Post switches and code view:** while a view is active, the outline posts at once (outside the throttle) from the same two places that call `_postStats()` outside the debounce: the end of `window.setContent` (around line 7686) and leaving code view (around line 7395).
  - Message `outlineCurrent`, body `number` (top-level index of the current section's heading in the Headings view, of the current block in the Blocks view; `-1` before the first heading). **Only top-level rows carry the current bar.** Headings inside a container share their container's `topIndex`, so the bar sits on the section row that contains them. After a click on a nested heading, the selection is on that row and the bar on its section's row. The spec is updated to say so. Posted only when it changes. Source: whichever changed last of the caret (selection update) and the scroll position (rAF-throttled `scroll` listener: the last listed row whose top is at or above 30% of the viewport height, measured with `editor.view.nodeDOM(topLevelPos(doc, i)).getBoundingClientRect()`).
  - `moveFromOutline(rev: number, from: number, to: number, gap: number) -> number | false`: the new `rev` on success, the current `rev` for a no-op, `false` on refusal. Swift takes the `rev` from this return value, through `evaluateJavaScript`'s completion handler, and doesn't wait for the `outlineChanged` message. Otherwise a second ⌃⌘↑ pressed before the main-queue callback runs would carry the old `rev` and be refused.
  - `revealTopLevel(index: number, focusEditor: boolean) -> void` and `revealHeading(ordinal: number, focusEditor: boolean) -> void` (ordinal = position in `headingsSnapshot().headings`). Both:
    - **expand first:** open every collapsed Accordion item or Details that contains the target. Collapse is a node decoration with class `is-collapsed` in `containerChromeKey`'s state (`editor.html` around line 4400). Toggle it by dispatching `tr.setMeta(containerChromeKey, { pos, nodeSize })`, as `toggleContainerCollapse` does;
    - **scroll explicitly**, with `editor.view.nodeDOM(pos)` (or `domAtPos` for a nested heading) and `.scrollIntoView({ block: 'center' })`. ProseMirror's `scrollIntoView()` does nothing when the DOM selection's focus node is outside the editor: `scrollToSelection` in `tiptap-bundle.js` returns early, so with focus in the native pane it would never scroll.

- [ ] **Step 1: Write the failing tests.** Capture posts with `win.webkit.messageHandlers.outlineChanged = { postMessage: m => posted.push(m) }` (and `outlineCurrent` likewise), reset per test in `afterEach`. Use `mock.timers` from `node:test` (or `await new Promise(r => setTimeout(r, 300))`) for the throttle.

```js
test('setOutlineActive posts a snapshot at once', () => {
  load([H(2, 'A'), P('a')].join('\n\n')); win.setOutlineActive('headings')
  assert.equal(posted.length, 1); assert.equal(posted[0].snapshot.view, 'headings')
})
test('an edit posts at most once per 250ms, and only when the snapshot changed', async () => { /* type 5 chars into the heading within 100ms -> 1 post after 300ms; typing in the paragraph -> 0 posts */ })
test('closing the pane cancels a pending post', async () => { /* type in heading, setOutlineActive(null) at once, wait 300ms -> no new post */ })
test('moveFromOutline moves a section exactly as the grip does', () => {
  /* load A-section/B-section; rev = posted.at(-1).rev; moveFromOutline(rev, 2, 4, 0) === rev + 1;
     saved() equals the saved() of the same move done with moveTopLevelBlocks on a fresh load */
})
test('moveFromOutline refuses an old rev and reposts the snapshot', () => { /* rev - 1 -> false, document unchanged, posted.length grew by 1 */ })
test('moveFromOutline refuses a document changed since the last post', () => {
  /* setOutlineActive('blocks'); rev = last; type a char into block 0 (throttle not fired); moveFromOutline(rev, 1, 2, 0) === false; a fresh snapshot is posted */
})
test('moveFromOutline refuses a to that is no longer the section end', () => { /* pass to = sectionEnd - 1 -> false */ })
test('moveFromOutline refuses in code view', () => { /* click #btn-code-view as block-move tests do -> false */ })
test('a successful move returns the new rev and posts at once', () => {
  /* r = moveFromOutline(rev, ...) === rev + 1; posted.at(-1).rev === r without waiting; a second moveFromOutline(r, ...) succeeds */
})
test('swapping two same-titled, same-shaped sections still bumps rev and carries moved', () => {
  /* H2 Features + P, H2 Features + P: snapshot JSON identical after the swap, yet the result is rev + 1 and posted.at(-1).moved is set */
})
test('an outline move marks the same blocks moved as the grip', () => {
  /* H2 A, H2 B, separator: moving B (with outlineSectionEnd) above A marks B and the separator in window._changeBars state, the same as the grip range; A is not marked */
})
test('the snapshot after a move carries moved with newFrom as a top-level index', () => { /* A(1..3) moved to the end of a 6-block post: moved = { from: 1, to: 3, newFrom: 4 } */ })
test('setContent while active posts the new post\'s snapshot', () => { /* setOutlineActive('headings'); load(other post) -> posted.at(-1) lists the other post's headings without waiting */ })
test('leaving code view while active posts a snapshot', () => { /* toggle code view on and off -> one immediate post */ })
test('a no-op drop returns the current rev and adds no undo step', () => { /* gap inside the section; result === rev; editor.can().undo() unchanged */ })
test('moveFromOutline leaves the editor unfocused', () => { /* editor.view.hasFocus() false before and after (stub focus spy on editor.commands.focus) */ })
test('revealTopLevel puts the caret at the block start, node-selects an atom', () => { /* paragraph -> TextSelection at firstTextblockPos; separator -> NodeSelection */ })
test('revealHeading reaches a heading inside an Accordion', () => { /* selection inside the accordion heading */ })
test('revealHeading opens a collapsed Accordion item first', () => { /* collapse the item containing a nested heading; revealHeading -> no is-collapsed decoration on it */ })
test('reveal scrolls with the editor unfocused', () => { /* stub Element.prototype.scrollIntoView to record calls; revealTopLevel(i, false) -> called on that block's DOM node */ })
test('outlineCurrent follows the caret', () => { /* setTextSelection into the B section -> last outlineCurrent post === B's topIndex */ })
```

- [ ] **Step 2: Run to confirm failure.** `node --test Scripts/test-editor-outline.js` → bridge tests FAIL (`setOutlineActive is not a function`).
- [ ] **Step 3: Implement** in `editor.html`. `moveFromOutline` does, in order:
  1. refuse unless `_blockMoveAllowed()` and `rev === _outlineLastRev`;
  2. rebuild the active snapshot from `editor.state.doc`; refuse if `JSON.stringify` differs from the last posted one;
  3. in the Headings view, refuse unless `to === outlineSectionEnd(doc, from, TRAILING_PARAGRAPH_AFTER)`; in the Blocks view, unless `to === from + 1`;

  **Every refusal posts the current snapshot at once** (a new `rev` only if it changed) and returns `false`. That's the spec's "the editor sends a fresh list".
  4. `const result = moveTopLevelBlocks(editor.state, from, to, gap, TRAILING_PARAGRAPH_AFTER)`; a `null` result (no-op) returns the current `rev` and posts nothing;
  5. `_trackMove(result.tr, from, to, result.start)`, dispatch, then place the caret like `_selectAfterMove(result.start, null)` **without** calling `.focus()`: add a `focus` parameter to `_selectAfterMove` defaulting to `true`, and pass `false` here;
  6. bump `rev` and post the new snapshot with `moved`, immediately (bypassing the throttle, and even if identical), then return the new `rev`. Scroll the moved block into view with the same explicit scroll the reveal functions use.
  `revealTopLevel(i, focusEditor)` reuses the same selection logic with `focus = focusEditor`, plus the expand-and-scroll steps above.
- [ ] **Step 4: Run to confirm it passes.** `node --test Scripts/test-editor-outline.js` and `node --test Scripts/test-editor-block-move.js` → all pass (the `_selectAfterMove` default keeps existing behaviour).
- [ ] **Step 5: Checkpoint.** Report; do not commit.

---

### Task 3: Swift snapshot model and `OutlineGeometry`

**Files:**
- Create: `Sources/QuillKit/Views/Editor/OutlineModel.swift`
- Create: `Tests/QuillTests/OutlineModelTests.swift`

**Interfaces:**
- Produces (**all `public`**, with public members and initializers: `OutlineView` is a public `AppState` property and `OutlineSnapshot` a parameter of `EditorView`'s public initializer, so internal types won't compile):
  - `enum OutlineView: String, Codable { case headings, blocks }`
  - `struct OutlineHeading: Decodable, Equatable { let text: String; let level: Int; let topIndex: Int; let movable: Bool; let sectionEnd: Int? }`
  - `struct OutlineBlock: Decodable, Equatable { let index: Int; let marker: OutlineMarker; let text: String; let level: Int? }` with `struct OutlineMarker: Decodable, Equatable { let kind: String; let value: String; let label: String }`
  - `struct OutlineMove: Equatable { let from: Int; let to: Int; let newFrom: Int }`
  - `struct OutlineSnapshot: Equatable { let rev: Int; let view: OutlineView; let movableCount: Int; let headings: [OutlineHeading]; let blocks: [OutlineBlock]; let moved: OutlineMove? }` with `static func decode(_ body: Any) -> OutlineSnapshot?` (body is the WKScriptMessage `[String: Any]`; the inactive view's array is empty).
  - `struct OutlineRow: Identifiable, Equatable { let id: Int; let ordinal: Int; let topIndex: Int; let level: Int?; let title: String; let marker: OutlineMarker?; let movable: Bool; let sectionEnd: Int? }`, where `ordinal` is the position in the snapshot's list (used for `revealHeading`).
  - `enum OutlineGeometry`:
    - `static func rows(_ s: OutlineSnapshot, previous: [OutlineRow]) -> [OutlineRow]`. **Row IDs.** "Kind" below is `marker?.value ?? "heading"`. Apply the first rule that fits:
      1. **`s.moved` is present:** map each previous row's `topIndex` through `indexAfterMove`, and reuse its ID for the new row with that `topIndex`, kind and level, and the same `ordinal` offset within that block, for nested headings. Rows with no match get fresh IDs. This is what keeps the selection on the moved section when two sections have the same shape.
      2. **Same count and the same (`topIndex`, kind, level) sequence as `previous`:** reuse `previous[i].id`. Typing changes only titles, so every ID survives.
      3. **Otherwise:** walk both lists in order, and match each new row to the first unused previous row with the same (kind, level, title), ignoring `topIndex`. Unmatched rows get fresh IDs.
      Fresh IDs come from a counter above the largest previous ID.
    - `static func indexAfterMove(_ i: Int, _ m: OutlineMove) -> Int`: with `n = m.to - m.from`:
      - an index inside `[from, to)` becomes `m.newFrom + (i - m.from)`;
      - any other index becomes `j = i >= m.to ? i - n : i`, then `j >= m.newFrom ? j + n : j`.
    - `static func sectionRange(of row: OutlineRow) -> Range<Int>?` → `row.topIndex ..< row.sectionEnd!` for movable heading rows, `nil` otherwise.
    - `static func draggedRowIDs(_ row: OutlineRow, in rows: [OutlineRow]) -> Set<Int>` → the row plus every following row with `topIndex < sectionEnd` (Headings view).
    - `static func headingDropCandidates(for row: OutlineRow, in s: OutlineSnapshot) -> [Int]` → ascending `topIndex` of movable headings with `level <= row.level`, plus the end gap, **including** the dragged section's own positions. The end gap is the last movable heading's `sectionEnd`, which already stops before the generated paragraph and the footnotes list, so dropping or moving the last section down is a no-op and its Down action is disabled. The drag snaps the pointer to the nearest candidate. A candidate where `gap >= from && gap <= to` means drop inside or onto its own section: draw the line dimmed and do nothing on drop, as the spec says.
    - `static func headingDropGaps(for row: OutlineRow, in s: OutlineSnapshot) -> [Int]` → `headingDropCandidates` without the no-op ones (`gap >= from && gap <= to`). Used by the keyboard and the right-click menu.
    - `static func adjacentSectionGap(_ row: OutlineRow, _ s: OutlineSnapshot, up: Bool) -> Int?` → the nearest element of `headingDropGaps` below `from` (up) or above `to` (down), else `nil`.
    - `static func adjacentBlockGap(_ index: Int, _ s: OutlineSnapshot, up: Bool) -> Int?` → up: `index == 0 ? nil : index - 1`; down: `nil` when `index` is the last block in `s.blocks` (the generated trailing paragraph isn't listed, and moving a final table past it is a no-op in `moveTopLevelBlocks`; see `Scripts/test-editor-block-move.js:265`), else `index + 2`.
    - `static func blockDropGap(moving from: Int, toRowOffset offset: Int, in rows: [OutlineRow], movableCount: Int) -> Int` → the `topIndex` of `rows[offset]`, or `movableCount` when `offset == rows.count` (for SwiftUI `onMove`'s destination offset).

- [ ] **Step 1: Write the failing tests** (`@Suite struct OutlineModelTests`), with a helper that builds snapshots for: Intro, H2 A (1), P, H3 A1 (3), P, H2 B (5), P, Accordion with nested H3 (7), H2 C (8), P — `movableCount` 10.

```swift
@Test func decodesAHeadingsMessage()            // [String: Any] body -> fields; missing sectionEnd on a nested heading decodes as nil
@Test func rowIDsSurviveATitleEdit()            // same structure, one changed title -> identical IDs
@Test func rowIDsAfterAMoveFollowTheirRows()    // snapshot with moved {from 1, to 5, newFrom 4} (A-section dropped at gap 8, after B and its Accordion): rows titled A and A1 keep their IDs
@Test func swappingSameShapedSectionsKeepsIdentity() // H2 X + P, H2 Y + P; moved {from 0, to 2, newFrom 2}: X's ID is now at topIndex 2, Y's at 0 (positional reuse would get this wrong)
@Test func indexAfterMoveMapsInsideAndOutsideTheRange() // m {from 1, to 3, newFrom 4} on 7 blocks (new order [0,3,4,5,1,2,6]): 0->0, 1->4, 2->5, 3->1, 4->2, 5->3, 6->6
@Test func noMoveAndAChangedStructureMatchesByTitle() // a paragraph added above B: B and its H3 keep their IDs by (kind, level, title)
@Test func draggedRowsOfAnH2IncludeItsH3s()     // dragging A -> IDs of A and A1, not B
@Test func headingDropGapsForAnH2()             // A (1..<5): candidates [1, 5, 8, 10], no-ops 1 and 5 removed -> [8, 10]; never 3
@Test func headingDropGapsForAnH3()             // A1 (3..<5): candidates [1, 3, 5, 8, 10], no-ops 3 and 5 removed -> [1, 8, 10]
@Test func adjacentSectionGapMirrorsUpAndDown() // B (5..<8): up -> 1, down -> 10; A up -> nil; C down -> nil
@Test func anH3AtTheEdgeCrossesIntoTheNextSection() // A1 down -> 8 (end of B, which has no H3); A1 up -> 1 (before A)
@Test func containerHeadingsAreNeverDragSources() // nested Accordion heading row: movable false, sectionRange nil
@Test func adjacentBlockGapAtTheLastListedBlock() // blocks [P 0, table 1] with movableCount 3 (generated paragraph at 2, unlisted): table down -> nil; P down -> 2; P up -> nil
@Test func droppingASectionOntoItselfIsANoOp()   // B (5..<8): candidates include 5 and 8; the nearest candidate to B's own row is 5, which is a no-op
@Test func blockDropGapAtTheEnd()               // offset == rows.count -> movableCount
```

  For `anH3AtTheEdgeCrossesIntoTheNextSection`, assert the value the rule produces and check it against the spec's sentence ("just after that section's intro text"): with this fixture B has no H3, so the next allowed gap after `to` (5) is before C at 8, i.e. the end of B's section. Add a second fixture where B has an H3 at index 7, and assert A1 down → 7 (just after B's intro).

- [ ] **Step 2: Run to confirm failure.** `swift test --filter OutlineModelTests` → compile failure (types don't exist).
- [ ] **Step 3: Implement** `OutlineModel.swift` with the signatures above.
- [ ] **Step 4: Run to confirm it passes.** `swift test --filter OutlineModelTests` → all pass.
- [ ] **Step 5: Checkpoint.** Report; do not commit.

---

### Task 4: Wiring the messages into Swift

**Files:**
- Modify: `Sources/QuillKit/Views/Editor/EditorView.swift` (register `outlineChanged` and `outlineCurrent` next to `statsChanged` at line 133; add `onOutlineChanged: ((OutlineSnapshot) -> Void)?` and `onOutlineCurrent: ((Int) -> Void)?` parameters, passed through like `onStatsChanged` at lines 40/72/103/161/191)
- Modify: `Sources/QuillKit/Views/Editor/EditorCoordinator.swift` (cases next to `"statsChanged"` at line 227: decode with `OutlineSnapshot.decode`, call on the main queue)
- Test: `Tests/QuillTests/EditorCoordinatorTests.swift`, in the `EditorCoordinatorBridgeTests` suite (line 291), where the `deliver` helper lives

**Interfaces:**
- Consumes: `OutlineSnapshot.decode(_:)` (Task 3).
- Produces: `EditorView(..., onOutlineChanged:, onOutlineCurrent:)`.

- [ ] **Step 1: Write the failing test** in `EditorCoordinatorBridgeTests`. Use that file's `Message` subclass and `deliver(_:_:)` helper (around lines 274–311): set `coordinator.onOutlineChanged` and `onOutlineCurrent` in the harness, call `deliver("outlineChanged", body)`, and await the main queue as the file's other async message tests do.
  - `outlineChangedMessageReachesTheCallback`: a valid body gives the callback a snapshot with the right `rev` and `moved`.
  - `malformedOutlineMessageIsIgnored`: no callback.
  - `outlineCurrentMessageReachesTheCallback`.
- [ ] **Also in this task:** when the editor becomes ready, the coordinator re-sends `window.setOutlineActive?(<view or null>)`, as it does `setAIEnabled` at `EditorCoordinator.swift:609`. Add `var outlineView: OutlineView?` to the coordinator, kept in sync from `EditorView.updateNSView`, the way `aiEnabled` is.
- [ ] **Step 2: Run to confirm failure.** `swift test --filter EditorCoordinatorBridgeTests` → fail.
- [ ] **Step 3: Implement** the handler registration, coordinator cases and pass-through.
- [ ] **Step 4: Run to confirm it passes**, then build with the Global Constraints command → the app opens.
- [ ] **Step 5: Checkpoint.** Report; do not commit.

---

### Task 5: The Outline pane, navigation and the current row

**Files:**
- Create: `Sources/QuillKit/Views/Editor/OutlinePanel.swift`
- Modify: `Sources/QuillKit/Views/Editor/PostEditorView.swift` (`InspectorPane` at line 4; toolbar `ToolbarItem` at line 393; `inspectorContent` at line 468; the `EditorView(...)` call around line 160)
- Modify: `Sources/QuillKit/App/AppState.swift` (`@Published public var outlineView: OutlineView = .headings`, kept for the session)

**Interfaces:**
- Consumes: Tasks 2–4.
- Produces: `OutlinePanel(snapshot: OutlineSnapshot?, current: Int, view: Binding<OutlineView>, selection: Binding<OutlineRow.ID?>, onReveal: (OutlineRow, _ focusEditor: Bool) -> Void, onMove: (_ from: Int, _ to: Int, _ gap: Int) -> Void)`; `onMove` is wired in Task 6.

Behaviour (from the spec, "The pane" and "Navigation"):
- Header "Outline"; `Picker` with `.segmented` style, options "Headings" / "Blocks"; footer count "N headings" / "N blocks" in secondary text.
- Headings rows: indent `16 * (level - 1)` pt; empty title → "Empty heading" in secondary text; nested rows show `Image(systemName: "square.stack")` and secondary text, tooltip "Moves with its container".
- Blocks rows: marker (text markers as a monospaced caption, glyph markers as an SF Symbol from a small `marker.value → symbol` map in `OutlinePanel.swift`) then the first line; empty text shows `marker.label`; heading rows use primary weight, others regular.
- Empty Headings view: "Headings you add appear here." and, in secondary text, "Press ⌥⌘2 to make a heading."
- Current row: a 3pt accent-coloured bar at the leading edge, no fill; selection is the native `List(selection:)`.
- Click: selects, calls `onReveal(row, false)` → `revealTopLevel(topIndex, false)` (or `revealHeading(ordinal, false)` for nested headings). Return or double-click: `onReveal(row, true)` after `editorWebView.window?.makeFirstResponder(editorWebView)`. Esc in the list: `makeFirstResponder` on the web view.
- **Post switch and loading:**
  - `loadItem()` resets the outline snapshot, rows, selection and current index to empty, per the `Views/Editor/CLAUDE.md` gotcha that per-post resets belong there, not in `.onChange(of: item.id)`.
  - While `!editorReady || !contentLoaded`, the pane shows no rows and accepts no clicks or moves. The loading cover (`PostEditorView.swift:211`) covers only the web view, and the inspector sits outside it. During a remote load the editor first shows a cached copy and then the fetched one, whose `setContent` cancels pending content posts, so a move made on the cached copy would be lost.
  - When `contentLoaded` becomes true with the pane open, Swift calls `setOutlineActive(view)` again, which always posts. Don't rely on `setContent` to post: `EditorCoordinator.setContent` skips the push when the new post's HTML and footnotes match the old one's (`EditorCoordinator.swift:518`), as with two empty drafts.
- `PostEditorView`: `InspectorPane.outline`; toolbar button `Image(systemName: "list.bullet.indent")`, `.help("Outline")`, toggling `.outline`/`nil`, placed before the Post Settings button; `.onChange(of: inspectorPane)` and `.onChange(of: appState.outlineView)` call `setOutlineActive('headings'|'blocks'|null)`; `@State` holds the latest snapshot, rows (via `OutlineGeometry.rows(_:previous:)`) and current index.

- [ ] **Step 1: Write the failing test** for the one pure piece: `OutlinePanel.markerSymbol(_:) -> String` mapping every glyph value `blockMarker` emits (`quote image gallery embed table columns group buttons chevron accordion tabs synced html`) to a non-empty SF Symbol name, in `OutlineModelTests`. `swift test --filter OutlineModelTests` → fail.
- [ ] **Step 2: Implement** `OutlinePanel` and the `PostEditorView` wiring.
- [ ] **Step 3: Run** `swift test --filter OutlineModelTests` → pass; build with the Global Constraints command.
- [ ] **Step 4: Verify in the app** on a new local draft with three H2 sections, one H3, an Accordion and a final table:
  - the toolbar button opens and closes the pane;
  - both views list the right rows; the generated paragraph after the table is absent;
  - typing in a heading updates its row; typing in a paragraph doesn't redraw the Headings list;
  - click scrolls and places the caret with focus left in the list, and Return moves focus to the editor;
  - the current bar follows scrolling and the caret;
  - with the pane open, switching to another post lists the new post's headings once it has loaded, with no rows left over from the previous post and nothing selected; switching between two empty drafts shows the empty state, not a blank pane;
  - while a remote post is loading, the pane shows no rows and rejects clicks and moves.
- [ ] **Step 5: Checkpoint.** Report with a screenshot; do not commit.

---

### Task 6: Moving: drag, right-click menu, accessibility

**Files:**
- Modify: `Sources/QuillKit/Views/Editor/OutlinePanel.swift`
- Modify: `Sources/QuillKit/Views/Editor/PostEditorView.swift` (`onMove` → `evaluateJavaScript("window.moveFromOutline(\(rev), \(from), \(to), \(gap))")`. A number result becomes the current `rev`; a `false` result calls `NSSound.beep()`. Ignore a move request while one is in flight, so two quick shortcut presses can't both use the same `rev`.)

**Interfaces:**
- Consumes: `OutlineGeometry.draggedRowIDs`, `headingDropCandidates`, `headingDropGaps`, `adjacentSectionGap`, `adjacentBlockGap`, `blockDropGap`, `sectionRange` (Task 3); `moveFromOutline` (Task 2).
- Produces: `PostEditorView.moveFromOutline(from:to:gap:) async -> Bool`, used again by Task 7.

Behaviour:
- **Blocks view:** `List` with `.onMove`; destination via `blockDropGap`; `to = from + 1`.
- **Headings view:** custom drag on movable rows (`.draggable` with a transferable carrying the row ID, `.dropDestination` on the list). During a drag, the rows in `draggedRowIDs` render at 35% opacity. An accent 2pt line is drawn at the position in `headingDropCandidates` nearest the pointer, dimmed when that position is a no-op. A drop at a no-op position does nothing and sends nothing. If this proves unworkable, use the spec's fallback (`.onMove` on movable heading rows, mapping the destination to the nearest `headingDropCandidates` entry and ignoring no-ops) and say so at the checkpoint.
- **Right-click menu** on each row: "Go to Heading" / "Go to Block"; "Move Section Up/Down" (Headings, movable rows) or "Move Block Up/Down" (Blocks), disabled when the adjacent gap is `nil`.
- **Accessibility:**
  - Each row's label is its title (or marker label plus first line), and its value is "Heading N".
  - `.accessibilityAction(named: "Move Up")`, `"Move Down"` and `"Go to"` on movable rows.
  - After a successful move, post `NSAccessibility.post(element:notification: .announcementRequested, userInfo: [.announcement: "Moved section \(title) above \(next)"])`. Use "below \(previous)" when the section lands last, and the marker label in place of "section" in the Blocks view.
- After a successful move, the moved row stays selected (match by its new `topIndex` in the next snapshot) and focus stays in the list.

- [ ] **Step 1: Write the failing test** for the one pure piece added here: `OutlineGeometry.announcement(movedTitle:kind:gap:in:) -> String`, which builds the VoiceOver text. Cover above / below-last / block-label cases in `OutlineModelTests`. Run it and confirm it fails.
- [ ] **Step 2: Implement** the drag, menu, accessibility and `onMove` wiring.
- [ ] **Step 3: Run** `swift test --filter OutlineModelTests` → pass; build.
- [ ] **Step 4: Verify in the app** (new local draft, long enough to scroll, about 40 blocks):
  - drag an H2 section up and down, and an H3 section across an H2 boundary;
  - drop inside its own section: nothing happens and there's no undo step;
  - drag a single block in the Blocks view;
  - ⌘Z restores each move in one step, and the change bars show moves;
  - the right-click menu items work and are disabled at the edges;
  - with code view open, a drop beeps and changes nothing;
  - with VoiceOver, row actions move a section and the announcement is read.
- [ ] **Step 5: Checkpoint.** Report with screenshots; do not commit.

---

### Task 7: Keyboard, menus and focus

**Files:**
- Modify: `Sources/QuillKit/App/AppState.swift` (`@Published public var outlineHasFocus = false`, `@Published public var triggerToggleOutline = false`)
- Modify: `Sources/QuillKit/App/QuillApp.swift:71-81` (titles) and `:108` (View menu)
- Modify: `Sources/QuillKit/Views/Editor/PostEditorView.swift:422-431` (routing) and `OutlinePanel.swift` (`@FocusState` → `appState.outlineHasFocus`)

**Interfaces:**
- Consumes: `adjacentSectionGap`, `adjacentBlockGap` (Task 3); `moveFromOutline(from:to:gap:)` (Task 6).

Behaviour:
- **View → "Show Outline" / "Hide Outline", ⌃⌘O.**
  - The command sets `triggerToggleOutline`, which `PostEditorView` handles:
    - pane closed, or showing another pane: open the Outline and focus the list;
    - Outline open and focused: close it and focus the editor;
    - Outline open but not focused: focus the list.
  - Disabled unless `appState.editorIsMounted`.
- **Edit menu titles:**
  - "Move Section Up/Down" when `outlineHasFocus && outlineView == .headings`;
  - "Move Block Up/Down" otherwise, including when the Blocks view has focus.
  - The shortcuts stay ⌃⌘↑ / ⌃⌘↓.
- **Routing in `PostEditorView`'s `triggerMoveBlockUp/Down` handlers:**
  - if `appState.outlineHasFocus`, move the selected row with `adjacentSectionGap` (Headings view) or `adjacentBlockGap` (Blocks view) through `moveFromOutline`, and beep when the gap is `nil` or the move is refused;
  - otherwise, the existing `moveBlock('up'|'down')`.

- [ ] **Step 1: Write the failing test** for the routing decision as a pure function: `PostEditorView.outlineMoveTarget(selected: OutlineRow?, snapshot: OutlineSnapshot?, outlineFocused: Bool, up: Bool) -> (from: Int, to: Int, gap: Int)?`. It returns `nil` when not focused, nothing is selected, the row isn't movable, or there's no adjacent gap. Add cases for both views to `PostEditorHelpersTests`. Run and confirm it fails.
- [ ] **Step 2: Implement** the menus, focus flag, toggle and routing.
- [ ] **Step 3: Run** `swift test --filter PostEditorHelpersTests` → pass; build.
- [ ] **Step 4: Verify in the app:**
  - ⌃⌘O opens the pane with the list focused;
  - ↑/↓ move the selection without scrolling the editor;
  - **click a heading row, press ⌃⌘↑ twice: the section moves twice** (Review Focus 2);
  - the Edit menu reads "Move Section Up" while the Headings view has focus, and "Move Block Up" after Esc;
  - in the editor, ⌃⌘↑ moves only the caret's block;
  - ⌃⌘O again closes the pane and returns focus to the editor;
  - a full pass with no mouse: open, choose, move, Return to edit.
- [ ] **Step 5: Checkpoint.** Report; do not commit.

---

### Task 8: Docs, test counts and the full run

**Files:**
- Modify: `site/docs.html` (read `site/CLAUDE.md` first). Add a new "Outline" section after the block-moving paragraphs near line 322. Add rows to the Keyboard Shortcuts list near line 614: ⌃⌘O (Show or hide the Outline), and a note on ⌃⌘↑/↓ moving the section when the Outline has focus.
- Modify: `docs/testing-plan.md`:
  - new "JS outline tests" section, listing each test name with one line on why it exists;
  - new `OutlineModelTests` entries, and the new `EditorCoordinatorTests` and `PostEditorHelpersTests` entries;
  - corrected Swift totals and suite counts;
  - manual steps in §7, next to the real-drag steps that the block-move section points to as §7.3: Task 6 step 4, Task 7 step 4, and typing in a post of several hundred blocks with the Blocks view open with no visible lag.
- Modify: `Sources/QuillKit/Resources/CLAUDE.md` (add `outline.js` to the file list), `Sources/QuillKit/Views/Editor/CLAUDE.md` (any gotcha found in Tasks 5–7, such as the focus behaviour of `_selectAfterMove`), root `CLAUDE.md` (add `outline.js` to the Resources list).

- [ ] **Step 1: Write the docs** above.
- [ ] **Step 2: Run everything.** `./test.sh` → every suite passes, with counts matching `docs/testing-plan.md`. Then build, and run `./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"` → passes (nothing should have changed there; this confirms it).
- [ ] **Step 3: Checkpoint.** Summarize every change across the plan for Chris; do not commit.
