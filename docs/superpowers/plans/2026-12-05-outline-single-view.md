# Outline Single-View Revision Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (or superpowers:subagent-driven-development) to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the Outline's Headings/Blocks switch with one Blocks list in which ⌘ on a heading row moves its whole section (as on the editor's grip), rows name each block's type with a short text hint, and the pane's white background and vanishing drag icons are fixed.

**Spec:** `docs/superpowers/specs/2026-12-05-outline-single-view-design.md`, revising `docs/superpowers/specs/2026-12-05-document-outline-design.md`.

**Starting point:** the first Outline implementation (plan `2026-12-05-document-outline.md`) is complete and **uncommitted** in the working tree, all suites green (`./test.sh` 23/23, Swift 968/64, JS outline 51; `--check-fixtures` 29/29). Read its ledger first: `.superpowers/sdd/2026-12-05-document-outline/progress.md`. It records every ruling, the review fixes, and harness notes (only computer use's `left_click_drag` completes a List drag; background clicks don't reach the web view; typing needs full-screen control).

**Architecture after this plan:** `outline.js` builds one snapshot (`blocksSnapshot`, now with `sectionEnd` on headings). `OutlinePanel` shows one `List` of block rows. A move is a block (`to = from + 1`) or a heading's section (`to = sectionEnd`), sent with the `rev` of the snapshot its indexes came from; the editor validates either shape and accepts any gap.

## Global Constraints

- **No commits.** Chris's `CLAUDE.md`: commit only when asked, after a Codex review (`~/.claude/CLAUDE.md`).
- After every Swift or Resources change, build with exactly: `pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && open Quill.app`. Report a build failure instead of opening.
- Test first for every behaviour change (superpowers:test-driven-development). Pure decisions go in static functions so Swift Testing can reach them.
- `outline.js`: `function` declarations only at top level.
- A move must still go through `moveTopLevelBlocks`, `_trackMove`, dispatch and `_selectAfterMove(..., focus: false)`, and save byte-identical to the grip moving the same range.
- Keep the review fixes: a move's `rev` comes from the snapshot its indexes came from; a move stays in flight until the snapshot carrying its returned `rev` arrives; a ⌃⌘O focus request is dropped when there is nothing to focus.
- Computer-use testing only on a new local draft. If a plan step contradicts the code, stop and tell Chris.

## Review Focus

1. **⌘ held during a row drag.** It must not change the List's selection or cancel the drag (Task 1 spike gates Task 4).
2. **A section dropped at a gap the old rule refused** (an H2 before an H3) saves exactly as the grip's ⌘-drag of the same range (Task 2).
3. **A stale section move.** Geometry from an older snapshot, sent with that snapshot's `rev`, is refused, in both shapes (Task 2).
4. **A heading row dragged without ⌘** moves only the heading (Task 3 drag decision, Task 4 manual).
5. **Removed Headings code leaves nothing behind:** no reference to `OutlineView.headings`, `headingsSnapshot`, `revealHeading`, `appState.outlineView`, and the Edit menu's ⌃⌘↑/↓ always read Move Block (grep in Task 5).

---

### Task 1: Spike, and the two visual defects

**Files:** `Sources/QuillKit/Views/Editor/OutlinePanel.swift`

