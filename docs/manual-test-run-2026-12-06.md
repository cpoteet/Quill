# Manual test run, 2026-12-06

Scope: trial run of the rewritten `manual-test-pass` skill; §7.3 Outline items only. Time limit: short (user asked for a brief run). Build `f20b5db` (clean tree + skill rewrite). Studio WordPress 7.1.5 at `localhost:8881`. Full-screen computer use, REST.

## Progress

| Section | Status | Notes |
|---|---|---|
| 1 | Plan fix (made) | §7.3 "Toolbar pane buttons" says the View menu lists Hide Sidebar, Show Outline, Show Post Settings in that order; Show Code View sits between Hide Sidebar and Show Outline. The relative order holds. |
| 2 | Plan fix (made) | §7.3 "Outline: keyboard" says Edit → Move Section Up/Down; the items are Edit → Move → Section Up/Down (a submenu with Block Up/Down). |
| 3 | Unresolved | One ⇧⌃⌘↓ press did nothing: after an undo with a paragraph row selected, click the Beta section heading row, press ⇧⌃⌘↓ → no move. Edit → Move → Section Down then worked, and so did the key afterwards. Not reproduced in 4 later tries, 3 of them after a fresh launch with no menu opened (paragraph row selected, click a heading row, ⇧⌃⌘↓/↑ at once). A stale enabled state that opening the menu refreshes would fit, but nothing confirms it. Retry on the next pass. |
| 4 | Harness | Closing a menu with an extra Esc reaches the focused Outline list and hands focus to the editor, which made a ⌘Z look like it worked from the list. Close menus with one Esc per open level. |
| 5 | Quirk | The accordion fixture wraps a `<ul>` in `<!-- wp:paragraph -->`; after a save it comes back as `wp:list`. A fixture oddity, outside this pass's scope. |
| 7.3 Outline items | Partial | Covered: opening/closing, rows, ⌃⌘O ×4, keyboard moves, section moves, save. Not covered: Return/double-click/Esc focus hand-off, plain row drags, right-click menu, post switching, the 40-block and long-post checks, light/dark. VoiceOver and ⌘-drag need a person |

## Resume here

Trial stopped by scope (short run). Resume with the 7.3 Outline items listed as not covered above, on a fresh seeded draft.

## Issues

| # | Sev | Area | What happens | Repro | Seen |
|---|---|---|---|---|---|
| 1 | S3 | Outline, undo | With keyboard focus in the Outline list, ⌘Z does nothing after a move made from the list, and Edit → Undo is greyed out, although the toolbar's Undo button is enabled. After Esc (focus back to the editor) ⌘Z undoes the move. Users who move rows with ⌃⌘↑/↓ in the list and press ⌘Z get no undo. Read, not confirmed: Undo is the standard `undo:` action, which only the WKWebView answers; the Outline's SwiftUI `List` (`OutlinePanel.swift:263`) is a sibling, so with it first responder nothing in the responder chain handles `undo:`. The spec (`docs/superpowers/specs/2026-12-05-document-outline-design.md`) keeps focus in the pane after a move "so the shortcut can be pressed again" and does not exclude ⌘Z there. | 1. Open the Outline on a draft with headings. 2. Click a heading row. 3. ⌃⌘↑. 4. ⌘Z → nothing changes; Edit menu shows Undo disabled. 5. Esc, ⌘Z → the move is undone. | 3/3 (2 in the first session; 1 clean after a fresh launch, no menu opened). **Fixed** later the same day (uncommitted): the list answers Undo / Redo itself; checked in the app (⌘Z, ⇧⌘Z, Edit → Undo, greyed with nothing to undo, focus stays in the list). |

## Observations

| # | Type | Note |
|---|---|---|

## Results

### 7.3 Outline
- Outline: opening, rows — PASS (screenshot). Toolbar button and ⌃⌘O open and close; 12 rows, none for a trailing empty paragraph; headings semibold with text, others type only; no Headings/Blocks switch.
- ⌃⌘O three times — PASS (screenshot, View menu). Third press opens with the list focused (↓ moved the row, not the caret), menu reads Hide Outline, fourth press closes.
- Outline: keyboard — PARTIAL. ⌃⌘↑ twice quickly moved the heading two blocks with focus kept in the list: PASS. ⇧⌃⌘↑/↓ move the whole section to the next boundary and stop at the end: PASS, except one unreproduced miss (observation 3). Edit → Move items enabled with a heading selected: PASS. ⌘Z from the list: FAIL (issue 1). Not done: paragraph ⇧⌃⌘↓ beep, editor ⌃⌘↑, no-mouse pass.
- Each move is one undo step — PASS from the editor (one ⌘Z undid one move).
- Saved result — PASS (REST + validator). After the moves and ⌘S, post 1121's block order matches the Outline; `problems()` returned `[]`.

- Connect it yourself (skill §2 step 4) — PASS. With Quill quit, the guarded script made an application password on Studio and wrote `credentials.json`; the check returned 200 and Quill loaded the post list on it. The password was revoked afterwards.

## Final state

Quill is not running; its window was left at Window → Fill size. `credentials.json` and `ai_settings.json` restored byte-for-byte (`cmp` clean; sha256 `175e5e16…` and `a41db8d1…`, as recorded before the pass); `credentials.json` points at Studio. The application password "Quill manual pass 2026-12-06" was created to test the connect path and then revoked. Post 1121 "QA Outline trial" is in Studio's trash; no `autosaves` rows for it remain. No local drafts were created; the user's "Untitled" local draft and the unsaved changes on "Block Showcase" were not touched. Studio left running. Uncommitted: `.claude/skills/manual-test-pass/SKILL.md`, `docs/testing-plan.md` (two §7.3 wording fixes, techniques moved in from the old skill) and this log.
