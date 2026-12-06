# Amber selection tint and amber consistency

## Why

Chris found the solid amber selection in the sidebar post list and the Outline heavy, and the two
didn't match. Both were the system's own `List` highlight, drawn from the accent and muted
differently by each list style (the Outline's measured about #B37829 against the asset's #C77700),
with white text on top: about 3.5:1 against #C77700.

## Decided with Chris (mockup, 2026-12-06)

- A selected row in both lists is a soft amber wash with the text in its normal colour:
  **20% amber in light, 28% in dark**, on the accent fill (#C77700 / #BF801E). No amber text.
- The white ring around a selected row's status dot goes.
- Amber should be consistent across the app unless there is a good reason to deviate. Fix:
  1. the two list selections (above);
  2. outlines and lines drawn in Swift in dark use the editor's brighter #F0B450, not #BF801E;
  3. the washes collapse from five strengths to three.

## Approaches

- **Quill draws the selection (chosen).** The system highlight is turned off on each list's own
  table (`selectionHighlightStyle = .none`, found from the row background), and the row background
  draws the wash. Checked in light and dark: highlight gone, normal text, arrow keys, drag, undo and the focus paths work. The ⌘ section tint needs a person (a held ⌘).
- **Lighten the accent asset.** Rejected: white text gets less legible, and buttons and the editor
  change with it.
- **Replace the `List` with a hand-built list.** Ruled out by the sidebar's `CLAUDE.md`.

## Calls made in building it (Claude's)

- **Focus rule:** amber only while the list's table is first responder of the key window (AppKit's
  own test, read through KVO on `firstResponder`, not `@FocusState`, which misses the sidebar's
  `makeFirstResponder`); otherwise the system's unfocused grey
  (`unemphasizedSelectedContentBackgroundColor`). All three lists follow it; before, the Outline
  stayed amber with Quill in the background and the sidebar did not.
- **Media filter list** gets the same tint, so no solid-amber list is left.
- **Wash levels**, one definition in Swift (`Color.AmberWash`) and one in `editor.html`
  (`--amber-wash-*`), both on the accent fill:
  - faint 8% / 11%: the ⌘ section tint (editor grip and Outline), the onboarding info callout (was 12%);
  - selection 20% / 28%: list rows, selected table cells (was 14%);
  - strong 30% / 42%: the table-size picker (was 30% of the brighter dark amber).
  Dark values follow the same 1.4× step Chris chose for the selection.
- **Lines** (`Color.accentLine`): the accent in light, #F0B450 in dark, matching `--accent`.
  Used by the media selection strokes, the featured-image drop target and the Outline's
  current-block bar. With a non-Multicolor system accent, dark lines stay amber like the editor's.
- **Current-block bar** still hides on the selected row: the selection already marks the place.
- **Increase Contrast:** the wash keeps normal text, which is already at full contrast; nothing extra.

## Follow-up (Chris, 2026-12-06)

- The Outline's current-block bar keeps its solid amber: lines are solid, areas are washes.
- A selected Outline row no longer lingers grey once the caret is elsewhere: with the list
  unfocused, a selection on another block than the caret's is cleared (a click in the editor,
  Esc after arrowing). Focus coming back to the list selects the caret's row.
  `OutlinePanel.caretMoveClearsSelection`.
- With the Outline open, a sidebar click no longer focuses the Outline's table:
  `focusSidebarList` searches from inside the sidebar (`NearestTableAnchor`).
- Return or a double-click on an Outline row now reveals first and then hands focus over as
  Esc does (`focusEditor()`). Made first responder before the reveal, WebKit put back the old
  caret a moment later; the cleared selection made that visible as a bar on the wrong row.
- The editor holds back a new caret index until it has posted the rows that index belongs to
  (Codex review): Return at a paragraph's start moved the paragraph's index 250 ms before its
  row, which cleared a selection the caret never left.
