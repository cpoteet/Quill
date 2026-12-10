# Manual test run — 2026-12-09 (full, adversarial)

**Scope:** a full §7 pass in the skill's order (7.3 incl. Outline → 7.29 → 7.23 → 7.24 → 7.28 → 7.4 → 7.5 → 7.6 → 7.18 → 7.20 → 7.22 → 7.25 → 7.19 → 7.7 → 7.9, then the rest of §7 in order), plus adversarial edge cases beyond the plan: the user asked to "try in every which way to break" the release. No time limit given; the user is away, so checks that need a person are logged BLOCKED.
**Build:** `c2fd556`, clean
**Studio:** WordPress 7.2, PHP 8.4, `http://localhost:8881`
(A separate, focused pass from earlier today is `docs/manual-test-run-2026-12-09.md`.)

## Progress

| Section | Status | Notes |
|---|---|---|
| Fixture round trip (49 + 1145) | Done | #1, #2 |
| 7.3 incl. Outline | Partial | Core content, quotes, Outline, moves done; click-seating, VoiceOver, Gutenberg-open checks not run. #3, #4, #5 |
| 7.29 Change bars | Partial | Core bar/dash/revert/code-view done |
| 7.23 Containers | Partial | Insert menu, Custom HTML, delete gesture, buttons done. #8 |
| 7.24 Block settings | Partial | Scripted greps PASS; fixture settings round-trip PASS (via fixtures); UI toggles not run |
| 7.28 Paste | Partial | 4 sources + hostile paste done |
| 7.4 Images | Partial | Picker, HEIC upload, toolbar done; Finder drags not run |
| 7.5 Links | Partial | Hostile hrefs done |
| 7.6 Code view | Partial | Covered within 7.3/7.29 (#5, #6) |
| 7.18 Find & replace | Done | |
| 7.20 Footnotes | Partial | Insert, renumber, meta, body-only edit |
| 7.22 Block-risk banner | Partial | Raise, refuse saves, switch-away |
| 7.25 Tables | Partial | Grid, Markdown-in-cell |
| 7.7 Save/publish | Partial | Save race, load failure. #9 |
| 7.8 Conflicts | Done | #7 |
| 7.9 Autosave | Partial | Quit with remote + local edits. #10 |
| 7.19 Embeds | Partial | #11 |
| 7.10 Delete/trash | Done (core) | |
| 7.2 Sidebar | Partial | Status filter, search |
| 7.12, 7.14, 7.17, 7.27 | Partial | Quick checks. #13, #14 |
| 7.26 Media | Partial | Delete |
| 7.1, 7.11, 7.13, 7.15, 7.16, 7.21 | Not started | Need a person, a system setting or the API key |

## Resume here

**A partial pass**, stopped and cleaned up (see Final state). Quill is quit and its files restored; Studio is back to UTC with no injector.

- **SKIP (an agent can run these; not reached):** 7.6 code view as its own section; 7.24 style toggles and accordion icons; the rest of 7.25 (header/footer/stripes/caption); 7.22 acknowledge/past-tense/repair/undo; 7.9 30-s autosave, dot, rapid switching; 7.7 slug, featured image, page parent, comment status, Share; 7.2 search, empty states, Continue Writing; 7.26 filters/inspector/paging; 7.12 ordering; 7.4 gallery sheet and upload failures; 7.28 the remaining sources (VS Code, web table, block-editor copy, Markdown); 7.23 the remaining Enter/Esc/Columns cases; 7.13 full screen, inspector toggle, resize, loading cover; 7.15 the ABC button; 7.16 stats; 7.21 update checker (needs a newer GitHub release); 7.3 click-seating and narrow window.
- **BLOCKED (needs a person, a system setting or a cost):** 7.1 onboarding (the browser approval page is read-only for the agent), 7.11 AI (spends the user's API key), dark mode everywhere (System Settings), VoiceOver, ⌘-drags in the Outline, Finder drags (couldn't place the Finder window beside the editor reliably), the public site in 7.27, and the Gutenberg-side "no invalid block" checks (browser read-only; `wp-validator.js` stands in).
- To resume: start Quill on Studio as in skill §2, back up the three files again, and seed with the fixtures. The QA posts listed in Final state are still on Studio. Quill (dev build) is open on the local draft "QA paste". Fault injector still installed (`qa-fault.json` = `{"log":true}`, no fault). Helpers are in the scratchpad: `wp.py` (REST, Studio only), `rt.sh <id>` (diff against the seeded bytes), `validate.sh <file>`, `setpb` (clipboard).

## Issues

| # | Sev | Area | What happens | Repro | Seen |
|---|---|---|---|---|---|
| 1 | S3 | Embeds / round trip | **Quill rewrites an embed's aspect ratio it never touched.** A 4:3 YouTube embed (`"className":"wp-embed-aspect-4-3 wp-has-aspect-ratio"`) is saved as `"className":"wp-embed-aspect-16-9 wp-has-aspect-ratio"`, and its figure then carries both `wp-embed-aspect-16-9` and `wp-embed-aspect-4-3`. WordPress's validator accepts it and folds the extra class into `className`. The block now claims 16:9, though. In core's CSS 4-3 comes after 16-9, so a 4:3 video still draws 4:3. For a 21:9 or 18:9 video, whose rules come *before* 16-9, the front end would draw it 16:9 (read, not confirmed). Cause: `toWordPressHTML` sets `attrs.className = 'wp-embed-aspect-16-9 wp-has-aspect-ratio'` for every aspect provider, and `mergeCarried` lets it override the carried className (`editor-transforms.js:1157`, read, not confirmed). `--check-fixtures` misses it because every embed fixture is 16:9. | 1. Post 1145 "Block Showcase" (its YouTube embed is 4:3). 2. Type " Z" at the end of the first paragraph, ⌘S. 3. `GET /posts/1145?context=edit`: the embed comment and figure changed as described. | 1/1 (one post; the code path makes it deterministic for every non-16:9 aspect embed) |
| 2 | S4 | Footnotes / round trip | **Core's footnote marker is rewritten on every save:** `<sup data-fn="X" class="fn"><a href="#X" id="X-link">1</a></sup>` (core's own format, `@wordpress/block-library` `footnotes/format.jsx:129`) becomes `<sup data-fn="X" class="fn" id="X-link"><a href="#X">1</a></sup>`. The ↩︎ backref still resolves, since the id still exists. It is drift in a paragraph the user didn't touch, and Gutenberg keeps the `id` only as an unregistered attribute. Intentional per `docs/footnotes-meta.md` line 15 and `editor-transforms.js:1138`, which state the id belongs on the `<sup>`; core disagrees. | Same save as #1; diff the paragraph holding the footnote. | 1/1 |
| 3 | S2 | Editor keys | **⌥⌫ (Option-Delete, "delete word") at the start of a line deletes the block before it outright:** a separator or a preserved-block card (Widget, More, …); an embed should go the same way (same ProseMirror atom path, not tried), one block per keystroke, with no selection step first. Saving then drops the block from the post. Plain ⌫ in the same place selects the block first, as the plan's "One key never deletes a block with no text" requires. Holding ⌥⌫ to clear a line's start walks back through card after card, and cards for blocks only code view can rebuild vanish silently. ⌘Z restores them. Cause: Tiptap's macOS keymap sends `Alt-Backspace` (and `Ctrl-h`) to the same backspace chain, and `Ctrl-d`, `Alt-Delete`, `Alt-d`, `Ctrl-Alt-Backspace` to the delete chain (`tiptap-bundle.js`), while Quill's guards (`TextblockEdges` and `IsolatedEdgeKeys`, `editor.html:4344-4369`, and `Cite`'s Backspace at `:2466`) bind only `Backspace` and `Delete` (read, not confirmed for every alias). | 1. Post 1310 (any post with a separator then a paragraph): caret at the start of the paragraph after the separator, ⌥⌫ → the separator is gone. Control: ⌫ in the same place only selects it. 2. Post 1258 `unsupported-blocks`: caret at the start of "Closing prose.", ⌥⌫ → the Widget card goes; ⌥⌫ again → More goes. ⌘S → `GET /posts/1258?context=edit` has no `wp:acme/widget` and no `wp:more`. (Restored with ⌘Z ×2 and saved; back to the seeded bytes.) Related, same cause: **⌃D at the end of the paragraph above an open Group selects the whole Group, and a second ⌃D deletes it with all its content** (post 1232; ⌘Z restored it). The plan says the Group stays whichever edge key is pressed, and plain Delete there is consumed. | 4/4 (separator 2/2, preserved cards 1/1, Group 1/1) |
| 4 | S3 | Quote / cite | **⌃D (macOS forward delete) at the end of a quote's citation pulls the next block's text into the cite.** The quote is followed by a code block; ⌃D at the end of "Author Name" makes the cite read "Author Namex = 5 < 10 && a > b" and the code block is gone. The plan: "Delete at its end does nothing." The guard (`_edgeDelete`, `EDGE_TEXTBLOCKS`) is bound only to `Delete` (same cause as #3). Accordion, tab and Details titles are in `EDGE_TEXTBLOCKS` too, so they are probably exposed the same way (read, not confirmed). The real ⌦ key couldn't be sent by the harness, so plain Delete is unverified here. | 1. Post 1310: a quote with a cite, then a code block. 2. Caret at the end of the cite text, ⌃D. 3. Second instance, post 1218 `settings-accordion`: caret at the end of "Accordion title", ⌃D → the item's whole panel is node-selected, where plain Delete is consumed; the next ⌃D or typing would remove the panel. | 2/2 (cite merge; accordion title → panel selected) |
| 5 | S2 | Code view | **Editing anything in code view strips deliberate `&nbsp;` indentation from every paragraph in the post.** `<p>&nbsp;&nbsp;&nbsp;&nbsp;Indented with nbsp.</p>` shows in code view as `<p>Indented with nbsp.</p>`. Leave code view after any edit, even one elsewhere in the post, and the visual editor shows the line flush; ⌘S saves `<p>Indented with nbsp.</p>`. The plan's "Deliberate `&nbsp;` indentation survives an edit and a save" fails along this path. A plain visual edit keeps it, which passed. Interior runs become raw U+00A0 characters, invisible in the textarea. Cause: `formatHTML` trims text-only elements with `String.prototype.trim()`, which strips U+00A0 (`editor-transforms.js:1379`, `if (isTextOnly) inner = inner.trim()`); Node confirms `formatHTML('<p>&nbsp;&nbsp;x</p>')` → `<p>x</p>` (read + reproduced in Node). This is the trap `docs/editor-gotchas.md:10` already warns about (a whitespace strip that also matches U+00A0), in a new place. Not checked: whether opening and closing code view **without** editing also loses it (the plan says that path leaves the document untouched). S2 rather than S1: no words are lost, only the author's spacing, but it changes content silently. | 1. Post 1316: paragraph `<p>&nbsp;&nbsp;&nbsp;&nbsp;Indented with nbsp.</p>`. 2. `</>`; the code shows no indent. 3. At the end, add `<!-- wp:block {"ref":1329} /-->`, leave code view → the paragraph is flush. 4. ⌘S → REST: `<p>Indented with nbsp.</p>`. | 1/1 in the UI + deterministic Node repro |
| 6 | S4 | Code view | **Code view double-spaces every top-level block:** a blank line between `<!-- wp:paragraph -->` and `<p>`, and again before `<!-- /wp:paragraph -->`, so a post reads at half density. Block comments are formatted as top-level nodes in their own right (`formatHTML` output: `"<!-- wp:paragraph -->\n\n<p>…</p>\n\n<!-- /wp:paragraph -->"`). The plan asks for blank lines *between* blocks, not inside them. | Open any block post, `</>`. | 2/2 |
| 7 | S4 | Revert dialog | **No key confirms "Revert to Server Version?"**: ⌘↩ (what the plan says: "Click Revert (⌘↩)"), Return and ⌘⌫ all do nothing; Esc cancels. Revert is `Button("Revert", role: .destructive)` with no `.keyboardShortcut` (`PostEditorView.swift:302`, read, not confirmed), and a destructive button isn't the default. Either the plan or the dialog is wrong. | 1. Edit a remote post. 2. Click the Revert button in the header. 3. ⌘↩ → nothing; Return → nothing; ⌘⌫ → nothing; a click on Revert works. | 3/3 |
| 8 | S2 | Code block / Preformatted | **Typing two spaces in a code block or a Preformatted block inserts a period:** macOS's "Add period with double-space" substitution runs there, so `a  b` becomes `a. b`, and `x = 1  # note` (PEP 8's two spaces before a comment) would become `x = 1. # note`. Saved as typed-wrong (`<pre class="wp-block-preformatted">pre. text</pre>` in SQLite). Quill marks both blocks `spellcheck="false"` to stop smart quotes and dashes (`editor.html:4485-4488`), and that doesn't cover this substitution. Code view's own `CodeTextView` turns off text replacement, but the visual editor's code blocks don't (read, not confirmed). On this Mac `NSAutomaticPeriodSubstitutionEnabled` is 1 (System Settings → Keyboard → "Add period with double-space"). | 1. New local draft; insert Preformatted (or type "``` " for a code block). 2. Type `pre  text` (two spaces). 3. It shows `pre. text`; Save Locally → SQLite has `pre. text`. | 3/3 (preformatted ×2, code block ×1) |
| 9 | **S1** | Load failure / stash | **Text typed into a post whose load failed is restored over the whole post next time, and saving then wipes the post on WordPress.** When the full-post fetch fails, Quill shows "Couldn't load the full post, so this is a cached preview…" over an **empty** editor (the list row carries no body). Saving there is refused correctly ("Can't save: this post never finished loading"), but whatever the user types is stashed as that post's unsaved changes (`autosaves` row: only `<p>Typed into broken load</p>`). Reopen the post once the network is back → "Unsaved changes restored", and the editor holds only the typed line: the real post is gone from the editor, the banner is gone, Save is enabled. ⌘S then replaced post 1335's 12 blocks (2,418 bytes) with one paragraph on WordPress (REST). It needs only a flaky connection and a user who types before reading the banner. The stash should not be written (or not restored) for a post that never finished loading. | 1. Fault injector: `{"status":500,"match":"/posts/1335?context=edit","method":"GET"}`. 2. Open post 1335 → banner over an empty editor. 3. Type "Typed into broken load"; ⌘S → refused (good). 4. Click another post. 5. Remove the fault, click 1335 → "Unsaved changes restored", only the typed line. 6. ⌘S → REST `content.raw` is that one paragraph. (Restored 1335 from the seeded bytes afterwards.) | 2/2 (saved through once, reverted the second time) |
| 10 | S4 | Local drafts | **Every File → New Post leaves an empty draft behind**, even when nothing is typed. It is listed under Drafts and in Continue Writing as "Untitled · Post draft · on this Mac · edited now", so two "Untitled" rows can't be told apart (one empty, one with text). Rows 450 and 452 in `local_drafts` have no title and no content. | 1. ⌘N. 2. Without typing, click Posts. 3. `select id,title,length(content) from local_drafts` → a new row with length 0; the start page lists it. | 2/2 |
| 11 | S2 | Embeds | **A freshly inserted embed stays selected, so the next thing you do replaces it.** After the toolbar Embed button's Insert, the new card is node-selected and there is no paragraph after it. Typing a letter replaces the embed with that letter; inserting a second embed replaces the first (six embeds inserted in a row left only the last one); inserting a table replaces it too. ⌘Z brings it back. Compare §7.4 for images ("start typing immediately → the text goes into a new paragraph below") and Custom HTML, where typing after the insert correctly starts a paragraph after the card. Galleries weren't tried. | 1. New local draft, type "Intro line", Return. 2. Embed button → `https://www.youtube.com/watch?v=dQw4w9WgXcQ`, Return → card selected. 3. Embed button → `https://vimeo.com/76979871`, Return → only the Vimeo card remains. 4. Table grid → insert → the table replaces the Vimeo card. 5. ⌘Z, then type `Z` → the embed is replaced by "Z". | 4/4 (6-embed run, 2-embed run, table, typing) |
| 12 | S3 | Post Settings / terms | **Tag and category names show HTML entities: `&` reads `&amp;`.** WordPress returns term names entity-encoded (`"name":"Food &amp; Drink"`, `"x &amp; \"q\""`), and Quill displays them raw. After saving a tag typed as `<b>x</b> & "q"`, its chip reads `x &amp; "q"`. On a real blog this hits every "Arts & Crafts" or "Q&A" term in the category and tag lists and chips, and filtering by "&" won't find them. `WPCategory`/`WPTag` keep `name` as sent, and nothing decodes it, unlike post titles (`WPPost.swift:139`) and synced-pattern titles, which call `decodingHTMLEntities()` (the chip was observed; the list rows weren't, since the taxonomy cache didn't pick up the new terms, and are expected the same from the code). Observation: terms created elsewhere (category 69 "Food & Drink") don't appear in Quill's lists after ⌘R, which is the taxonomy cache. | 1. Post 1317, Post Settings → Tags: type `<b>x</b> & "q"`, Return, ⌘S. 2. The chip now reads `x &amp; "q"`; REST tag 68 is `x &amp; "q"`. | 1/1 (+ code read) |
| 13 | S4 | Context menu | **Right-clicking an editor that doesn't have focus offers Paste greyed out**, though the clipboard has content. Click into the editor first, then right-click, and Paste is enabled. The title field's menu enables Paste correctly. | 1. With focus elsewhere (the sidebar), right-click a paragraph in the editor → Cut/Copy/Paste all disabled. 2. Click into the paragraph, right-click → Paste enabled. | 2/2 |
| 14 | S4 | Edit menu | **In Media with no post open, Edit → "Undo Typing" is enabled and ⌘Z acts on something you can't see**, after which "Redo Typing" lights up. It's the undo stack of a text field that's no longer on screen (most likely the Post Settings term filter from the last post). The plan says Paste as Markdown, Find and Move are greyed out there, and they are, but Undo isn't. | 1. Type in a post's Post Settings category filter. 2. Switch to Media. 3. Edit → Undo Typing is enabled; ⌘Z → Redo Typing becomes enabled, nothing visible changed. | 1/1 |
| 15 | S2 | Round trip / classic wrapper | **A styled `<div>` wrapped around block markup is removed on the next save.** Post 1321 had `<div class="wrapper-x">` before a paragraph and a heading block and `</div>` after them. Typing " x" in another paragraph and saving dropped both the opening and closing div lines; the blocks inside survive. Whatever the theme hung on `.wrapper-x` (a box, a background, a layout) is gone from the front end, with nothing shown in Quill. No doc says it's intended (`docs/`, `Resources/CLAUDE.md` grepped); the plan checks only that the post loads (§7.3). Rated by the "higher level when unsure" rule: markup silently removed from saved content. | 1. Seed a post: a paragraph, then `<div class="wrapper-x">`, two blocks, `</div>`, then a paragraph. 2. Open it in Quill, type in the first paragraph, ⌘S. 3. REST: no `wrapper-x`. | 1/1 |
| 16 | Q | Post Settings / dates | The Publish Date field shows the time in the **Mac's** timezone, while Gutenberg shows the **site's**. With Studio on Asia/Kolkata and the Mac on EST, scheduling for "8:15 PM" stored 8:15 PM EST correctly (`date_gmt` 01:15Z), but a user writing for a site in another zone sees different times in Quill and in wp-admin. Intended? | Studio timezone Asia/Kolkata; schedule a draft; compare the panel with `date`/`date_gmt`. | 1/1 |
| 17 | Q | Paste | An image pasted from another WordPress site keeps that site's attachment ID (`"id":12`, `class="wp-image-12"`) and its hotlinked `src`. On a site where ID 12 is a different attachment, Gutenberg's media panel would show the wrong one. | §7.28 WordPress-site paste fixture → SQLite. | 1/1 |
| 18 | Q | Post Settings / terms | Terms created elsewhere (category 69 "Food & Drink") don't appear in Quill's lists after ⌘R or reopening a post; the plan says terms are cached across launches. How does a new wp-admin category ever reach Quill without changing sites? | Create a category over REST; ⌘R; filter the category list. | 1/1 |
| 19 | Q | Skill text / Window menu | The skill says Window → Fill; Quill's Window menu has only Minimize, Zoom and Bring All to Front. | Open the Window menu. | 1/1 |
| 20 | Q | Image picker | After Upload… in the Media Library sheet, the uploaded image appears in the grid but the sheet stays open; a second click inserts it. The plan doesn't say which is intended. | Image button → Upload… → pick a file. | 1/1 |
| 21 | Q | Delete gesture | ⌘⇧⌫ in a column deletes the whole Columns block; the plan says "the gesture removes the innermost block first", which could mean the single column. | Caret in a column, ⌘⇧⌫. | 1/1 |

## Observations

- **Plan fixes made** (`docs/testing-plan.md`): §7.3 the cite control is the "Cite" button in the quote's second row, not a bookmark icon; §7.3 figure-rooted blocks: the Pullquote is now edited inline, not a card; §7.23 the insert control is the "+" button, not a labelled one. Left alone, since the right fix is the user's call: "Revert (⌘↩)" and "Keep Local (⌘↩)" (#7: app or plan?), "about 650 posts" in "Rebuilding the testing site" (Studio now has 5 posts; it may have been reseeded on purpose), and Window → Fill in the skill (#19).
- **Post 1145 "Block Showcase" changed:** the one-character save converted its deliberately undelimited classic paragraph into a `wp:paragraph` block (and #1, #2). **Restored** to the original bytes over REST after the pass (`cmp` identical).
- **Checked against known issues:** `gh issue list -R cpoteet/Quill --state all` has no open bug, and none of #1–#21 is filed (the open issues are #14, #29, #33, #34, all enhancements). Docs grepped for each finding: #5 is a new instance of the documented U+00A0 strip gotcha (`docs/editor-gotchas.md:10`); the rest have no doc saying they're intended. Treat all as new.
- **Reproduction counts:** #1, #2, #12, #14, #15 and #5's UI path were seen once each. #1, #2 and #5 are deterministic from the code (and #5 in Node), but the skill's second-repro rule wasn't run for them.

- **Studio holds 5 posts, 4 pages and 13 media items**, not the ~650 posts `docs/testing-plan.md` "Rebuilding the testing site" describes. This morning's drafts 1185–1190 are gone too, so the site was reseeded. Paging, filter and long-post checks need seeded content.
- **Q: Window → Fill isn't in Quill's Window menu** (only Minimize, Zoom, Bring All to Front). The skill says to use it. Used Zoom instead. Either the skill's text is stale or the item went missing.
- **The real-WebKit fixture check passes:** 41/41, and no script handler ran (`--check-fixtures`, build `c2fd556`).

## Out-of-app changes (ledger; undo all at the end)

- Backup of Quill state: the scratchpad `orig/` and `~/Documents/Claude/QuillTestBackup-2026-12-09/` (chmod 700/600). sha256: credentials `175e5e16…`, ai_settings `aeea9d7f…`, drafts.db `71f8ef35…`, site_profiles `7c01cfc0…`. Restore: quit the dev build, `cp -p` each file back, `cmp`.
- Seeded on Studio: draft posts 1210–1258, one per `Scripts/fixtures/*.html`, titled "QA full: <fixture>", each led by a "Type here." paragraph. Also 1310 (formatting), 1316 (composite), 1317–1319 (#35), 1320 (classic), 1321 (div wrapper), 1335 (outline), 1336 (containers + footnotes). Synced patterns: 1315 (deleted permanently during the test), 1329.
- **Studio timezone changed:** `timezone_string` was empty with `gmt_offset` 0 (UTC), now `Asia/Kolkata`. Restore with `studio wp option update timezone_string ''` and `studio wp option update gmt_offset 0`.
- **Fault injector installed:** `~/Dev/Studio/wp-content/mu-plugins/qa-fault-injector.php` + `~/Dev/Studio/wp-content/qa-fault.json` + `qa-fault.log`. Remove all three at the end.

## Results

### Bulk round trip (all 49 fixtures + post 1145), through the real UI

Each post: open in Quill, type " x" at the end of "Type here.", ⌘S, then `GET ?context=edit` compared with the seeded bytes (blank lines between blocks and the final newline ignored), then `wp-validator.js`.

- **Post 1145, a save with no changes:** PASS, byte-identical to the baseline (REST).
- **Post 1145, a one-character edit:** FAIL (#1, #2). The undelimited classic paragraph was wrapped in `wp:paragraph`, as expected. Validator clean after (REST + validator).
- **Byte-exact apart from the typed text:** 41 posts (1214, 1216–1258 except those below). Validator clean, or the same complaints the fixture already has (1213 `group-unsupported-children`; 1233 `settings-image-custom-link`, a deliberate border-style mismatch per `Scripts/fixtures/README.md`). PASS.
- **Changed, as intended:** 1256 `settings-unclosed-tag` matches `settings-unclosed-tag.saved` (closers added) — PASS. 1258 `unsupported-blocks`: blank lines only — PASS. 1215 `post-17780` (a classic post) is converted to blocks; all prose is kept (word diff: only the footnote texts moved to `meta.footnotes`, 4 notes); 5 `<img>` before and after; `ref-fn-…` marker ids became `…-link`; the `ai-disclosure-box wp-block-group` div shows as a locked "Group" card and is saved verbatim as undelimited HTML, as it came in — PASS. 1210 `accordion-block`, 1211 `freeform-custom-html` and 1212 `gallery-block` are rewritten into valid markup (1210 and 1211 were invalid or classic as seeded) — PASS.
- No save lost content or produced a block the validator rejects that was valid before.

### 7.3 Editor — content & Gutenberg round trip

- Formatting (bold, italic, strike, inline code via ⌘B/⌘I and Markdown rules, H1–H6 via `#`, bullet with nested item, numbered, quote, code block, 3×3 table from the grid picker, separator via `---`): PASS. Local draft read from SQLite: every heading has `wp-block-heading` and `{"level":N}` except H2; lists `wp-block-list` with list-item comments; table `figure.wp-block-table` with the header row in `<thead>`; `<`, `&` and `>` escaped in code; validator VALID. Then Save to WordPress: remote bytes equal the local ones; title `QA formatting “curly” & <tags> 🎉 日本語 العربية` kept exactly (`title.raw`); local draft removed (post 1310).
  - Observation: "```let " typed makes a code block with language `let` (`language-let`), which is Tiptap's Markdown rule. Text typed through the harness's clipboard path arrives as a paste, so Markdown rules don't fire. Neither is a bug.
- A save with no changes is byte-identical: PASS (post 1145, above).
- Blockquote: Enter at the end of a quote line → a new line inside: PASS. The Cite button (now a "Cite" text button in row 2, not the bookmark icon the plan describes) adds the cite line: PASS. Enter in the cite → a paragraph after the quote: PASS. Backspace at the start of the paragraph after a cited quote → it becomes the last quote line, above the cite: PASS. Enter on an empty quote line, with a code block following → lifts out right after the quote: PASS. Backspace at the cite's start does nothing: PASS. **⌃D at the cite's end merges the next block: FAIL (#4).** Backspace in an empty cite → only the cite goes, caret at the end of the last quote line: PASS. A typed cite is saved as `<cite>Real Author</cite>` (REST): PASS. A blank cite writes no `<cite>` (REST): PASS. Toggling the quote off removes the quote and cite: PASS.
- One key never deletes a block with no text: plain ⌫ after a separator selects it: PASS. **⌥⌫ deletes it: FAIL (#3).**
- Composite post 1316 (made with core's own `serialize`: `&nbsp;` indent, curly quotes, ZWJ emoji, RTL scripts, a pullquote with a cite, audio, video, a Cover named "Hero", a synced pattern, an empty final paragraph): the cards read "Audio", "Video", "Cover: Hero", "Synced pattern: QA Synced Pattern" (with "Shared across posts · Edit in WordPress"); a one-character edit plus ⌘S is **byte-exact** (REST); second and third saves don't grow it: PASS. The pullquote is now edited inline, not shown as a card as the plan says (plan wording stale).
- Pullquote with a citation → ⌘⇧B → a regular quote with the same text and `<cite>`; validator clean: PASS.
- Synced pattern trashed → reopened post reads "Synced pattern #1315 (not found)", no button: PASS. Added in code view (`<!-- wp:block {"ref":1329} /-->`) → "Synced pattern: QA Pattern Two" after leaving code view: PASS. (The plan's "Synced pattern" loading label wasn't caught; it resolved too fast.)
- Classic post 1320 (`<big>`, `<strike>`, a styled `<div id class style>`, a bare `<div>`): `<big>` and `<strike>` stay editable text (`<strike>` saved as `<s>`), the styled div is a Custom HTML card saved as `wp:html` with its markup intact, the bare div is unwrapped into two paragraphs; validator clean: PASS.
- A styled div around block markup (post 1321) loads its blocks normally with no empty card: PASS. **FAIL (#15):** the save drops the `<div class="wrapper-x">…</div>` wrapper itself.
- cpoteet/Quill#35 (posts 1317–1319: table, then an empty paragraph with an anchor, a class, or centred): the Outline lists the empty paragraph after the table; an edit plus ⌘S is byte-exact for all three (REST): PASS.
- **`&nbsp;` indentation survives a visual edit and a save: PASS (1316). After a code-view edit: FAIL (#5).**
- Outline (post 1335, seeded: intro, H2 A with an H3, H2 B, H2 C, an accordion, a table): rows are right (headings semibold with H2/H3 markers, "Paragraph", "Accordion", "Table", no row for the table's trailing paragraph, "12 Blocks"). The right-click menu on H2 A has Go to Block, Move Block Up/Down, Move Section Up (disabled, first section)/Down, Delete Block, "Delete Section (4 Blocks)" (plus macOS's "Ask Siri"). Delete Section removes A, its paragraph and the H3 subsection, and B stays; one ⌘Z brings it all back. ⌫ on a selected row deletes only that block, the next row is selected, and a second ⌫ deletes that one; ⌘Z ×2 from the list restores both with the selection kept, and ↓ moves the row selection. ⌃⌘↑ ×2 quickly on an H2 row moves it up two blocks, the selection following. ⇧⌃⌘↓ on H2 A moves its whole section below B. ⇧⌃⌘↓ on a paragraph row does nothing. Edit → Move: Section Up/Down disabled with a paragraph selected. ⌃⌘O three times: focuses the list, closes it, reopens it focused. All PASS.
  - Observation: with focus in the Outline list, Edit → Paste is disabled but Paste as Markdown is enabled.
- Dragging a block by its ¶ marker: amber gap line, dimmed source, a card that follows the pointer; drops between top-level blocks; one ⌘Z undoes it: PASS. ⌃⌘↓ with the caret mid-paragraph moves the block and keeps the caret: PASS.
- A Group's edges against the alternate keys (post 1232): ⌥⌫ at the Group's first line, ⌥⌫ below it and ⌃D at its last line leave the Group as it was. ⌃D at the end of the paragraph above selects the Group, and a second ⌃D deletes it with its content: **FAIL (#3)**; the plan says the Group stays.

### 7.29 Change bars (on remote post 1335, not a local draft)

- An edited paragraph gets a grey bar in the right margin; hovering it shows "Changed since the last save": PASS. Deleting a paragraph leaves a dash in the gap and no bar on its neighbours: PASS. A moved paragraph leaves no dash at its old place: PASS.
- Revert (clicking the button, see #7) clears the bars: PASS.
- After a code-view edit that deletes the first paragraph's block: one dash above the first paragraph and no bar: PASS.
- Not run: the image-only draft, the Columns/Group move cases, narrow window, light/dark (dark needs a system setting), "Restored unsaved changes" bars.

### 7.23 Container blocks & the insert menu (new local draft)

- The insert menu (a "+" with a chevron, not a labelled button as the plan says) lists Columns, Accordion, Tabs, Details, Buttons, Pullquote, Preformatted, Custom HTML, Separator. Each inserts with the caret in the right place (first column, accordion title, first tab panel, details summary, button, pullquote text, preformatted), and Esc steps out to a paragraph below. Save Locally → SQLite → validator VALID for all: PASS.
- **Preformatted / code: FAIL (#8)**, "  " becomes ". ".
- Custom HTML: the sheet has HTML/CSS/JavaScript tabs (admin), ⌘↩ inserts a card, saved verbatim as `wp:html`; a `<script>` and an `onerror` that would turn the page red did not run in the editor: PASS.
- Delete gesture: ✕ at the right of the Columns row, tooltip "Delete block"; ⌘⇧⌫ in a column removes the whole Columns block and the caret lands in the next block; ⌘Z restores it: PASS. Q: the plan's "innermost block first" could also mean the single column (the −Col button already does that).
- Buttons: Enter after text → a new button; Enter in that empty button → it goes and the caret is in a paragraph below: PASS.

### 7.20 Footnotes (local draft → post 1336)

- ✱ inserts a marker and an entry; a second note earlier in the post renumbers both (¹ and ² in document order): PASS. Block buttons are disabled inside a footnote: PASS.
- Save to WordPress: content ends in `<!-- wp:footnotes /-->` with no list; bodies in `meta.footnotes`; literal `&` and `<b>` typed in a note stored escaped; markers carry `…-link` ids (on the `<sup>`, see #2); validator VALID: PASS.
- Editing only a note body → Revert appears, ⌘S stores the new body in meta: PASS.

### 7.8 Conflict detection (post 1336, server edited over REST)

- Save after a server-side edit → "Conflict Detected" (Use Server / Keep Local / Cancel): PASS. Cancel → the edit stays: PASS. Keep Local → the server has the local text: PASS. Use Server → the editor shows the server's content **and footnotes**; ⌘S at once raises no second alert; switching away and back shows no "Unsaved changes restored": PASS.
- ⌘↩ does nothing in this dialog (the plan says it is Keep Local): FAIL (#7). Return does nothing either, which is at least safe.

### 7.7 Save / publish (races with the fault injector)

- Edit A (1336), ⌘S, click B while the save is held 6 s: B stays selected with its own content; "“QA containers + footnotes”: Draft saved" toast after the save; the server has A's edit: PASS. Observation: while A's save runs, **B's** header shows the save spinner and B's Preview is disabled.
- ⌘S on a post as its slow load finished saved the full content, not an empty editor (REST: 3,438 bytes): PASS.
- Full-post fetch fails (injected 500) → banner "Couldn't load the full post…"; typing then ⌘S → "Can't save: this post never finished loading": PASS. **But the stash path then overwrites the post: FAIL (#9, S1).**
- Local draft → Save to WordPress: toast "Saved to WordPress", the local draft disappears, the selection moves to the new row in Posts (post 1310, 1336): PASS.

### 7.22 Block-risk banner (new local draft)

- Code view: a paragraph plus `<!-- wp:heading --><p>Not a heading</p><!-- /wp:heading -->` → banner "Saving this post would delete content. A **Heading** block didn't survive loading into Quill… a Quill limitation, not a problem with your post." with "Save anyway, I understand": PASS.
- ⌘S, Save Locally and Save to WordPress each show "Can't save yet. Quill found content it can't preserve in this post, see the warning above."; no WordPress post created (REST), SQLite row unchanged: PASS.
- Switching section with the banner up writes nothing (SQLite row 450 still empty): PASS. Observation: the title typed before the banner went up is lost too, since nothing is written.
- Not run: acknowledge, past-tense stage, repair in code view, undo, two code-view sessions, crash checks.

### 7.5 Links (post 1344, seeded with hostile hrefs)

- `javascript:` (mixed case, leading spaces, an encoded tab, an encoded newline), `file:`, `data:` and `vbscript:` hrefs all load as plain text; `https:`, `mailto:`, `#anchor` and a relative path stay links; a `<meta http-equiv="refresh">` in Custom HTML doesn't navigate the editor: PASS. On save the stripped links are gone from the post for good (REST), as designed.
- Not run: link popover search, Cmd-click to open (the harness's Cmd-click doesn't reach the editor).

### 7.18 Find & replace

- ⌘F opens the bar; "mixed" → "1 of 1" highlighted; Replace All with `$&$& $1 $$` inserts that literally; "TYPE" matches with Aa off (1 of 1) and not with it on (0 of 0); `.*` is literal (0 of 0); Esc closes the bar; one ⌘Z undoes the Replace All: PASS.

### 7.25 Tables

- The table button opens a size grid; arrow keys size it ("2×3 Table") and Return inserts it with a header row: PASS. `- `, `> `, `# `, `1. `, `---` in cells stay literal; `**bold**` and `` `code` `` still format; validator VALID: PASS. Tab in the last cell adds a row.

### 7.9 Autosave / unsaved changes / quit

- Type into remote post 1344 and ⌘Q at once: Quill quits; `autosaves` holds the typed text; after relaunch (`open "$PWD/Quill.app"`) the post opens with "Unsaved changes restored", everything typed, and a change bar: PASS.
- The same on a new local draft: `local_drafts` row 451 has every character: PASS.
- Not run: the 30-second timer, dot in the close button, rapid switching.

### 7.4 Editor — images (local draft 451)

- Toolbar image button → "Media Library" sheet; clicking the 6th thumbnail inserts exactly that image; typing right after goes into a new paragraph below, not the caption: PASS.
- Upload… in the sheet → the open panel shows only images (pdf, docx, txt, csv, html greyed): PASS. `IMG_1234.HEIC` → Studio media 1347 is `image/jpeg` `IMG_1234.jpg`, 640×480 like the original, with `medium` and `thumbnail` sizes; the original file untouched: PASS. Q: the uploaded image appears in the sheet's grid but the sheet stays open; a second click inserts it (the plan doesn't say which is expected).
- Image toolbar: W/H 640/480, Thumb/Medium/Full (no Large, none exists), Reset; Thumb → 150×150; Reset twice → 640/480 both times; alt `He said "hi" & <b>` saved escaped; Link to Full Image wraps it in `<a href=…full…>` with `linkDestination:"media"`; Align Right → `alignright` and `"align":"right"`; validator VALID: PASS.
- Observation: macOS smart quotes turn the alt text's `"hi"` into `“hi”`.
- Not run: Finder drags (the Finder window couldn't be placed beside the editor reliably), multi-file drops, upload failures, gallery sheet.

### 7.28 Paste (local draft "QA paste", clipboard set with `setpb` from `Scripts/fixtures/paste/`)

- Google Docs: heading, bold/italic/struck/link, a nested list, a table with the right-aligned number, the image, a separator, a centred line: PASS. Word: bulleted and numbered lists with the lettered sub-level, the aligned table, the centred line, and the embedded picture uploaded (media 1348, "Image inserted" toast, a site URL rather than `data:`): PASS. WordPress site: captioned image, button, columns, table, separator, code block, YouTube embed, footnote: PASS. ChatGPT: heading, inline code, list, code block with no "Copy code" line, table, quote: PASS.
- A hostile clipboard (`onclick`, `onerror`, `<script>`, SVG `onload`, an `<iframe srcdoc>`, `<form>`, `<object data=javascript:>`, `<style>`, `<details ontoggle>`, `javascript:` hrefs, `data-pm-slice`, inline colour styles): nothing ran (the page never turned red), and SQLite holds none of it; the Details block and the text survive; the whole draft is validator VALID: PASS.
- A multi-line paste into the title stays one line: PASS. (The Google Docs fixture's plain flavour has a line break between inline runs, so the title read "bold , italic ,"; that's the fixture, not Quill.)
- **Q:** an image pasted from another WordPress site keeps that site's attachment ID (`"id":12`, `wp-image-12`), and the src stays hotlinked to the other site. ID 12 doesn't exist on Studio, but on a site where it does, Gutenberg's media panel would show the wrong attachment. Core's srcset filter checks the file name, so the front end is probably unaffected (read, not confirmed).

### 7.19 Embeds

- The Embed button's field inserts cards reading "YouTube embed", "Vimeo embed" and "Embed" (unknown site): PASS. **Each new insert replaces the previous, still-selected embed: FAIL (#11).** A hostile URL (`"><img onerror…>`, `<!-- -->`) is escaped in both the block comment (`"`, `--`) and the figure text; validator VALID: PASS.

### 7.10 Delete / trash

- Right-click → Move to Trash → confirm ("will be moved to the WordPress Trash"); Cancel does nothing; Move to Trash → REST `status: trash`: PASS. A post already trashed over REST, open in the editor, then trashed from Quill → no 410 alert, the row goes, the editor closes: PASS.

### 7.2 Sidebar (partial)

- Status filter counts (All 62, Published 5, Draft 57, Scheduled with no count) match REST; picking one narrows the list and turns the button amber: PASS. Observation: the filter persists while posts open, as designed.

### 7.7 Schedule and terms (site timezone set to Asia/Kolkata, +5:30)

- Schedule toggle → Status "Scheduled", date an hour ahead; Schedule → REST `future`, `date_gmt` 01:15:52Z, the same instant the Mac showed (8:15 PM EST), `date` 06:45 site time: PASS. **Q:** the panel shows the date in the Mac's timezone, not the site's (Gutenberg uses the site's).
- Status → Published on the scheduled post → publishes now (`date_gmt` = now): PASS; the button becomes Update and a Share button appears.
- A tag created over REST after Quill loaded ("Quill probe"), then typed as new in Quill → saved with the existing tag 66, no duplicate: PASS. A tag "Tag, with comma" is created whole: PASS. **Entities in term names: FAIL (#12).**

### 7.26 Media (partial)

- Right-click → Delete → "Delete Permanently? … cannot be undone" → the item leaves the grid and REST returns 404: PASS.

### 7.27 / 7.17 / 7.14 / 7.12 quick checks

- In Media with no post: Edit → Paste as Markdown greyed; Find… / Find Next / Find Previous and Block/Section Up/Down greyed: PASS (but see #14).
- The File menu's publish item follows the Status picker: Pending Review → "Submit for Review" (⇧⌘P), Private → "Publish Privately": PASS. Changing only the status makes Revert appear, and Revert puts it back to Draft: PASS.
- The editor's context menu has only Cut/Copy/Paste (no AutoFill or Services): PASS (but see #13). The title field's menu has Cut/Copy/Paste with the right states: PASS.
- Post Settings for a post shows Status, Publish Date/Schedule, Categories, Tags, Featured Image, Slug, Excerpt: PASS (layout only, light mode).

## Final state

- Quill dev build quit; no Quill process left. `credentials.json`, `ai_settings.json`, `drafts.db` and `site_profiles.json` restored from `orig/` and checked with `cmp` (identical; sha256 `175e5e16…`, `aeea9d7f…`, `71f8ef35…`). Quill not relaunched afterwards. The extra backup in `~/Documents/Claude/QuillTestBackup-2026-12-09/` was deleted after the restore was verified.
- Fault injector removed from Studio (`mu-plugins/qa-fault-injector.php`, `qa-fault.json`, `qa-fault.log` moved to the session scratchpad).
- Studio timezone restored: `timezone_string` empty, `gmt_offset` 0.
- No application passwords created; the ten on the admin profile all predate this pass.
- Clipboard overwritten (it held the hostile-paste test HTML; nothing secret).
- The Finder window on `~/Documents/Claude/QuillTestFiles/` was left open, pushed low on screen.
- **Created or changed on Studio (left in place):** draft posts 1210–1258 (fixtures, each edited with " x"); 1310, 1316, 1320, 1321, 1335, 1336, 1344 (QA drafts); 1317 (published, tags 66–68); 1318 and 1319 trashed; post 1145 "Block Showcase" (edited during the pass, then restored byte for byte); synced pattern 1329 (1315 deleted); media 1347 `IMG_1234.jpg` (1348 deleted); tags 66 "Quill probe", 67 "Tag, with comma", 68 `x &amp; "q"`; category 69 "Food & Drink".
