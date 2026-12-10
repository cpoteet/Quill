# Manual test run 2026-12-09 — editor focus

- **Started:** 19:49:54; paused 19:54–20:30 for the user. **Time box after resume:** stop testing at 21:35, cleanup done by 21:50.
- **Scope:** editor only, HIGH risk first: (1) code view §7.6/§7.22, (2) alternate delete keys, (3) inserting while something is selected + §7.23, (4) paste in hard places §7.28, (5) galleries and images §7.4. MEDIUM if time: (6) block settings §7.24, (7) tables §7.25, (8) footnotes §7.20, (9) undo integrity.
- **Build:** `d208bd7` (dirty: `docs/testing-plan.md`, untracked run logs; no source changes).
- **Studio:** `http://localhost:8881`, WordPress 7.2.
- **Known issues:** #1–#21 are in `docs/manual-test-run-2026-12-09-full.md`; not re-reported here. New issues start at #22.

## Progress

| Section | Status | Notes |
|---|---|---|
| Setup | Done | full-screen control granted |
| 1 Code view | Done | #22 (S1, also from a server-loaded post), #23 (S2), #27 (S4); #5 seen again |
| 2 Alternate delete keys | Partial | #24 (S3); #3/#4 also reach tab panels and text paragraphs next to Tabs |
| 3 Insert while selected / §7.23 | Partial | #25 (S2); §7.23 all six origins pass |
| 4 Paste in hard places | Partial | #26 (S1); cells, captions, ⌘⇧V in containers, cross-post copy pass; titles/footnotes skipped |
| 5 Galleries and images | Partial | gallery edit, inline popover, caption delete, resize pass; #25 and #11 seen on galleries |
| 6 Block settings UI | Partial | all run checks pass; quote style not tried |
| 7 Tables | Done | all pass; caption invisible in the editor (Q, observation) |
| 8 Footnotes | Done | all pass (local draft 449) |
| 9 Undo integrity | Done | all pass, block move included |
| Cleanup (§6) | Done | files restored and cmp'd, clipboard overwritten, control released |

## Resume here