- [ ] **Step 1: ⌘-drag spike (gate).** On a new local draft with a few headings, in the running app with full-screen control: select a heading row, hold ⌘, drag the row with `left_click_drag` (hold ⌘ via the batch's modifier text, or test by hand with Chris). Check the selection survives and the drop reaches `.onMove` (log `NSEvent.modifierFlags` in `moveBlockRow` temporarily). If ⌘ changes the selection or cancels the drag, **stop and ask Chris** (Option is the fallback, but it means "copy" in a macOS drag). Remove the log.
- [ ] **Step 2: Background.** Add `.scrollContentBackground(.hidden)` to the `List` and `.listRowSeparator(.hidden)` to its rows. Build. Check in the app that the list sits on the same background as Post Settings: sample pixels in one capture (`docs/gotchas.md`, "Judge a surface colour from a native-resolution pixel scan"). Do light, then ask Chris to switch System Settings to Dark (a person's step, `docs/testing-plan.md`) and do dark.
- [ ] **Step 3: Drag icons.** Reproduce: drag a row whose marker is a glyph (Image, Table) and capture mid-drag (a `left_mouse_down`/`mouse_move` drag shows the drag image even though it never drops). Likely cause: the selected, emphasized row renders its content white (`backgroundProminence == .increased`), and that snapshot becomes the drag image on a light background. Fix so the drag image is legible, for example: give marker icons and hint text an explicit colour when `\.backgroundProminence` is `.increased` only while not dragging, or render markers with a style that survives the snapshot. Confirm the cause before choosing; record it in the ledger. Check light and dark.
- [ ] **Step 4: Checkpoint.** Report to Chris with before/after screenshots. No commit.

### Task 2: The editor side

**Files:** `Sources/QuillKit/Resources/outline.js`, `Sources/QuillKit/Resources/editor.html`, `Scripts/test-editor-outline.js`

- [ ] **Step 1: Failing tests** (in `test-editor-outline.js`; rebuild compared arrays with `Array.from`):
  - `blocksSnapshot gives a heading its sectionEnd, and no other block one` (H2 A, P, H3 A1, P, H2 B, SEP: A → 4, A1 → 4, B → index of the generated paragraph; paragraphs have no `sectionEnd`).
  - `a section move from the Blocks view saves as the grip's ⌘-drag does` (move H2 B's section to the gap before the H3, compare `saved()` with `moveTopLevelBlocks` on a fresh load).
  - `a range that is neither one block nor a heading's section is refused`.
  - `a stale section move is refused` (post, structural edit + throttle post, then send the old `rev` with geometry valid under the new snapshot → `false`).
  - Convert or delete every bridge test that calls `setOutlineActive('headings')`, `headingsSnapshot` or `revealHeading`; keep their intent (throttle, refusals, rev, `moved`, setContent, code view, focus, scroll suppression, current row) on the Blocks view.
- [ ] **Step 2:** `node --test Scripts/test-editor-outline.js` → the new tests fail for the right reason.
- [ ] **Step 3: Implement.** `blocksSnapshot` adds `sectionEnd` to heading entries. `moveFromOutline` accepts `to === from + 1`, or `child(from)` a heading and `to === outlineSectionEnd(doc, from)`; drop the Headings branch and `outlineSectionMayLandAt`. Remove `headingsSnapshot`, `_outlineEachHeading`, `outlineHeadingPos`, `revealHeading`, and the Headings branches in `_outlineBuild`, `_outlineRowIndex` and the scroll handler. `setOutlineActive` keeps one accepted value for open.
- [ ] **Step 4:** the outline suite and `test-editor-block-move.js` (122) pass. Build.
- [ ] **Step 5: Checkpoint.** No commit.

### Task 3: The Swift model

**Files:** `Sources/QuillKit/Views/Editor/OutlineModel.swift`, `Tests/QuillTests/OutlineModelTests.swift`, `Tests/QuillTests/PostEditorHelpersTests.swift`, `Tests/QuillTests/EditorCoordinatorTests.swift`

- [ ] **Step 1: Failing tests:**
  - decoding a Blocks body with `sectionEnd` on a heading;
  - `sectionRowIDs(for:in:)`: a selected H2 row tints itself through the row before the next H2/H1; a paragraph row has no section;
  - `dragMove(row:destination:command:rows:snapshot:)`: a heading with ⌘ gives `(rev, from, sectionEnd, gap)`, without ⌘ `(rev, from, from + 1, gap)`; a paragraph with ⌘ is a block move; a drop on its own range is `nil`;
  - `sectionMoveTarget(_:_:up:)` (⇧⌃⌘↑/↓): the nearest section boundary up and down, `nil` at the edges and for a non-heading;
  - `rowLabel(_:)`: heading → its text; paragraph → label "Paragraph" with hint "Alpha body text"; empty paragraph → "Paragraph", no hint; image → "Image", no hint;
  - update or delete tests of removed API (`headingDropCandidates`, `nearestDropGap`, `boundaryIndex`, Headings decoding, Headings `outlineMoveTarget` cases), and the coordinator tests that pass `.headings`.
- [ ] **Step 2:** `swift test --filter "OutlineModelTests|PostEditorHelpersTests|EditorCoordinator"` → fails to compile on the new API.
- [ ] **Step 3: Implement.** `OutlineView` goes (or keeps only what a caller needs); `OutlineSnapshot` drops `headings`; rows carry `sectionEnd` for headings; row IDs keep the three rules. Keep `rev` on every target.
- [ ] **Step 4:** those suites pass. Build.
- [ ] **Step 5: Checkpoint.** No commit.

### Task 4: The pane, menus and keys

**Files:** `OutlinePanel.swift`, `PostEditorView.swift`, `Sources/QuillKit/App/AppState.swift`, `Sources/QuillKit/App/QuillApp.swift`

- [ ] **Step 1: Failing test** for the Edit menu's section items' enablement as a pure function (`PostEditorView.outlineSectionMoveEnabled(selected:snapshot:outlineFocused:)`). Run, see it fail.
- [ ] **Step 2: Implement.**
  - Remove the segmented switch, the empty Headings state and `appState.outlineView`; the pane title stays "Outline", the footer "N blocks".
  - Rows: marker, then `rowLabel` (label primary, hint secondary, one line, tail truncation); headings semibold with their text.
  - ⌘ tint: while the list has focus and a heading row is selected, an `NSEvent` local `.flagsChanged` monitor (installed only while the pane is open, removed on close) sets a `commandHeld` state; rows in `sectionRowIDs` get a light accent tint (the editor's section tint colour).
  - Drag: `.onMove` reads `NSEvent.modifierFlags.contains(.command)` at the drop and sends `dragMove(...)`.
  - Keys: ⌃⌘↑/↓ move the selected block (`moveTarget`, block shape only); new Edit items **Move Section Up / Down** on ⇧⌃⌘↑/↓ (`triggerMoveSectionUp/Down` in `AppState`), enabled per Step 1, routed to `sectionMoveTarget`. The ⌃⌘↑/↓ titles are always "Move Block Up/Down".
  - Context menu: Go to Block; Move Block Up/Down; on a heading, Move Section Up/Down.
  - VoiceOver: keep Move Up / Move Down / Go to; add Move Section Up / Move Section Down on headings; announcements name a section move "Moved section …".
- [ ] **Step 3:** tests pass; build.
- [ ] **Step 4: Manual** (new local draft, full-screen control, `left_click_drag` for drags): the Review Focus items 1 and 4; ⌘ tint on and off; ⇧⌃⌘↑/↓ and ⌃⌘↑/↓; ⌃⌘O still opens/focuses/closes; background and drag icons in light and dark; menu titles.
- [ ] **Step 5: Checkpoint** with screenshots. No commit.

### Task 5: Docs, counts and the full run

- [ ] Guide (`site/docs.html`, read `site/CLAUDE.md` first): rewrite "The Outline" (one list; ⌘ on a heading row moves its section, like the grip; ⇧⌃⌘↑/↓), Keyboard Shortcuts rows; drop the sentence about where a section may land.
- [ ] `docs/testing-plan.md`: suite entries and counts (rerun and correct every touched suite), the five §7.3 Outline steps rewritten for one view.
- [ ] Gotchas: update `Views/Editor/CLAUDE.md` ("The Headings drag is the List's own `.onMove`" becomes the ⌘ drag note), `docs/editor-gotchas.md`, `docs/platform-workarounds.md` (the List drop entry now describes the single-row `.onMove` the ⌘ drag relies on), root/Resources `CLAUDE.md` if `outline.js`'s description changes.
- [ ] Review Focus 5 grep: `grep -rn "OutlineView.headings\|headingsSnapshot\|revealHeading\|outlineView" Sources Tests Scripts` → nothing left.
- [ ] `./test.sh` → all green, counts match. Build, then `./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"` → pass.
- [ ] One fresh reviewer over the whole branch (both plans), then a summary of every change for Chris. No commit until he asks.
