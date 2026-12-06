# Outline: one Blocks view, ⌘ moves a heading's section

Revises `2026-12-05-document-outline-design.md` (cpoteet/Quill#32), which is implemented and uncommitted in the working tree. Everything in that spec stands unless this one changes it. The implementation record, with every decision and its cost, is the ledger at `.superpowers/sdd/2026-12-05-document-outline/progress.md` (git-ignored; read it before starting).

## Why

Chris tried the built pane and asked three things:

- **Why two views?** The Headings view was a short map of a long post, and the only view where dragging moved a section. In practice the Blocks view is the one he works in, and the editor already has a pattern for "the whole section": hold ⌘ on a heading's marker. One view that follows that pattern is simpler, and replaces the weakest part of the build: the Headings drag had to fall back to the List's single-row `.onMove` (a custom drag never got a drop inside a `List`).
- **Expand/collapse sections?** Considered and dropped. Gutenberg doesn't do it either (its List View only folds container blocks, and a heading has no children), and it would add collapse state for little gain.
- **Rows that are just text.** Gutenberg's List View names each block by its type. Quill's Blocks rows show the block's first line, so a long post reads like a wall of prose. The rows should say what each block is, with a hint of which one.

Two defects to fix in the same pass:

- **The list is white.** `.listStyle(.inset)` paints its own opaque background, so the Outline's middle is white while Post Settings and Evaluate sit on the inspector's background.
- **Icons vanish while dragging.** Glyph markers (and possibly text) in the dragged row turn white and disappear against the drag image's light background.

## Goals

- **One list, the Blocks view.** The Headings/Blocks switch goes. Every movable top-level block is a row, as now.
- **⌘ on a heading row means its section**, exactly as on the editor's grip:
  - With a heading row selected and the list focused, holding ⌘ tints the rows of its section (the heading through the block before the next heading of the same or a higher level, the footnotes list, or the end, stopping before the generated trailing paragraph: `outlineSectionEnd`).
  - Dragging a heading row with ⌘ held at the drop moves the whole section. Without ⌘ the heading moves alone.
  - A section dropped from the Outline lands **at any gap**, as the grip's ⌘-drag does (`gapYs`/`nearestGap` in `block-grip.js` offer every top-level gap). The old "only before a heading of the same or a higher level" rule goes, for drags.
- **Keyboard section moves:** **⇧⌃⌘↑ / ⇧⌃⌘↓** move the selected heading row's section one section over (to the nearest section boundary: before the previous or after the next heading of the same or a higher level, or the end), using the existing `adjacentSectionGap` rule. ⌃⌘↑/↓ keep moving the selected block, heading or not, so the list and the editor agree. *(My call: the editor has no keyboard section move to copy; moving a section one block at a time would be useless, and adding ⇧ to the block shortcut reads as "more of the same".)* The Edit menu gains **Move Section Up / Move Section Down** on those shortcuts, enabled only when the Outline has focus and the selected row is a heading. Confirm ⇧⌃⌘↑/↓ are unbound in `QuillApp.swift`, `editor.html` and macOS 27 before using them.
- **Rows say what the block is (the middle ground).** *(Revised after building: Chris dropped the hint, so a non-heading row shows its type alone, as Gutenberg's List View does; VoiceOver still reads the text. Markers are the editor grip's own glyphs and text marks.)*
  - **Headings:** their text, semibold, as now. Headings are the landmarks.
  - **Every other block:** its type label (`blockMarker`'s label: Paragraph, Bulleted list, Image, Table, Group…) in primary text, followed by a short hint in secondary text when the block has text: the first words of its first line, cut by the row width with an ellipsis. Empty blocks show the label alone.
  - Example: `¶ Paragraph  Alpha body text…`, `▦ Table  Col A…`, `▣ Image` (no hint), `h2 Alpha` (heading text).
  - *(My call, the middle ground Chris asked for: Gutenberg's type-only names, plus just enough of the text to tell two paragraphs apart.)*
- **The current-row bar marks the caret's block only.** *(Revised after building, Chris: it no longer follows the editor's scroll. The original spec's "or the section at the top of the editor's viewport" goes; one meaning, as in Word's Navigation pane.)*
- **The pane matches the other inspectors:** no white list background, no row separators, in light and dark.
- **Dragged rows stay legible:** marker icons and text in the drag image are visible in light and dark.

## Non-goals

- Expanding or collapsing sections.
- Rows for headings inside containers (Accordion, Columns, Group, Tabs). They move with their container, and the container's row reveals it. `revealHeading` and the nested-heading listing go.
- A section move by ⌘ in the editor's keyboard path (⌃⌘↑ in the editor still moves the caret's block).

## What goes

- `OutlineView` and the segmented switch, `appState.outlineView`, the empty Headings state ("Headings you add appear here."), `headingsSnapshot`, `outlineHeadingPos`, `_outlineEachHeading` and `revealHeading` in the editor, `outlineSectionMayLandAt` (sections may now land anywhere), and the Headings-only parts of `OutlineGeometry` that no caller needs (`headingDropCandidates`, `headingDropGaps`, `nearestDropGap`, `boundaryIndex`, `draggedRowIDs` if unused). Keep `adjacentSectionGap`'s rule for the keyboard section move, rewritten over the Blocks snapshot.
- The Edit menu's focus-dependent "Move Section Up/Down" titles on ⌃⌘↑/↓ (they become plain Move Block, with the new section items on ⇧).

## The bridge

- **Snapshot:** `blocksSnapshot` gains `sectionEnd` on heading entries (from `outlineSectionEnd`), so Swift can tint a section and build a section move without its own copy of the rule.
- **`moveFromOutline(rev, from, to, gap)`** accepts either a one-block move (`to === from + 1`) or a section move (`child(from)` is a heading and `to === outlineSectionEnd(doc, from)`), at any gap. Every existing refusal stays: closed pane, `_blockMoveAllowed`, an old `rev`, a document changed since the last post, a range that is neither. The `rev` stays bound to the snapshot the indexes came from (review fix #1).
- `setOutlineActive` takes `true`/`false` (or keeps `'blocks'`/`null`; builder's choice, one shape).

## Testing

- **Node:** `blocksSnapshot` carries `sectionEnd` on headings (and not on other blocks), stopping before the generated paragraph; a section move from the Blocks view saves exactly as the grip's ⌘-drag of the same range, at a gap the old rule refused (an H2 landing before an H3); a range that is neither a block nor a section is refused; every bridge test that used the Headings view is moved to Blocks or deleted with its feature.
- **Swift:** the section rows a ⌘ tint covers; the drag result with and without ⌘ (a pure function of row, destination offset and the ⌘ flag); the keyboard section target at the edges; the row label and hint for a heading, a paragraph, an empty paragraph and an image.
- **Manual (the app, a new local draft):** ⌘ held on a selected heading row tints its section; a ⌘-drag moves the section to a gap the old rule refused; a plain drag moves only the heading; ⇧⌃⌘↑/↓ move the section and ⌃⌘↑/↓ the block; the pane background matches Post Settings in light and dark; dragged rows keep visible icons and text in light and dark. **First, before building the ⌘ drag:** check that holding ⌘ during a row drag does not change the List's selection or cancel the drag. If it does, stop and ask Chris; Option is the fallback, but it means "copy" in a macOS drag.
- Update `docs/testing-plan.md` counts and the five Outline steps in §7.3, the guide (`site/docs.html`: the Outline paragraph, Keyboard Shortcuts), and the gotchas that named the Headings view.