**Pass finished.** Testing stopped 21:04; cleanup done 21:05 (see Final state). Nothing left to restore. Still open for a person: the plan wording notes in Observations (Delete block/Delete image tooltip, §7.6 "block comments are gone", #19's Window → Fill), and dark-mode checks (not run).

## Out-of-app changes (ledger; undo all at the end)

- Backup of Quill state in `/private/tmp/claude-502/s/730387948290/scratchpad/orig/` (chmod 700): `credentials.json` sha256 `175e5e164e7162db…`, `ai_settings.json` `aeea9d7f458342c7…`, `drafts.db` `ae4a25131c2748b8…`, plus `site_profiles.json`. Restore: quit the dev build, `cp -p` each back, `cmp`.
- No application password created (the saved one already works on Studio).
- REST helper: `/private/tmp/claude-502/s/730387948290/scratchpad/wp.py` (Studio-only, refuses any other site).
- Seeded here: 1351 "QA ed: codeview nbsp" (seed bytes: scratchpad `1351.seed`); 1355 "QA ed: delete keys" (cards + containers + tabs/accordion fixtures; `1355.seed`); 1357 "QA ed: paste" (`1357.seed`); 1370 "QA ed: risk from server" (a `wp:heading` around a `<p>`; `1370.seed`).
- `setpb` compiled to the scratchpad; the clipboard holds test HTML (overwrite at cleanup).
- Reusing the earlier run's Studio posts 1210–1258 ("QA full: <fixture>") and 1310/1316/1336. New posts seeded here are listed below.

## Issues

| # | Sev | Area | What happens | Repro | Seen |
|---|---|---|---|---|---|
| 22 | **S1** | Block-risk banner / code view | **A second code-view session clears the block-risk banner, and the next ⌘S deletes the block it was protecting, with no warning.** The plan (§7.22, "Two code-view sessions") says the banner stays after the second session. Raise the banner, then open code view again. It now shows the already-squashed document (the Heading's `<!-- wp:heading -->` wrapper is gone and the text is a plain paragraph). Add anything and leave: the banner disappears, saving is allowed, and ⌘S writes the post without the Heading block. REST after the save: `<!-- wp:paragraph --><p><strong>Not a heading</strong></p>…`, with no `wp:heading` anywhere. The same happens to a real post that opens with a block Quill can't read: the user sees the banner, opens code view to look or fix something else, comes back, and the protection is gone. ⌘Z (twice) still brings the block back, which is the only way out. S1 because a block is removed from the saved post after the warning that exists to stop that disappears silently. Not tried on a local draft; the earlier full run never reached this check (its §7.22 lists "two code-view sessions" as not run). Cause: each code-view exit reports a fresh at-risk list computed from the code view's text alone, and an empty list clears the alarm (`PostEditorView.swift:186-187` → `nextAlarm`, `:778-783`, "so a post the user repaired can clear its own banner"). The second session's text was generated from the squashed document, so it no longer contains the bad block and reads as "repaired" (read, not confirmed). | 1. Post 1351 (any post), `</>`, ⌘A, replace with `<!-- wp:paragraph --><p>Keep me</p><!-- /wp:paragraph -->` + `<!-- wp:heading --><p>Not a heading</p><!-- /wp:heading -->` + one more paragraph block; leave code view → banner "A Heading block didn't survive…". 2. Wait 1 s, `</>` again: the code has no `wp:heading`. 3. Add `<!-- wp:paragraph --><p>Session two.</p><!-- /wp:paragraph -->` at the end, leave code view → **no banner**. 4. ⌘S → saved; REST has no heading block. | 3/3: two runs on 1351 (one saved and checked over REST), plus the **realistic path** on post 1370, seeded over REST with `<!-- wp:heading --><p>Not a heading</p><!-- /wp:heading -->`. On open the banner shows. Code view with no visual edit still shows the original `wp:heading`, and a no-edit exit keeps the banner (good). Type " x" in the visual editor, then `</>`: the code now shows `wp:paragraph` there. Add a paragraph, leave → banner gone; ⌘S → REST: `wp:heading` became `wp:paragraph`, validator clean, no warning. |
| 23 | S2 | Code view / malformed HTML | **An unclosed inline tag in code view spreads its formatting into every later block, including well-formed ones, and that is what gets saved.** `<p>Unclosed <strong>bold paragraph` followed by a separate, valid `<!-- wp:paragraph --><p>Closing.</p><!-- /wp:paragraph -->` saved the later block as `<p><strong>Closing.</strong></p>`. So did every block in between. The italic version (`<p>Open <em>italic never closed</p>` before a valid paragraph block) does the same. Nothing warns, and the code view text after one round trip shows the spread tags as if the user had typed them. The load path already keeps this damage inside its block: `Scripts/fixtures/settings-unclosed-tag.html` and its `.saved` twin show an unclosed `<a>` or `<b>` closed within its own paragraph. So only code view spreads it (how the block editor would handle it: not checked). Likely cause: the code-view text is parsed as one HTML document, so the HTML parser's "reconstruct the active formatting elements" step re-opens `<strong>`/`<em>` in each following `<p>`, across block-comment boundaries (not read; inferred from the output). S2: it changes blocks the user didn't touch, but only after they typed invalid markup, and it shows on screen. | 1. Post 1351, `</>`, ⌘A, enter `<p>Open <em>italic never closed</p>` then `<!-- wp:paragraph --><p>Separate block.</p><!-- /wp:paragraph -->`, leave code view → "Separate block." is italic. 2. First run: `<p>Unclosed <strong>bold paragraph` (no `</p>`) before three blocks → all three bold; ⌘S → REST `<p><strong>Closing.</strong></p>`. | 2/2 (bold saved and checked over REST; italic on screen) |
| 24 | S3 | Delete over a selection / Group | **Deleting a text selection that crosses a Group's edge merges across the container.** Select from the middle of the paragraph before a Group to the middle of the Group's (only) paragraph, then ⌫: the remainder joins the outside paragraph ("After m" + "roup.") and **the Group block is gone**, wrapper, layout and any styles with it. The selection only went partway into the Group. The other direction (from inside the Group's last line to the start of the next paragraph, then ⌦) pulls the outside paragraph **into** the Group ("Inside gAfter group." inside the card). No text beyond the selection is lost; the block structure changes silently. The Group card isn't highlighted as a whole, so nothing shows the wrapper will go. This goes against a documented intent: `docs/editor-gotchas.md:41` says Group and Column nodes are `isolating` so that "the joins behind Backspace and Delete" and pastes don't cross them. A range delete still does. Columns not tried; the block editor's behaviour not checked. S3: no words lost, ⌘Z restores it, but a styled Group's settings vanish without notice. | 1. Post 1355: click inside "After more." (the paragraph just above the Group), shift-click inside "Inside group.". 2. ⌫ → one paragraph "After mroup.", no Group. 3. ⌘Z. Click inside "Inside group.", shift-click at the start of "After group.", ⌦ → "Inside gAfter group." inside the Group. | 3/3 (dissolve 2/2, pull-in 1/1) |
| 25 | S2 | Insert / selected block | (Extends #11.) **Inserting a table or an embed while a block is selected replaces that block** (seen with an image, a separator and a Custom HTML card). Click an image (it's selected, with its toolbar and popover), then the toolbar's Table button and a size: the table takes the image's place and the image is gone. The + menu's Separator, given the same selection, lands after the image correctly, so only some insert paths handle a selected block. Gutenberg inserts after the selected block. Same mechanism as #11, where a just-inserted embed is replaced by the next insert, but here the selection is one the user made on an existing block, so fixing #11 (not leaving the embed selected) wouldn't cover it. One ⌘Z brings the image back. Cause: `window.insertTable` runs `_blockInsertChain()` (`editor.html:6814-6817`), which works out the insert point from `selection.$from`. For a top-level NodeSelection the depth search finds no block, it returns the chain unchanged (`:5855-5861`), and `insertTable` then replaces the selected node (read, not confirmed). | 1. Post 1355: click the image. 2. Table button → 2×2 → the table replaces the image ("After buttons." → table → "After image."). 3. ⌘Z → image back. 4. Control: image selected → + → Separator → separator after the image, image kept. | 4/4: table over an image 2/2, table over a selected separator 1/1, and the toolbar **Embed** button over a selected Custom HTML card 1/1 (the embed took the card's place; ⌘Z restored it). Also table over a selected **gallery** 1/1 (local draft 448, right after Update Gallery left the gallery selected). Not affected: + → Separator over an image, + → Custom HTML over the More card, and the Gallery sheet over a selected gallery all inserted after. |
| 26 | **S1** | Paste / code block | **Pasting rich content over a selection that ends inside a code block turns the rest of the code block into a paragraph, saved with a raw newline the site won't show.** The selection was "…paragr[aph before code. / line] one"; the pasted article's last paragraph absorbs the code block's remainder, so " one" and the untouched "line two" become `<p>Closing paragraph. one\nline two</p>`. Quill draws the `\n` as a line break; on the site a newline in a paragraph is a space ("…one line two"). "line two" also stops being code (no `<pre>`/monospace, and indentation would collapse). S1 by the rubric's wording (saves something different from what the editor shows) and its tie rule. The trigger is narrow: a rich paste over a selection that ends inside a code block. No words are lost and ⌘Z restores it. "The site shows a space" is from how HTML treats a newline in a `<p>`; the front end wasn't checked, nor the block editor. ProseMirror's paste joins the slice's open end into the selection's end block (not read). | 1. Post 1357: click inside "Alpha paragraph before code.", shift-click inside "line one" in the code block. 2. Clipboard: `setpb Scripts/fixtures/paste/web-article.html …/web-article.txt`. 3. ⌘V. 4. The end of the paste reads "Closing paragraph. one" / "line two" with no code block. ⌘S → REST `<p>Closing paragraph. one\nline two</p>`, validator clean. | 2/2 (saved and checked over REST once) |
| 27 | S4 | Block-risk banner / save error | **The red "Can't save yet. Quill found content it can't preserve…" line stays on screen after the reason is gone.** After ⌘Z removes the bad block (the yellow banner goes) and after Revert to Server Version, the error line still says saving is blocked until its ✕ is clicked; ⌘S then works. Misleading, but harmless. | 1. Raise the banner, press ⌘S → the red line appears. 2. ⌘Z (or Revert) → the banner goes, the red line stays. | 2/2 (⌘Z on 1351, Revert on 1357) |

## Observations
- `drafts.db` at the start of this pass (sha256 `ae4a2513…`, modified 19:48) differs from what the earlier run restored (`71f8ef35…`): Quill ran in between (stashes on 1350 and 1220 show on the start page). This pass restores to its own backup, `ae4a2513…`.
- Leftovers from the earlier run checked: no fault injector in Studio's `mu-plugins`, timezone back to UTC.
- **#5 follow-up:** a code-view round trip with **no** edit keeps `&nbsp;` indentation (bytes identical after ⌘S, both from the visual editor and from inside code view). The strip needs an edit in code view, and it takes only leading/trailing runs: `Mid&nbsp;word` survives.
- After the very first code-view round trip on post 1351 (no edit), the header showed a Revert button, so the post briefly counted as changed. ⌘S saved identical bytes. Two later no-edit round trips didn't show it. Seen 1/3, not logged as an issue.
- **#3 follow-up:** also seen with ⌥⌦ (separator deleted from the paragraph above it) and ⌃H (embed deleted from the paragraph after it), 1/1 each, post 1355. Both are on #3's alias list.
- **#4 follow-up:** ⌃D at the end of a Details summary node-selects the body; ⌥⌦ then deletes the body paragraph. Seen 1/1, post 1355.
- ⌦ at the end of a list item makes the next item a second paragraph of the same item (ProseMirror's join), saved as `<li><p>A</p><p>B</p></li>` inside `wp:list-item`. Gutenberg would merge the text into one line. Valid per `wp-validator.js`, so not logged as an issue (post 1355, accordion panel list).
- Saving post 1355 rewrote the accordion fixture's markup (its panel was a `wp:paragraph` around a `<ul>`, now a `wp:list`; headings gained the icon classes). The fixture itself fails the validator (`accordion-heading` class mismatch), so the save is a repair, not drift.
- A table's caption isn't shown in the editor until the table is focused, it seems (post 1357: "Table caption" didn't render under the table on open). A one-character edit + ⌘S kept `<figcaption class="wp-element-caption">Table caption</figcaption>` byte for byte. Not checked further.
- **#11 follow-up:** a gallery inserted from the Gallery sheet stays selected, and typing a letter replaces it (2/2, local draft 448). #11 had seen this only with embeds.
- `Scripts/fixtures/settings-gallery.html` points its images at `https://www.siolon.com/...` (production), so opening it makes Quill fetch thumbnails from the live site. These are read-only GETs and nothing is written, but a fixture that names a local or `example.com` host would keep test runs off production entirely.
- **Q: a table caption is invisible and uneditable in the visual editor.** The caption rides a hidden attribute (`TableWithFigure`'s `caption` → `data-quill-caption`, `editor.html:1822-1830`) and is written back on save, so it never becomes a paragraph and is never lost (checked over REST five times). But there's no caption line under the table, so a user can't see that one exists, edit it or remove it outside code view. Images show and edit their captions inline. §7.25 says only that it "stays a caption"; intended?
- One ⌫ after a footnote marker deletes the marker **and its note's text** (here a multi-line note) in one keystroke, with no selection step first. The plan's "its entry is automatically removed" asks for exactly this, and ⌘Z restores both. Worth a thought next to the "one key never deletes a block with no text" rule, since a long note is more content than a separator.
- Harness note: a native pop-up (the separator style menu) opens with the **current** item under the pointer, so clicking the same spot picks the current value again. And the second toolbar row shifts the page down by about 32 px when it appears, so coordinates taken before a click into a block can land one block off.
- The image popover (W/H, sizes, Alt) stays on screen after Esc while the image is selected, and it covers the block below (the tabs). Moving the caret elsewhere closes it.
- **#4 follow-up, tabs (worse than the accordion case):** caret at the end of the **second** tab's title ("tab 2", the visible tab), ⌃D → the editor switches to Tab 1 and node-selects **Tab 1's** panel paragraph; ⌥⌦ then deletes Tab 1's content, a tab the user wasn't looking at. Plain ⌦ in the same place is consumed (PASS). Seen 1/1, post 1355; ⌘Z restored it.
- **#3/#4 follow-up, tab title start:** caret at the start of the Tab 1 title, ⌃H → node-selects the whole paragraph **before the Tabs block** ("After image.", text included); ⌥⌫ then deletes that paragraph. Plain ⌫ ×2 in the same place is consumed (PASS). Seen 1/1, post 1355; ⌘Z restored it. So the alias gap also reaches ordinary text paragraphs next to a container, not only cards.
- Pasting the rich article into a **tab title** puts it all inline in the tab's `<button role="tab">`, links (`<a>`) and `<code>` included, and copies the flattened text into the panel's `label` (about 300 characters). The validator accepts it. An `<a>` inside a `<button>` is invalid HTML, and a tab title that long is unlikely to be wanted. The paste could drop to plain text there, as it does for other one-line fields. (post 1355, 1/1)
- Flattening a pasted nested list into one line drops the space between items ("Bullet twoNested bullet") in captions, cells and titles alike.
- Harness note: closing an Edit submenu with two Esc presses lets the second one reach the editor, where Esc is the exit gesture (§7.24): from inside a Group followed by an image it created an empty paragraph between them. That's expected behaviour; undone.
- **Plan wording (§7.6 "Block posts/pages"):** "make a visual edit, then enter code view → block comments are gone" is stale. On post 1370 after a visual edit, code view showed full block comments regenerated from Quill's model (`<!-- wp:paragraph -->` etc.). What *is* gone is the original source: a block Quill couldn't read now appears as what Quill made of it (the `wp:heading` shows as `wp:paragraph`), which is how #22 loses it. Left for the user to fix (this session doesn't edit the plan).

## Results
### 1 Code view (post 1351, seeded with `&nbsp;&nbsp;&nbsp;&nbsp;` indentation and `Mid&nbsp;word`)

- Enter/exit code view with no edit, then ⌘S → **PASS**: REST bytes identical to the seed (`modified_gmt` moved, so a save did happen), validator clean, indentation still shown. Repeated twice more with no edit: no Revert button, nothing dirty. (The first time only, a Revert button appeared after the no-edit round trip; it didn't recur → observation.)
- ⌘S while in code view, no edit → **PASS**: saved, bytes identical to the seed (the `&nbsp;` survives when code view isn't edited).
- ⌘S while in code view after an edit (" CV1" typed in the first paragraph) → **PASS** for the save itself (the edit is saved without leaving code view). It also hits known **#5**: the untouched indented paragraph saved as `<p>Indented with nbsp.</p>`. Only the *leading* run goes; `Mid&nbsp;word` inside a sentence survived byte for byte.
- Switch posts while in code view with an unsaved code edit ("Z" typed) → **PASS**: back on 1351 the post opens in the visual editor with "CVZ1" restored as unsaved changes (Revert offered). WordPress unchanged (REST).
- Malformed HTML (unclosed `<strong>`, stray `</div>`, broken heading delimiter, `{"bad json` block comment) → the banner names the Heading block (PASS). The stray `</div>` is dropped, and the bad-JSON comment block loads as a plain paragraph with its text kept. The unclosed tag spreads into later blocks → **FAIL (#23)**.
- §7.22 saving refused while unacknowledged (⌘S → "Can't save yet…", REST unchanged) → **PASS**.
- §7.22 ⌘Z takes the banner back, ⌘⇧Z returns it → **PASS**.
- §7.22 two code-view sessions: the banner should stay after the second session → **FAIL (#22, S1)**. ⌘Z then removed the added paragraph and brought the banner back; a second ⌘Z restored the pre-banner document (both PASS). Saving in the banner-less state wrote the post without the Heading (REST).
- Acknowledge and repair-in-code-view: not run separately, because #22 shows "repair" fires on any second session.

### 2 Alternate delete keys (post 1355: separator, embed, More, Group, Details, Buttons, image with caption, Tabs, Accordion)

Calibration on plain text: ⌃H deletes the character before the caret; the harness key `ForwardDelete` is a real ⌦ (deletes the next character). So this pass could send ⌦, which the earlier run couldn't.
- Plain ⌦ at the end of the paragraph above a separator → **PASS**: selects the separator, deletes nothing.
- ⌥⌦ at the end of the paragraph above a separator → deletes the separator outright → known **#3** (new key on its list: confirmed for `Alt-Delete`).
- ⌃H at the start of the paragraph after an embed → deletes the embed outright → known **#3** (confirmed for `Ctrl-h` and for an embed, which #3 only predicted). ⌘Z restored it.
- Group, end of its last paragraph: ⌦, ⌃D, ⌥⌦ → **PASS** (nothing merged or removed).
- Details, end of the summary: ⌦ → **PASS** (consumed). ⌃D → node-selects the body paragraph; ⌥⌦ then deletes "Details body." → known **#4** (now confirmed on Details; #4 had the accordion title). ⌘Z restored it.
- Button, end of "Click me": ⌦, ⌃D, ⌥⌦ → **PASS**. Start of "Click me": ⌃H, ⌥⌫ → **PASS**.
- Image caption, end: ⌦, ⌃D, ⌥⌦ → **PASS**. Start: ⌫, ⌃H, ⌥⌫ → **PASS** (nothing merged).
- ⌃H at the start of the paragraph after an image → **PASS** (selects the image; unlike the separator and embed, #3).
- Accordion title edges: not reached (the click landed in the panel's list; #4 already covers ⌃D there). Tab titles: not tried.
- ⌫/⌦ over a selection spanning a card (from "After e|mbed" across the More card): the More card and the selected text go, which is what was selected. → **PASS**. Selections crossing a Group's edge → **FAIL (#24)**.
- Plain ⌦ at the end of a list item inside an accordion panel turned the next item into a second `<p>` of the same `<li>`. Saved as `<li><p>…</p><p>…</p></li>`; the validator accepts it and the text is intact → observation, not an issue.

### 3 Inserting while something is selected (post 1355)

- Image selected → Table button → **FAIL (#25)**: the table replaces the image. ⌘Z restores it in one step.
- Image selected → + → Separator → **PASS** (after the image).
- Separator selected → Table → **FAIL (#25)**.
- More card selected → `{}` code block button → nothing happens (PASS; nothing replaced).
- More card selected → + → Custom HTML → **PASS** (inserted after More; the new card is left selected).
- Custom HTML card selected → Embed button → **FAIL (#25)**: the embed replaces the card. Same family as #11.
- §7.23 inserts from a container title: Details summary → Table (lands after the Details, Details whole, one ⌘Z removes it); button text → + → Accordion (after the Buttons); Tab 1 title → + → Details (after the Tabs); accordion heading "Features" → + → Separator (after the whole Accordion) → **PASS** ×4. Pullquote and nested list item: SKIP (time; not in the seeded post).

### 4 Paste in hard places (post 1357)

- Paste (web-article clipboard) over a selection from a paragraph into a code block → **FAIL (#26)**. The pasted blocks themselves arrived intact, and the paragraph before the selection kept its first half ("Alpha paragr" + "Article title" merged, which is the usual join).
- Paste the article into a table cell → **PASS**: flattened to `<br>`-separated lines inside the `<td>`, marks kept, validator clean (REST). The pasted code's newline became a space inside `<code>` (an inline cell can't hold a block).
- Paste the article into an image caption → **PASS**: inline, marks kept (on screen; undone without saving).
- ⌘⇧V (Markdown: bold/italic/code, list, `##` heading, `>` quote) inside a Quote and inside a Group → **PASS**: every block lands inside the container, with the nested quote nested. REST bytes as expected, validator clean.
- Copy a paragraph + a Quote (list, heading, nested quote inside) from 1357 and paste into a new local draft → **PASS**: the SQLite `local_drafts` content (id 448, "QA ed copy target") is byte-identical to the source range in 1357's saved content.
- Paste into a tab title and a footnote: done later (see the gap-fill lines and §8). Paste into the post title and an accordion title, paste over a selection running into a card, paste over a selected card: SKIP (time).

### 5 Galleries and images (local draft 448 "QA ed copy target")

- `settings-gallery.html` pasted in code view, Save Locally → SQLite byte-identical to the fixture (PASS).
- First gallery's **Edit…** → Edit Gallery shows 2 images in order, Rows, 2 columns, Crop on, **Keep Current Links**, Medium (PASS). Reordered by dragging the grip, set alt `New alt & "q" <b>x</b>` and caption " EDITED" on the moved image, Update Gallery, Save Locally → SQLite: order swapped, both attachment links and `is-style-rounded` kept, the alt escaped (`&amp; &quot; &lt;b&gt;`), the caption added, the gallery's `<em>` caption and the second gallery untouched, comment keys in the same order. Validator clean → **PASS**.
- Selected gallery + Table → **FAIL (#25)** (the table replaced the gallery; ⌘Z restored it).
- Edit → Cancel, then the Gallery button → Insert → **PASS**: the new gallery is inserted after the selected one, which is untouched.
- Typing right after inserting a gallery → the letter **replaces the new gallery** → known **#11** (2/2; #11 hadn't tried galleries).
- Inline images in table cells, the inline-image popover, caption Esc/✕/⇧⌘⌫ and resize handles: SKIP (time).

### 9 Undo integrity

- Open a post (1317) straight after editing another, click in, ⌘Z ×5 → **PASS**: nothing changes, Undo stays greyed, no content from the previous post.
- Post 1357: paste ("PASTED-ONE"), + → Separator, a code-view edit (paragraph added at the top), Find → Replace All ("line" → "LYNE", 4 hits). Then ⌘Z one at a time → **PASS**: Replace All, then the code-view paragraph, then the separator, then the paste, each in one step and in order. Six more ⌘Z → **PASS**: stays at the loaded post (not empty, not the previous post), Undo greyed, no Revert button.
- ⌘Z after a block move: SKIP (didn't look up the move shortcut).

### 7 Tables (post 1357)

- Header, Footer, Stripes on → ⌘S → REST: `{"className":"is-style-stripes"}` plus the class on the figure, a 2-cell `<thead>` and `<tfoot>`, caption kept, validator clean → **PASS**.
- All three off → ⌘S → REST bytes identical to the earlier save (sha `b3796126325c`): no thead/tfoot, no stripes class or attribute → **PASS**.
- Gutenberg caption kept through every save above → **PASS** (bytes). It isn't shown in the visual editor (see Observations).
- Classic bare `<table><caption>…` added in code view → saved as `<!-- wp:table {"hasFixedLayout":false} -->` with a `<figure>`, `<thead>` (the all-`<th>` first row) and `<figcaption>` → **PASS**.
- Block Markdown in a cell: SKIP (time).

### 8 Footnotes (local draft 449 "QA ed footnotes")

- Add a note from the toolbar ✱, type its text → **PASS**.
- Return inside a note → **PASS**: soft break; saved as `<br>` in `local_drafts.footnotes`.
- Rich paste (`web-images` fixture: paragraphs, a captioned image, an inline image, an emoji image) into a note → **PASS**: images and blocks stripped, inline text and `<em>` kept, the emoji image became the 😀 character.
- A note inside a Quote (typed `> `, then ✱) → **PASS**: numbered 2, its marker inside the quote's paragraph, its body in the footnotes JSON. Content ends with `<!-- wp:footnotes /-->`, markers carry the `-link` id on the `<sup>` (known #2's format), validator clean (SQLite).
- Delete marker 1 with one ⌫ after it → **PASS** per the plan: the marker and its whole note go, and note 2 renumbers to 1. ⌘Z brings both back with the note's full text.

### 6 Block settings in the UI (post 1355)

- Separator Dots, button Outline + New tab, image Rounded → ⌘S → REST: each writes both the comment `className` and the element class. New tab writes `target="_blank" rel="noopener"`. Validator clean → **PASS**. After a reopen (switching posts and back) the separator control reads Dots → **PASS**.
- All four turned off → ⌘S → REST: no `is-style-*`, no `className`, no `target`/`rel` → **PASS** (so a reopen can't bring them back).
- Accordion icon Right → Left: both headings move together; one ⌘Z moves both back → **PASS**.
- Default tab from tab 2's title: the Default control appears in the second row; pressing it moves the DEFAULT mark to tab 2 → ⌘S → `<!-- wp:tabs {"activeTabIndex":1} -->`, and the mark isn't in the markup → **PASS**.
- The plan's editor-preview grep (every `block-settings.js` class has a rule in `editor.html`) → **PASS** (no zeros).
- (Gap fill) Tab title edges, post 1355: plain ⌦ at the end of "tab 2" and plain ⌫ ×2 at the start of "Tab 1" → **PASS** (consumed). ⌃D/⌥⌦ and ⌃H/⌥⌫ in the same places → known **#4/#3** (see Observations: they reach the other tab's panel and the paragraph before the Tabs block).
- (Gap fill, item 5) Return at the end of an image caption → **PASS**: new paragraph below the image, image and caption intact.
- ⇧⌘⌫ with the caret in the caption → removes the image with its caption; ⌘Z restores both → **PASS**.
- The second row's ✕ with the caret in the caption → removes the image; ⌘Z restores it → **PASS**. Its tooltip reads "Delete block"; the plan says "Delete image" (plan wording; left for the user since the plan isn't mine to edit this session).
- (Gap fill, item 3, post 1370) §7.23 from a pullquote → Table: after the pullquote; one ⌘Z removes it → **PASS**. From a nested list item → + → Columns: after the whole list, which stays intact with its nesting; one ⌘Z removes it → **PASS**.
- (Gap fill, item 5, post 1370) Inline image in a table cell (added through code view): click → the popover opens with Width 100, Alternative text "old alt", Apply disabled. Width 200 + "new alt" → Apply: the image redraws at 200 px and the popover stays open. ⌘S → REST `style="width: 200px;"`, `alt="new alt"`, the cell's text either side unchanged, validator clean → **PASS**.
- (Gap fill, item 4, post 1355) Paste the article into a tab title → see Observations (whole article inline inside the tab's `<button>`; validator clean).
- (Gap fill, item 5, post 1357) Image corner handle dragged inward → resizes keeping the aspect ratio; the handles sit on the image, not the caption. ⌘S → `{"width":"421px","height":"auto"}`, `is-resized` and `style="width:421px;height:auto"`, validator clean → **PASS**.
- (Gap fill, item 9, post 1357) Edit → Move → Block Up (⌃⌘↑) twice on the last paragraph: it steps over the image, then over the whole Group (not into it). ⌘Z twice puts it back → **PASS**.
- (Gap fill, item 1, post 1357) Replace everything in code view with a paragraph plus an unreadable `wp:heading`, then ⌘S **without leaving code view** → **PASS**: the banner appears and the save is refused ("Can't save yet…"); REST unchanged (same sha as the 21:01 save). Revert to Server Version then restored the editor (the red line stayed: #27).
- (Gap fill, item 1) Special characters: `5 < 10, a & b` typed visually → code view shows `&lt;` and `&amp;` → **PASS** (macOS made the quotes curly in prose, as expected).
- (Gap fill, item 1, §7.22) Local draft 449: raise the banner through code view, wait 3 s, switch to draft 448 → **PASS**: `local_drafts` 449 content length and `updated_at` unchanged, `autosaves` still 19 rows (max rowid 106), so nothing squashed was written and autosave stayed off (SQLite).

### Skipped (not reached in the time box)

- Item 2: accordion title edges (the click landed in the panel's list instead), footnote edges with ⌃H/⌃D/⌥⌫/⌥⌦, and ⌫/⌦ over a selection spanning a separator or an embed (only the More card and the Group were tried).
- Item 3: a selected table cell range + insert; paste over a selected card.
- Item 4: a selection running into a card; the post title; an accordion title.
- Item 5: the saved bytes of a gallery inserted from the sheet with alt, caption, link and size set (only the Edit path was byte-checked); caption Esc; the inline image "longer style" check.
- Item 6: quote style. "Stays off after a reopen" was inferred from the saved bytes (no `is-style-*` left), not re-opened and looked at.
- Item 7: block Markdown in a cell. Dark mode for everything (needs a system setting).

## Final state

- Testing stopped at 21:04 (time box ran to 21:35). Cleanup finished 21:05.
- Quill dev build quit (`pkill` by this checkout's path); no Quill process left (`pgrep`). Not relaunched.
- `credentials.json`, `ai_settings.json`, `drafts.db` and `site_profiles.json` restored from the scratchpad `orig/` and checked with `cmp` (identical; sha256 `175e5e16…`, `aeea9d7f…`, `ae4a2513…`). That removed local drafts 448 "QA ed copy target" and 449 "QA ed footnotes" and the Studio-post stashes this pass made, and brought back the stashes that were there before (1350, 1220).
- No application password created, no fault injector, no Studio setting changed.
- Clipboard overwritten (it held test HTML; nothing secret). Full-screen control released.
- A stray click hit the Dock once (Maps' tooltip showed); Maps didn't open (`pgrep -x Maps` finds nothing).
- Opening `Scripts/fixtures/settings-gallery.html` made Quill fetch its two thumbnails from `https://www.siolon.com` (read-only GETs; nothing written to production).
- `setpb` binary and the REST helper remain in the scratchpad only.
- **Created or changed on Studio (left in place, disposable):** new draft posts 1351 "QA ed: codeview nbsp" (now holds #22's malformed save), 1355 "QA ed: delete keys" (styles toggled and off, default tab 2, tab 1 title holds a pasted article), 1357 "QA ed: paste" (pastes, Markdown in Quote/Group, table toggles, classic table, resized image), 1370 "QA ed: risk from server" (heading lost by #22, plus list, pullquote, inline-image table). Post 1317 was opened but not saved.
