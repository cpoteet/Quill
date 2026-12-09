# Quill — Test Suite Reference

_Last updated: 2026-12-08 — 1,026 Swift tests + 3,015 JS tests (3,014 pass, 1 skipped), no failures._

This document is the authoritative reference for Quill's automated test suite and manual testing checklists. It covers how to run every test, what each test covers, and which manual checks to run before a release.

---

## Running the tests

### Full suite (recommended after every code change)

```bash
./test.sh
```

`test.sh` runs both test layers in sequence and prints a pass/fail summary:

1. **Swift tests** — `swift test` (1,026 tests)
2. **JS block parser tests** — `node --test Scripts/test-block-parser.js` (87 tests — pure Node, compared against WordPress's own parser)
3. **JS block serializer tests** — `node --test Scripts/test-block-serializer.js` (165 tests — pure Node; `serializeAttributes` compared with WordPress)
4. **JS preservation tests** — `node --test Scripts/test-editor-preservation.js` (98 tests — live Tiptap editor in jsdom)
5. **JS editor tests** — `node --test Scripts/test-editor.js` (304 tests via Node's built-in runner + jsdom)
6. **JS editor bridge tests** — `node --test Scripts/test-editor-bridge.js` (55 tests — live Tiptap editor in jsdom; `window.flushContent`, `window.insertImage`'s caption, `window.setContent`'s undo history, `closeLeakingTags`, and the Edit and View menus' Find Next/Previous, code view toggle and `historyChanged` on load)
7. **JS editor keyboard tests** — `node --test Scripts/test-editor-keyboard.js` (186 tests — live Tiptap editor in jsdom)
8. **JS gallery tests** — `node --test Scripts/test-editor-gallery.js` (77 tests — live Tiptap editor in jsdom)
9. **JS container tests** — `node --test Scripts/test-editor-containers.js` (763 tests — live Tiptap editor in jsdom)
10. **JS block move tests** — `node --test Scripts/test-editor-block-move.js` (136 tests — live Tiptap editor in jsdom; `block-move.js` (moves and `deleteTopLevelBlocks`), `block-grip.js` and the moves, grip and drop wiring in `editor.html`)
11. **JS outline tests** — `node --test Scripts/test-editor-outline.js` (89 tests — live Tiptap editor in jsdom; `outline.js` and the Outline pane's bridge in `editor.html`)
12. **JS change bar tests** — `node --test Scripts/test-editor-change-bars.js` (103 tests — live Tiptap editor in jsdom; `change-bars.js` and the baseline, bridge and overlay wiring in `editor.html`)
13. **JS passthrough tests** — `node --test Scripts/test-editor-passthrough.js` (65 tests — live Tiptap editor in jsdom)
14. **JS footnote tests** — `node --test Scripts/test-editor-footnotes.js` (65 tests — live Tiptap editor in jsdom)
15. **JS paste tests** — `node --test Scripts/test-editor-paste.js` (167 tests — live Tiptap editor in jsdom)
16. **JS paste source tests** — `node --test Scripts/test-editor-paste-sources.js` (61 tests — real clipboards pasted into the live editor, checked by WordPress's own block validator)
17. **JS inline format tests** — `node --test Scripts/test-editor-inline-formats.js` (24 tests — live Tiptap editor in jsdom)
18. **JS settings registry tests** — `node --test Scripts/test-block-settings-registry.js` (13 tests — pure Node)
19. **JS block settings tests** — `node --test Scripts/test-editor-block-settings.js` (317 tests — live Tiptap editor in jsdom)
20. **JS AI output validity tests** — `node --test Scripts/test-ai-output-validity.js` (73 tests — checked by WordPress's own block validator)
21. **JS evaluate tests** — `node --test Scripts/test-editor-evaluate.js` (24 tests — Evaluate's Apply in the live editor; also keeps `Scripts/fixtures/evaluate/post.editor-text.txt` equal to the editor's search text)
22. **JS fixture validity sweep** — `node --test Scripts/test-fixture-validity.js` (100 tests — same validator, over every fixture)
23. **JS click seat tests** — `node --test Scripts/test-click-seat.js` (30 tests — `click-seat.js` in pure Node, `_seatForPress` and real dispatched mouse events in jsdom against a stubbed view)
24. **JS showcase story tests** — `node --test Scripts/test-showcase-story.js` (10 tests — `video/story.js`, the intro video's and the site's showcase content, loaded in the editor and checked by WordPress's validator)
25. **JS live demo build tests** — `node --test Scripts/test-live-demo-build.js` (4 tests — `site/demo/` equals a fresh `node Scripts/build-live-demo.js`, the editor copy is the source plus one Content-Security-Policy line, every generated page carries its policy and no `eval(`, and the window has none of the stage's video-only parts)
26. **JS live demo model tests** — `node --test Scripts/test-live-demo-model.js` (21 tests — `video/demo/demo-model.js`: the demo's lists, Continue Writing by `Masthead.leads`, opening from the masthead, the publish button, saves and toasts, the inspector, AI availability)
27. **JS live demo outline tests** — `node --test Scripts/test-live-demo-outline.js` (41 tests — `video/demo/outline-model.js`, ported test for test from `OutlineModelTests.swift`, and `outline-panel.js`'s glyphs against the editor grip's)

`test.sh` runs them in that order and stops nothing early — every suite runs, and the summary line reports how many of the twenty-seven passed.

If either layer fails, `test.sh` exits non-zero and reports which suite failed.

### The fixture corpus in real WebKit

```bash
./build.sh
./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"
```

Loads the real `editor.html` in an offscreen WKWebView and runs every
`Scripts/fixtures/settings-*.html` through load → save-untouched → save-after-edit →
save-again, printing a per-fixture report and the first byte of any difference. It
exits non-zero on a mismatch. The `baseline` check fails if the change bars would mark any
block of the fixture, as loaded or straight after its save (`_buildChangeBaseline` against the
loaded document). A `settings-group*` fixture must also load with no locked
card (the `opens` check): a Group wrapped as a card round-trips byte for byte too, so the
byte checks alone cannot show that a Group opened. Proven to fail with a Group holding a Spacer.

It then runs the **script handler probes**: every `Scripts/fixtures/script-sinks/*.html`
(a nested preserved block, an image caption, a gallery caption, and a gallery image with handlers on the image, its link and its figure, each carrying an
`<img onerror>` or handler attribute that counts itself in `window.__quillScriptRan`) through load, save,
code view, copy, a gallery rebuild (with the gallery's `sourceHTML` cleared, so the image and link attributes go through the carrier), paste, and a synced-pattern card given the source as its fetched title and content (`setSyncedPattern`), as does the corpus fixture
`settings-script-handlers.html` (a Custom HTML block). It fails if any handler ran.
jsdom never loads images, so this is the only test that can see post markup run
script inside the editor. Proven to fail: pointing `inertDocument()` at the live page
makes it report 23 runs, and setting the synced-pattern title with `innerHTML` makes it report 7.

**This is the only test that runs in WebKit, and it must be green before a release.**
Every jsdom suite can pass while WebKit does something else: the inline-style
re-serialization bug (hex colours becoming `rgb()`, invalidating every coloured block
in Gutenberg) was green in jsdom the whole time it was shipping, and the attribute
ordering that hid it is WebKit-only. Two earlier WebKit-only failures — the
widget-decoration keystroke drop and the empty-caret `<br>` — have the same shape.

### Paste in real WebKit (after changing paste handling)

`Scripts/paste-harness/harness.swift` pastes real clipboards into the bundled `editor.html` with a native `paste:`, so WebKit's own sanitizer runs first, which no jsdom suite can reproduce. Its modes, and how to check its output with WordPress's validator, are in `Scripts/fixtures/paste/README.md`. Run it after any change to `cleanPastedHTML`, the paste hooks or the carrier. It uses the system pasteboard. Its `quill` mode copies and pastes every corpus fixture inside the editor: 28 of 29 come back byte-for-byte. `accordion-block` does not, because its copy never reaches the pasteboard in the harness; the result is identical at the commit before the copy-provenance change, so it is a harness quirk, not an editor bug. It is also where WebKit was seen running ProseMirror's own paste handler on the editor element before a listener on that element, which jsdom does not show, so the copy, cut and paste listeners are on `document` in the capture phase (`docs/paste.md`).

### The live demo in real browsers (before a release, and after changing `video/demo/`)

The homepage's live demo (`site/demo/`, `video/README.md`, "The live demo") has no automated browser test: the suites above check the build, the model and the Outline's geometry in Node. Serve the site with the `site` launch entry (`http://localhost:8771/`) and go through this list in **Safari** (required; it is the engine Quill's own editor runs in), then **Chrome** and **Firefox**, each at 1120 px or wider, in Light and then in Dark:

- [ ] The still shows first, then the live window replaces it without the page moving; at under 1120 px, and with JavaScript off, only the still shows (no label, note or skip link).
- [ ] Crossing 1120 px with an edit in place swaps to the still and back, and the edit is still there.
- [ ] Flipping the system appearance with the window showing switches the chrome and the editor together; a Make Shorter result waiting for Accept is discarded.
- [ ] Type in the post, including ⌘B and ⌘I.
- [ ] Switch to another post and back: the edit is there with its change bar; ⌘Z right after a switch leaves the post as it loaded.
- [ ] Pages and Drafts show the masthead; a Continue Writing row opens its item and switches tabs.
- [ ] Insert Image opens the picker and inserts the photo with its caption; paste a screenshot: it appears with no placeholder left behind.
- [ ] Paste a YouTube link on its own line (an embed card) and HTML with a remote image: the Network tab shows no request off the site from the demo frames.
- [ ] Outline: drag a block, ⌘-drag (Ctrl in Chrome and Firefox off a Mac) a heading with its section, and Delete Block from the right-click menu.
- [ ] Evaluate shows the recorded review with its note; Make Shorter on the opening paragraph, then Accept; Make Shorter is disabled on any other paragraph.
- [ ] Post Settings → Status → Published, then Publish: the toast, the row's meta and the status icon change.
- [ ] Save a local draft to WordPress: it moves to the top of Posts.
- [ ] Reset brings back the untouched post.
- [ ] Tab from "Watch the one-minute tour" reaches "Skip the live demo"; Esc in the editor moves focus to Reset.
- [ ] Scroll to the end of the post with the wheel over the editor: the page scrolls on.

Chromium was checked in Claude's browser pane on 2026-12-07; Safari and Firefox are still to do.

### The homepage's four steps in real browsers (before a release, and after changing `site/index.html` or `style.css`)

The steps under the hero ("One post, start to finish") follow one post down a rail through four stills; up to 819 px each still is a close-up (`images/*-phone.webp`, from `<picture>` sources with their own `width` and `height`). In **Safari**, **Chrome** and **Firefox**, Light and then Dark:

- [ ] At 1440 and 1120 px each step's whole window shows under its text, with its window edge (not the shadow) at the column's edge; at 1440 px the four windows' text is one size (at 1120 px Write's window is a little smaller, about 0.75 px per point, because the column is narrower than its 0.8 cap). Scrolling down fills each stop and turns the rail solid behind it, ending at step 4's filled check; scrolling back up empties them; with reduced motion they change without animating.
- [ ] At 390 px each step shows its close-up across the full width, above the rail, with rounded corners; the rail resumes below each caption; the page doesn't scroll sideways. At 800 px the close-ups show too, 460 px wide.
- [ ] Crossing 820 px swaps still and close-up without the page jumping by more than the image's own height change.
- [ ] VoiceOver (Safari) reads "list, 4 items" and each step's number and title once; the drawn numbers and the check aren't read.
- [ ] With JavaScript off the steps, every stop filled and the rail solid, the setup counters and the "Also in Quill" links into the User Guide all work.

Chromium was checked in Claude's browser pane on 2026-12-07; Safari and Firefox are still to do.

### A whole site against WordPress's parsers (once per WordPress release)

```bash
node Scripts/compare-export.js ~/Desktop/<export>.xml /Users/Chris/Dev/Studio
```

Reads a WordPress export (wp-admin → Tools → Export) and runs every item through
Quill's `parseBlocks`, WordPress's JavaScript parser and the install's PHP parser
(`Scripts/php-block-parser.php`), and checks that every preserved block's source
rejoins into the original. Exit 0 is a match, 1 lists each item that differs, 3
means the PHP comparison did not run. Not part of `./test.sh`, because the export
is private site content that never enters the repo. `Scripts/wp-release-checks.sh`
runs it in step 3 of the WordPress release checklist (`docs/wordpress-release-audit.md`).

### Every REST call Quill makes (once per WordPress release)

```bash
node Scripts/check-rest-api.js --write
```

Runs every REST call `WordPressClient` and `SiteDiscovery` make against the local
Studio site, with Quill's own queries, and checks the fields Quill decodes; `--write`
adds every write on scratch content it deletes. Refuses any host but a local one.
Not part of `./test.sh`, because it needs Studio. Coverage and output: "The REST
check" in `docs/wordpress-release-audit.md`. `Scripts/wp-release-checks.sh` runs it
with the parser comparison, the export comparison, `./test.sh` and the real-WebKit
fixture check, in step 3 of that checklist.

### Run Swift tests only

```bash
swift test
```

### Run one Swift suite

```bash
swift test --filter WordPressClientTests
swift test --filter AIPromptBuilderTests
# etc. — filter matches the @Suite struct name
```

### Run JS editor tests only

```bash
node --test Scripts/test-editor.js
```

`Scripts/test-ai-output-validity.js` additionally needs the pinned `@wordpress/*` dev dependencies (`npm install` in `Scripts/`).

Requires `node` and the `jsdom` package, installed in **`Scripts/`** (`Scripts/package.json` + `Scripts/node_modules/`), not the repo root — the root has no `package.json` at all.

---

## Swift test suite (1,026 tests, 65 suites)

One file can hold more than one suite: `EditorCoordinatorTests.swift` holds four (`EditorCoordinatorTests`, `EditorPushDecisionTests`, `EditorCoordinatorBridgeTests`, `SyncedPatternScriptTests`), and `PostEditorHelpersTests.swift` holds three (`PostEditorHelpersTests`, `GalleryEditTests`, `SyncedPatternResultTests`), and `TitleTextFieldTests.swift` holds two (`TitleTextFieldTests`, `TitleTextFieldCoordinatorTests`); each suite gets a row.

Framework: Swift Testing, from the toolchain (no package dependency). Target: `Tests/QuillTests/`. Support files: `Tests/QuillTests/Support/`.

### Suite summary

| # | Suite | File | Tests | What it covers |
|---|---|---|---|---|
| 1 | `WPPostDecodingTests` | `WPPostDecodingTests.swift` | 43 | `WPPost` JSON decoding, optional-field defaults (incl. `modified_gmt` and `author`), `editorHTML` fallback, wpautop for classic content, HTML entity decoding, `excerptText` plain-text extraction, empty content from `_fields` list fetch, `meta.footnotes` decoding incl. null, non-string and empty-array payloads |
| 2 | `WPMediaDecodingTests` | `WPMediaDecodingTests.swift` | 26 | `WPMedia`/`MediaDetails`/`MediaSize` float-dimensions gotcha, `filesize`, `thumbnailURL` fallback, `sizedURL(for:)` size resolution incl. "full" slug and blank-URL fallback, `caption`/`captionText` plain-text decoding, `captionHTML` |
| 3 | `PostPayloadTests` | `PostPayloadTests.swift` | 16 | `PostPayload` encoding, scheduling key names, nil omission, footnotes sent under `meta` (and an empty array still sent, so deleting the last note clears it) |
| 4 | `CredentialsTests` | `CredentialsTests.swift` | 5 | `Credentials.basicAuthHeader` base64 encoding; `siteKey` |
| 5 | `WordPressClientTests` | `WordPressClientTests.swift` | 95 | URL construction (incl. literal `+` escaped to `%2B` in query values), `_fields` filter (incl. `modified_gmt` and `author` on the list request), `fetchSiteProfile`, HTTP error mapping (incl. a PHP warning ahead of the JSON explained as a plugin or theme problem), `searchLinks`, auth headers, Content-Disposition escaping, media fetch/upload/delete/alt-text/title/caption (incl. the `page`/`per_page`/`offset` paging parameters), `mediaMatchesSearch` (the `include`+`search` recheck of one item), streaming uploads, `currentUser` (the user's ID and capability, then a post's `action-unfiltered-html` link; a failed second request leaves the capability `nil`), `fetchSyncedPatterns` and `syncedPatternEditURL` |
| 6 | `JSONFileStoreTests` | `JSONFileStoreTests.swift` | 9 | Round-trip, chmod 600, atomic write, nil-on-absent |
| 7 | `CredentialsStoreTests` | `CredentialsStoreTests.swift` | 10 | Credentials persistence, `AppSupportDirectory`, `AISettingsStore` |
| 8 | `DraftStoreTests` | `DraftStoreTests.swift` | 19 | Local draft CRUD, ordering, unicode, non-existent ID safety, the `footnotes` column round-trip and erasure |
| 9 | `AutosaveStoreTests` | `AutosaveStoreTests.swift` | 18 | Autosave CRUD, one-per-post, keyed by site, `stashTimes` per site, `autosavesDidChange` on save and delete, unsited rows adopted once, `serverModified`, `savedAt` ordering, footnotes stashed and replaced in step with title and content |
| 10 | `TaxonomyCacheTests` | `TaxonomyCacheTests.swift` | 12 | Category/tag cache, TTL boundary, replace semantics, collision guard |
| 11 | `AppDatabaseTests` | `AppDatabaseTests.swift` | 6 | Migration idempotency, old-schema `type` column backfill, `footnotes` column added to existing drafts and autosaves tables, autosaves rebuilt with a site key, drafts and autosaves independent |
| 12 | `AIPromptBuilderTests` | `AIPromptBuilderTests.swift` | 27 | Generate Post's system prompt (date, the no-invention rule, guide and search paragraphs only when they apply), user prompt and JSON schema; `parseGenerated` (citation wrappers stripped with their words kept, space before `,` and `.` closed and before `; : ! ?` only after a citation, tables normalized, empty or truncated replies rejected); the style-guide sample reduction, header and prompt; `cleanOperationResult`; and `normalizeAITables` — inline styles stripped from every table tag, core's fixed-layout class added, and the tag match stopping at a word boundary so `<table-of-contents>` is left alone |
| 13 | `AnthropicClientTests` | `AnthropicClientTests.swift` | 62 | `requestBody` for every row of the reasoning table (never `thinking: disabled`), `max_tokens` budgets and cap, JSON schema in `output_config.format` sent with `properties` in `required` order, direct web search; web search version fallback on the API's real rejection text; `pause_turn` continuations; refusal; the cut-off message suggesting lower reasoning only when thinking was sent; the 600-second timeout; `listModels` (capabilities, newest first, paging, 401); `verifyKey`, headers, text joining and error handling |
| 14 | `PostItemTests` | `AppStateTests.swift` | 11 | `PostItem.id`, `.title`, `.statusBadge`, `.isRemote` computed properties |
| 15 | `SidebarSectionTests` | `AppStateTests.swift` | 8 | `SidebarSection.icon` and `.shortTitle` for all cases |
| 16 | `AppStateLoadingTests` | `AppStateTests.swift` | 2 | `AppState` initial loading flags (`isLoadingList`, `hasLoadedList`, `isLoadingMedia`, `hasLoadedMedia`) |
| 17 | `AppStateFilteredItemsTests` | `AppStateTests.swift` | 15 | `AppState.filteredItems` per section, search filtering, a new draft clearing the search and starting with an empty title; `switchSection` closing the inspector first and running the follow-up after the switch, or at once for the section already showing |
| 18 | `SectionIsEmptyTests` | `AppStateTests.swift` | 5 | `AppState.sectionIsEmpty` per section |
| 19 | `EditorCoordinatorTests` | `EditorCoordinatorTests.swift` | 13 | `isAllowedExternalURL` URL scheme allowlist; `isEditorPage`; `mediaSizesDict(for:)` size-dict construction incl. "full"-entry fallback; every message handler the page posts to registered by `EditorView` and handled by the coordinator; `misspelledWords(in:completion:)` returning on the main actor; `PastedImage.decode` and `PastedImage.forgetScript` |
| 20 | `PostEditorHelpersTests` | `PostEditorHelpersTests.swift` | 76 | `previewURL` query/fragment handling; `PostSettings(post:)` and `plainExcerpt`; `autosaveRestoreBaseline` (the conflict baseline a restored autosave keeps); `stashAfterSave` (what happens to the autosave stash when a save finishes for a post the user has left); `adoptSavedSettings` (status, date and slug from the save response, and what a status or date chosen during the save keeps); `previewOverwritesPost` (which previews run the conflict check); status helpers (`publishButtonTitle`, `publishButtonIcon`, `toastMessage`, `statusDidChange` for future/private/pending, `scheduledDateHasPassed`, `effectiveStatus`, `payloadDate`, a chosen date over the server's, a future server date reset only when publishing); `PostStats` reading time; dropped-image upload progress/summary message builders; a pasted image's file extension; `outlineMoveTarget` (what ⌃⌘↑/↓ moves while the Outline has focus), `outlineSectionMoveEnabled` and `outlineSectionMoveTarget` (Edit → Move Section Up/Down, ⇧⌃⌘↑/↓) , `outlineToggle` (what ⌃⌘O does) and `paneButton` (what the Outline, Post Settings and Evaluate buttons do) |
| 21 | `UpdateCheckerTests` | `UpdateCheckerTests.swift` | 12 | `isNewer` semantic version comparison: major/minor/patch, equal, older, different segment counts, large numbers; `normalizeVersion` tag-prefix stripping |
| 22 | `MimeTypeTests` | `MimeTypeTests.swift` | 12 | `MimeType.forExtension`/`forFile` UTType-backed lookups, case-insensitivity, unknown/empty extension fallback to `application/octet-stream` |
| 23 | `ImageConversionTests` | `ImageConversionTests.swift` | 17 | `ImageConversion.prepareForUpload`/`cleanup`: HEIC/HEIF→JPEG conversion, EXIF orientation and pixel dimensions preserved, per-upload temp directory and its cleanup, pass-through for JPEG/PNG/PDF, fallback to the original when ImageIO cannot decode |
| 24 | `BlockRiskAlarmTests` | `BlockRiskAlarmTests.swift` | 15 | `BlockRiskAlarm`'s three banner stages: title and body copy per stage, singular vs. plural wording, human-readable block display names (incl. Synced Pattern, Page Break, Read More, Custom HTML, and a namespaced third-party block), an em-dash guard across every string in every stage, that only the unacknowledged stage blocks saving, and `PostEditorView.nextAlarm(from:names:)`'s banner lifecycle |
| 24a | `TitleTextFieldTests` | `TitleTextFieldTests.swift` | 3 | `TitleTextField.singleLine`: pasted lines join with one space, blank lines and the spaces around breaks go, U+2028/U+2029 count as breaks |
| 24b | `TitleTextFieldCoordinatorTests` | `TitleTextFieldTests.swift` | 3 | `TitleTextField.Coordinator`'s delegate check, through a real text view: text with breaks typed or pasted (over a selection too) goes in as one line at the selection; text without breaks is left to the text view |
| 25 | `EditorPushDecisionTests` | `EditorCoordinatorTests.swift` | 16 | `EditorPushState`: when a `setContent` push is worth making, keyed on the HTML **and** the footnotes together, and the two half-recording entry points (`recordHTML`, `recordFootnotes`) leaving the other half intact; `BaselinePushState` and `changeBaselineJS` for the change bars |
| 26 | `AIOutputFixtureTests` | `AIOutputFixtureTests.swift` | 2 | Each `Scripts/fixtures/ai/` sample's `.html` equals what `parseGenerated` or `SelectionPrompts.parse` + `cleanOperationResult` make of its JSON `.raw.txt` — the Swift half of the AI output validity suite |
| 27 | `MediaFilterTests` | `MediaFilterTests.swift` | 4 | `MediaFilter` → WordPress `media_type` parameter mapping, `matches(_:)` accepting the same set that mapping asks the server for, and that every filter has a title and an icon |
| 28 | `TaxonomyOrderingTests` | `AppStateTests.swift` | 5 | `AppState.categories`/`tags` sort on assignment and stay sorted after `append`; `sortedByName()` is case-insensitive and locale-aware. This is what keeps `PostSettingsPanel` from sorting per render — see `docs/gotchas.md` |
| 29 | `StatusBadgeTests` | `StatusBadgeTests.swift` | 5 | `statusSymbol(_:)` and `Color.statusColor(_:)` cover the same badge set, `local-post`/`local-page` share one pair, and an unknown status falls back rather than crashing |
| 30 | `PostListRowSubtitleTests` | `PostListRowTests.swift` | 10 | `PostListRow.subtitle`/`statusLabel`/`formattedDate`/`dateText`: date·status for posts, bare status for pages, type-named local drafts, unknown statuses capitalised, unparseable dates truncated, the date is `date_gmt` in local time (falling back to `date`, and to the site date when `date_gmt` is WordPress's zero date) |
| 31 | `GalleryEditTests` | `PostEditorHelpersTests.swift` | 33 | The Custom HTML sheet's `CustomHTMLRequest(body:)`, `EditorCoordinator.customHTMLScript` and `CustomHTMLParts`; `GalleryEdit(body:)` decoding of the editor's edit body, `initialSizeSlug` (Mixed), `showsKeepLinks`; `PostEditorView.galleryPayload` for insert (shape unchanged) and edit: untouched keys sent back, `captionHTML` dropped for a changed caption, Mixed and picked sizes, Keep Current Links (also in a full-image and an unlinked gallery) / None / Full Image, an image with no `WPMedia`, an unchanged size keeping each image's own URL, and the sheet's order |
| 32 | `SiteSwitchTests` | `AppStateTests.swift` | 4 | `AppState.connect`: another site flushes the open post under the old credentials, then clears selection, lists and media; the same site with new credentials, or a first connection, keeps the open post and flushes nothing |
| 33 | `MediaUpdateTests` | `AppStateTests.swift` | 4 | `AppState.updateMedia` finds the item by ID after a save, whatever moved meanwhile, does not add back one that left the list, ignores a save from a site other than the connected one, and changes only the saved field |
| 34 | `SiteDiscoveryTests` | `SiteDiscoveryTests.swift` | 40 | `loadIconData` (bytes, no credentials sent, nil for a missing icon, plain http only on loopback, 2 MB cap), `SiteDiscovery.normalize` (bare host, pasted admin and login URLs, http only on loopback, credentials and fragment dropped, non-web schemes refused), `profileURL`, and `discover` against the REST index: field mapping, entities decoded in the site name, empty strings and an empty `authentication` array, insecure approval and install URLs dropped, not-WordPress and unreachable errors, redirects (incl. a subdirectory install, an index moved off `/wp-json/`, and a redirect off the site ignored), adopting the `www` or bare form of `home`, `Accept: application/json` sent |
| 35 | `AppAuthorizationTests` | `AppAuthorizationTests.swift` | 10 | `AppAuthorization`: nonce shape, every approval-URL parameter and its encoding, a unique `app_name` per attempt, and callback parsing (approved with `+` and `%2B`, rejected, and every ignored case) |
| 36 | `ConnectSiteTests` | `ConnectSiteTests.swift` | 2 | `ConnectSite.verifyAndSave`: credentials are saved only after the check call succeeds |
| 37 | `OnboardingModelTests` | `OnboardingModelTests.swift` | 29 | `OnboardingModel` state transitions: discovery, browser approval and its callbacks, manual entry (with and without an earlier discovery, and its failures), the optional AI key step, when the panel shows, and the site icon |
| 38 | `EditorCoordinatorBridgeTests` | `EditorCoordinatorTests.swift` | 24 | `EditorCoordinator.flushPendingContent`, the `setContent` guard, the `insertImage` call (caption included), the change-bar baseline and dirty flag, the Outline's `outlineChanged`/`outlineCurrent` messages and `setOutlineActive` resend, the `codeViewChanged` and `historyChanged` messages, driven through a `WKWebView` subclass that scripts `evaluateJavaScript` replies |
| 39 | `NetworkFailureTests` | `NetworkFailureTests.swift` | 8 | `NetworkFailure.isConnectivity` decides by `URLError` code (incl. one bridged through `NSError`), never by English description text; the `APIError` and `AnthropicError` connectivity messages it drives, incl. `APIError`'s separate message for a Mac with no connection |
| 40 | `ErrorMessageTests` | `ErrorMessageTests.swift` | 19 | `APIError.isFixedInSettings` and `LoadFailure` (which load failures show Open Blog Settings…), `AnthropicError.httpError` read as sentences rather than JSON, `PostEditorView.aiFailureMessage`, `EditorBanner.clearing`, and `ToastStyle.duration` |
| 41 | `AppStateStatusFilterTests` | `AppStateTests.swift` | 16 | The Posts/Pages status filter: each filter, filter plus search, a separate filter per section, Pending/Private offered only when present and falling back to All (and back again), counts that ignore search, Scheduled sorted soonest first by UTC; `sectionListError` hidden only on Local Drafts |
| 42 | `FeaturedImageSectionTests` | `FeaturedImageSectionTests.swift` | 3 | `FeaturedImageSection.copyDroppedImage`: the dropped file is copied under its own name, alone in a new temp folder (the caller deletes that folder), each drop gets its own folder, and a provider with no image yields `nil` |
| 43 | `AISettingsTests` | `AISettingsTests.swift` | 22 | `AISettings` decoding a file written before model selection, the default model (newest Haiku, else `claude-haiku-5-5`), a pinned model, the reasoning options per model kind and their normalization, and `applyingFetchedModels` (a retired pinned model falls back with a notice) |
| 44 | `EvaluationPromptsTests` | `EvaluationPromptsTests.swift` | 30 | `postText` markers for headings, list items, table rows, tab labels (each before its panel, only in an exact `wp-block-tabs`; elsewhere where they stand), block images with their alt text (in any case, unquoted, or holding `<` or `>`), captions and footnotes, inline images and images in a tab label or caption left unmarked, code and embeds left out, no phantom spaces, every line findable in the editor's text (`Scripts/fixtures/evaluate/`); the review and fact-check prompts (date, publish line, guide paragraph only with a guide, every marker `postText` writes named); the schemas; parsing (no-op findings dropped, claims counted) |
| 45 | `EvaluationStateTests` | `EvaluationStateTests.swift` | 14 | The Evaluate panel's state: either half can fail while the other shows, Facts unavailable without web search, Applied marking, statuses from `findingStatus`, Apply All skipping changed text, each list's count and loading state |
| 46 | `SelectionPromptsTests` | `SelectionPromptsTests.swift` | 8 | The right-click rewrites' prompt: the length targets tiered at 40 and 150 words, the tag order around the selection, each command's instruction, list and table variants that return the whole container, the system prompt with and without a guide, and the JSON reply |
| 47 | `AIModelLoadingTests` | `AppStateTests.swift` | 6 | `AppState.loadAIModelsIfNeeded`: an empty model list is fetched and saved as soon as there's a key; an existing list, a missing key or a failed fetch changes nothing; a key changed during the fetch drops the result |
| 48 | `LinkPickerModelTests` | `LinkPickerModelTests.swift` | 5 | A failed link search sets `searchError` (shown as an `InlineError`) and empties the earlier results; clearing the field, a later successful search, or typing a URL removes the error |
| 49 | `SyncedPatternScriptTests` | `EditorCoordinatorTests.swift` | 4 | `EditorCoordinator.syncedPatternJS`: the `setSyncedPattern(generation, ref, …)` call for a loaded, not-found and failed result, with a title holding quotes and `</script>` JSON-encoded |
| 50 | `SyncedPatternResultTests` | `PostEditorHelpersTests.swift` | 5 | `PostEditorView.syncedPatternResults(for:outcome:)`: a returned pattern is loaded under its ref; a ref WordPress left out, or a pattern with a password, is not found (WordPress renders neither); any error fails every ref; a repeated ref does not trap |
| 51 | `StretchingFlowLayoutTests` | `StretchingFlowLayoutTests.swift` | 3 | `StretchingFlowLayout.tileSize`: tiles never fall under the 140pt minimum, the row's leftover width is under one point per column, a caption strip is added to the square tile, one column in a narrow view, and the layout's `itemSize` when there is no scroll view |
| 52 | `AppStateEditorMountedTests` | `AppStateTests.swift` | 4 | `AppState.editorIsMounted`, which disables the editor's menu commands (Paste as Markdown, the Find and Move submenus, Show Code View, Show Outline, Show Post Settings): false with no selection, in Media, and while onboarding holds a selection with no editor on screen (File → New Post during onboarding); true with a selected draft in an on-screen editor. Without it, any of those chosen with no editor left its trigger stuck `true` |
| 53 | `SiteProfileStoreTests` | `SiteProfileStoreTests.swift` | 2 | `SiteProfileStore`: a site's name, icon URL and icon bytes keyed per `siteKey`; a nil profile removes the entry |
| 54 | `SiteProfileRefreshTests` | `AppStateTests.swift` | 11 | `AppState.refreshSiteProfile`: the stored name shows first, then the fetched one; a failure keeps the stored profile; a nameless site clears the name; a new icon is downloaded, shown and stored, an unchanged one is not downloaded again, a dropped one is cleared, and a failed download, or bytes that are not an image, keep the old icon and retry next time; a result for another site is dropped; any `connect` forgets the user ID, and another site also the name and icon |
| 55 | `MissedScheduleTests` | `AppStateTests.swift` | 12 | `AppState.confirmMissedSchedules`: a still-`future` fetch confirms the miss; a published one replaces the post in `posts` or `pages`, but never a newer entry that arrived meanwhile; a failed fetch confirms nothing; each passed schedule is fetched once, a rescheduled post again; a post crossing the 5-minute grace is picked up on a later call; a check finishes when the task that started it is replaced; a result after a site switch is dropped |
| 56 | `OpenFromMastheadTests` | `AppStateTests.swift` | 6 | `AppState.openFromMasthead`: a local draft opens in Drafts and a stashed page in Pages; a status filter or search that would hide the item is cleared, one that shows it is kept |
| 57 | `MastheadLeadTests` | `MastheadTests.swift` | 21 | `Masthead.leads`: the newest three Continue writing candidates per section (Pages takes local page drafts too), fewer when there are fewer, newest of `modified_gmt`, stash and local `updatedAt`; another author's draft skipped only once the user is known; pending never leads; ties go remote first, then lower ID; the meta lines and `editedPhrase` (named relative time for a week, then the date) |
| 58 | `MastheadScheduledTests` | `MastheadTests.swift` | 9 | `Masthead.scheduled` and `missedCandidates`: the next 14 days, capped at three with confirmed misses first; the 5-minute grace; a confirmation for an earlier schedule does not carry over; Pages shows pages and Drafts nothing; `scheduleDate` gives the weekday, date and time |
| 59 | `MastheadCopyTests` | `MastheadTests.swift` | 6 | `Masthead.displayName` falls back to the host; `emptyLine` asks for a selection, or says the section is empty; `emptyDetail` says new work stays on this Mac; `newItemTypes` gives the empty state's New Post/New Page buttons; `spokenLabel` joins the VoiceOver label with commas |
| 60 | `MastheadRecentlyEditedTests` | `MastheadTests.swift` | 5 | `Masthead.recentlyEdited`: the fallback when Continue writing is empty; any status but scheduled, newest `modified_gmt` first, at most three; another author's post left out once the user is known; Posts and Pages stay in their own section, Drafts has none |
| 61 | `TitlebarDoubleClickActionTests` | `TitlebarDoubleClickActionTests.swift` | 8 | `TitlebarDoubleClickAction`: each Desktop & Dock value of `AppleActionOnDoubleClick` (Fill zooms, None does nothing), the legacy `AppleMiniaturizeOnDoubleClick` fallback, and `current(_:)` reading the setting from the defaults it is given |
| 62 | `OutlineModelTests` | `OutlineModelTests.swift` | 64 | The Outline pane's model: decoding `outlineChanged` (`sectionEnd` on headings, the code view flag, `removed`, `inserted`), row IDs that survive typing, follow a moved section (`moved`), follow their blocks past a delete (`removed`) and its undo (`inserted`) and stay on their blocks through an undo, `indexAfterMove`, `indexAfterRemoval`, `indexAfterInsertion`, the selection after a delete (an unknown one dropped; deleting every block selects the paragraph left), Delete Block and Delete Section targets (nil for a row the snapshot no longer lists) and the section item's title, the deletion announcement, the rows ⌘ tints on a selected heading, the drag result with and without ⌘ (any gap; a drop on its own range sends nothing), ⇧⌃⌘↑/↓ section targets at the edges, ⌃⌘↑/↓ block targets with the snapshot's `rev`, row labels (a heading's text; any other block its type alone), what VoiceOver reads, the VoiceOver announcement, a ⌃⌘O focus request taken, kept or dropped, block markers drawn as the editor grip draws them (its glyphs and text sizes, read from `block-grip.js`, `block-move.js` and `editor.html`), and each row's ink (dynamic in light; fixed at the system's levels in dark, so the drag image stays legible; a selected row's the same) |
| 63 | `ListSelectionTests` | `ListSelectionTests.swift` | 7 | The amber washes: `Color.AmberWash`'s three opacities equal `--amber-wash-*` in `editor.html` (light and dark), are ordered, and resolve to those opacities in each appearance; `Color.accentLine` in dark is the editor's dark `--accent`. `NearestTableAnchor` (in `SidebarView.swift`, used by `focusSidebarList`) finds the sidebar's own table, not an earlier one in the window, the nearest over a farther one, and nil without a view or a table. `TableProbe` is private and has no unit seam (§7.2) |

---

### 1. Model decoding — `WPPostDecodingTests` (43 tests)

File: `Tests/QuillTests/WPPostDecodingTests.swift`

Guards the `WPPost` decoding path, which contains `decodeIfPresent` defaults that have caused production bugs. Also covers `editorHTML` wpautop for classic content and `decodingHTMLEntities()` for title display.

| Test | What it checks |
|---|---|
| `fullPostDecodesAllFields` | All standard fields decode from a complete JSON fixture |
| `pageOmittingCategoriesAndTagsDefaultsToEmpty` | Pages endpoint omits `categories`/`tags` → both default to `[]` without throwing |
| `missingTypeDefaultsToPost` | `type` absent → `"post"` |
| `missingFeaturedMediaDefaultsToZero` | `featured_media` absent → `0` |
| `missingDateGmtDefaultsToEmptyString` | `date_gmt` absent → `""` |
| `missingParentDefaultsToZero` | `parent` absent → `0` |
| `missingCommentStatusDefaultsToOpen` | `comment_status` absent → `"open"` |
| `contentRawPreferredOverRendered` | `content.raw` decoded when present; `editorHTML` returns `raw` |
| `emptyContentRawFallsBackToRenderedForEditorHTML` | `raw == ""` → `editorHTML` returns `rendered` |
| `whitespaceContentRawFallsBackToRenderedForEditorHTML` | `raw == "\n  "` → `editorHTML` returns `rendered` |
| `missingRequiredFieldThrows` | Omitting `id` → decoding throws (required field guard) |
| `futureStatusDecodes` | `status: "future"` decodes without error |
| `classicContentGetsWpautop` | Double-newline classic content → `<p>` wrapped paragraphs |
| `classicContentSingleNewlineBecomesBr` | Single newline → `<br />` within paragraph |
| `classicContentWithInlineHTML` | Inline HTML (`<a>`, `<strong>`) preserved inside `<p>` wrapping |
| `classicContentBlockElementNotWrapped` | Block elements (`<blockquote>`) not double-wrapped in `<p>` |
| `gutenbergContentUnchanged` | Content with `<!-- wp:` comments passed through unchanged |
| `classOnlyGutenbergBlockContentUnchanged` | Content consisting entirely of an unmodeled Gutenberg block (`wp-block-*` class, no `<!-- wp:` comment, no `<p>` tag — `gutenbergPassthrough`'s target case) is not misclassified as classic content and run through `wpautop()`, which would corrupt it before the JS-side parser ever sees it |
| `contentWithParagraphTagsUnchanged` | Content already containing `<p>` tags not re-wrapped |
| `classicContentShortcodePreserved` | WordPress shortcodes preserved inside `<p>` wrapping |
| `classicContentListNotCorrupted` | `<ul>/<li>` not wrapped in `<p>` or injected with `<br>` |
| `classicContentListWithAttributes` | `<ol start="3">` attributes preserved through wpautop |
| `classicExcerptGetsWpautop` | Classic excerpt (no `<p>`, no block comments) gets wpautop |
| `decodesNumericEntities` | `&#8217;` → `'` (right single quotation mark) |
| `decodesHexEntities` | `&#x26;` → `&` |
| `decodesNamedEntities` | `&ldquo;`, `&rdquo;`, `&amp;`, `&lt;`, `&gt;` decode correctly |
| `noEntitiesPassthrough` | Plain text without entities passes through unchanged |
| `decodesMultipleMixed` | Multiple numeric and named entities in one string |
| `excerptTextReturnsRawStrippingHTML` | `excerptText` strips HTML from `raw`, ignores `rendered` |
| `excerptTextReturnsEmptyWhenRawEmpty` | `raw == ""` → `excerptText` returns `""` (no fallback to auto-generated `rendered`) |
| `excerptTextReturnsEmptyWhenRawNil` | `raw == nil` → `excerptText` returns `""` |
| `excerptTextDecodesEntities` | `excerptText` decodes HTML entities (e.g. `&#8217;` → `'`) |
| `missingContentAndExcerptDefaultToEmpty` | No `content`/`excerpt` keys (list fetch with `_fields`) → both default to empty `RenderedString` without throwing |
| `blockGalleryContentSurvivesEditorHTML` | `raw` content containing real `<!-- wp:gallery -->`/`<!-- wp:image -->` block comments survives `editorHTML` unchanged (regression guard — `wpautop`'s classic-content detection must never touch content that already has `<!-- wp:` comments) |
| `footnotesMetaDecodes` | `meta.footnotes` (the JSON string WordPress stores footnote bodies in) decodes onto `WPPost.footnotes` |
| `absentMetaLeavesFootnotesEmpty` | No `meta` key at all → `footnotes` is `""`, not a decode failure |
| `metaWithoutFootnotesKeyLeavesFootnotesEmpty` | A `meta` object with other keys but no `footnotes` → `""` |
| `metaAsAnEmptyArrayStillDecodesTheWholePost` | WordPress sends `meta: []` (an empty PHP array serializes as a JSON array, not an object) → the rest of the post still decodes |
| `nullFootnotesMetaDecodesAsEmpty` | `meta.footnotes: null` → `""` |
| `nonStringFootnotesMetaDoesNotFailTheDecode` | `meta.footnotes` of the wrong type → `""`, and the post still decodes |
| `footnotesJSONSurvivesDecodingByteForByte` | The footnotes JSON string is not re-encoded or re-escaped on the way through |
| `decodesModifiedGmtAndAuthor` | `modified_gmt` and `author` decode onto `modifiedGmt` and `author` |
| `modifiedGmtAndAuthorAreOptional` | Without them → `modifiedGmt` is `""` and `author` is nil, so an older cached response still decodes |

---

### 2. Model decoding — `WPMediaDecodingTests` (26 tests)

File: `Tests/QuillTests/WPMediaDecodingTests.swift`

Guards the float-dimensions gotcha: WordPress returns `width`/`height` as JSON floats (`2560.0`) which Swift's `Int` decoder rejects without the try-Int-then-Double fallback. Also covers `altText`, `thumbnailURL`, `sizedURL(for:)`, and `caption`/`captionText` (which seed the gallery sheet's per-image Alt text and Caption fields).

| Test | What it checks |
|---|---|
| `integerDimensionsDecode` | `"width": 2560` → `Int` |
| `floatDimensionsDecodeToInt` | `"width": 2560.0` → `Int` via the fallback path (regression guard) |
| `filesizeDecodes` | `media_details.filesize` decodes to bytes |
| `filesizeDecodesFromAFloat` | `"filesize": 44606.0` decodes to `44606` bytes, so the inspector's File Size row survives a float payload |
| `aMalformedFilesizeIsNilAndKeepsTheOtherDetails` | `"filesize": "large"` → `nil`, while `width` and `height` still decode |
| `missingFilesizeIsNil` | No `filesize` (uploads from before WordPress 6.0) → `nil`, dimensions still decode |
| `missingMediaDetailsIsNil` | `media_details` absent → `nil`, no throw |
| `missingTitleDefaultsToEmpty` | `title` absent → empty `RenderedString` |
| `sizesMapDecodes` | `sizes` dict with named sizes → `[String: MediaSize]` |
| `sizesDimensionsAsFloatsDecode` | Float `width`/`height` inside `sizes` entries also decode |
| `malformedSizesDoesNotCrash` | `sizes: []` (wrong type) → `try?` swallows it, whole `WPMedia` still decodes |
| `altTextDecodesFromAltText` | `alt_text` key → `altText` property |
| `missingAltTextDefaultsToEmpty` | `alt_text` absent → `""` |
| `thumbnailURLUsesThumbnailSizeWhenPresent` | `sizes["thumbnail"].source_url` present → `thumbnailURL` returns it, not `sourceURL` |
| `thumbnailURLFallsBackToSourceURLWhenNoThumbnailSize` | No `media_details` → `thumbnailURL` returns `sourceURL` |
| `sizedURLUsesMatchingSizeWhenPresent` | `sizedURL(for: "medium")` returns that size's `source_url` when present |
| `sizedURLFallsBackToSourceURLWhenSizeMissing` | Requested slug absent from `sizes` → falls back to `sourceURL` |
| `sizedURLFallsBackToSourceURLWhenMatchedSizeHasBlankURL` | Matched size entry exists but its `source_url` is `""` → falls back to `sourceURL` (regression: a bare `??` on the optional chain would not catch this, since `""` is non-nil) |
| `sizedURLAlwaysUsesSourceURLForFullSlugEvenWhenAFullSizeEntryExists` | `sizedURL(for: "full")` always returns `sourceURL`, ignoring any `sizes["full"]` entry |
| `captionDecodesPlainTextFromRaw` | `caption.raw` present → `captionText` returns the raw string, not the `<p>`-wrapped `rendered` one |
| `captionHTMLKeepsTheRawMarkup` | `captionHTML` is `caption.raw` with its markup and entities, trimmed |
| `captionHTMLIsEmptyForABlankRawCaption` | A whitespace-only `caption.raw` → `captionHTML == ""` after trimming |
| `captionHTMLIsEmptyWithoutARawCaption` | A rendered-only or missing caption → `""` |
| `captionRawHasHTMLStrippedAndEntitiesDecoded` | `caption.raw` with markup/entities (`Bob &amp; <em>Alice</em>`) → `"Bob & Alice"` via `RenderedString.excerptText` |
| `captionWithOnlyRenderedYieldsEmptyText` | Rendered-only payload (no `raw`, the shape a non-`context=edit` fetch returns) → `caption != nil` but `captionText == ""`, so the sheet never prefills a field with HTML |
| `missingCaptionIsNilAndTextIsEmpty` | `caption` absent → `caption == nil`, `captionText == ""`, no throw |

---

### 3. Model encoding — `PostPayloadTests` (16 tests)

File: `Tests/QuillTests/PostPayloadTests.swift`

Guards `PostPayload` encoding — encoding bugs corrupt published content silently. Tests decode the emitted JSON back into a dictionary to assert key names and presence.

| Test | What it checks |
|---|---|
| `schedulingUsesDateGmtKeyNotDate` | Scheduling uses key `date_gmt`, never `date` (scheduling gotcha) |
| `nilDateGmtOmitsKeyFromJSON` | `dateGmt: nil` → key absent from JSON |
| `nilSlugOmitsKeyFromJSON` | `slug: nil` → key absent (preserves server value on update) |
| `nonEmptySlugIncludedInJSON` | Non-nil slug → key present |
| `nilFeaturedMediaOmitsKey` | `featuredMedia: nil` → `featured_media` absent |
| `featuredMediaIncludedWhenSet` | Non-nil `featuredMedia` → key present |
| `zeroFeaturedMediaIsSentToRemoveTheImage` | `featuredMedia: 0` → key present with `0`, which is how a removed featured image reaches the server |
| `nilParentOmitsKey` | `parent: nil` → key absent (posts have no parent) |
| `parentIncludedForPages` | `parent: 5` → key present (pages can have parent) |
| `emptyCategoriesAndTagsEncodeAsEmptyArrays` | `[]` → still encodes as `[]`, not omitted |
| `categoriesAndTagsPopulated` | Non-empty arrays encode correctly |
| `codingKeyNamesAreCorrect` | `featured_media`, `comment_status`, `date_gmt` exact key names asserted |
| `footnotesAreSentUnderMeta` | Footnotes go out as `meta.footnotes`, where `core/footnotes` reads them |
| `nilFootnotesOmitsMetaEntirely` | `footnotes: nil` → no `meta` key at all, so a post with no notes does not touch the field |
| `emptyFootnotesStillSendsMetaSoDeletingTheLastOneClearsIt` | `[]` is sent rather than omitted — omitting it would leave the last deleted note on the server |
| `everyOtherFieldStillEncodesAlongsideMeta` | Adding `meta` does not displace any existing key |

---

### 4. Auth — `CredentialsTests` (5 tests)

File: `Tests/QuillTests/CredentialsTests.swift`

| Test | What it checks |
|---|---|
| `basicAuthHeaderKnownVector` | `user:pass` → exact base64 `"Basic dXNlcjpwYXNz"` |
| `appPasswordWithSpacesEncodedVerbatim` | Spaces in WordPress app passwords encoded as-is, not stripped |
| `basicAuthHeaderHasCorrectPrefix` | Header starts with `"Basic "` |
| `unicodeUsernameEncodedAsUTF8` | Non-ASCII username encoded via UTF-8 bytes |
| `siteKeyIgnoresATrailingSlashAndHostCase` | `https://Example.com/blog` and `https://example.com/blog/` give one key, so a re-entered URL finds its autosaves |

---

### 5. Networking — `WordPressClientTests` (95 tests)

File: `Tests/QuillTests/WordPressClientTests.swift`
Support: `Tests/QuillTests/Support/MockURLProtocol.swift`

`@Suite(.serialized)` — runs sequentially because `MockURLProtocol.requestHandler` is a shared static. Uses `URLSessionConfiguration.ephemeral` with `MockURLProtocol` as the protocol class.

#### URL & request construction (18 tests)

| Test | What it checks |
|---|---|
| `fetchPostsDecodesList` | `fetchPosts` decodes a list of posts |
| `fetchPostsIncludesRequiredQueryParams` | `per_page`, `page`, `context=edit`, `status=…` all present |
| `listRequestAsksForModifiedGmtAndAuthor` | The `fetchAllPosts` `_fields` list includes `modified_gmt` and `author`, which the masthead's Continue writing needs |
| `fetchSiteProfileDecodesTheNameAndIcon` | `GET /wp-json/?_fields=name,site_icon_url`; `Tom &amp; Jerry` → `Tom & Jerry`, and the icon URL decoded |
| `fetchSiteProfileTreatsEmptyAsNil` | An empty `name` or `site_icon_url` → nil, so the header falls back to the host and shows no icon |
| `createPostUsesPostMethodWithJsonContentType` | `POST /posts`, `Content-Type: application/json` |
| `updatePostUsesPutMethodOnPostsId` | `PUT /posts/{id}` |
| `createPageUsesPostMethodOnPagesEndpoint` | `POST /pages` |
| `updatePageUsesPutMethodOnPagesId` | `PUT /pages/{id}` |
| `updateFootnotesSendsOnlyMetaToTheRightEndpoint` | `PUT /pages/{id}` with a body of `meta.footnotes` and nothing else, for a draft preview that WordPress writes into the post without its meta |
| `authorizationHeaderIncludedInRequests` | `Authorization: Basic …` on all requests |
| `requestsAcceptJSONSoWordPressHidesPHPWarnings` | `Accept: application/json` on GET and upload requests, so a site with `WP_DEBUG_DISPLAY` on keeps PHP warnings out of the body |
| `uploadMediaSetsContentTypeFromMimeType` | `Content-Type` matches passed mime type |
| `uploadMediaSetsContentDispositionWithFilename` | `Content-Disposition` includes `filename="…"` |
| `uploadMediaSpacesInFilenameArePercentEncoded` | Spaces in filenames percent-encoded in `filename*` part |
| `contentDispositionFallbackPassesThroughNormalFilename` | Plain filename unchanged in quoted fallback |
| `contentDispositionFallbackEscapesDoubleQuote` | `"` → `\"` in quoted fallback |
| `contentDispositionFallbackEscapesBackslash` | `\` → `\\` in quoted fallback |
| `contentDispositionFallbackStripsNewlines` | Newlines removed from quoted fallback |
| `contentDispositionFallbackStripsControlCharacters` | Control chars (< 32) removed from quoted fallback |
| `contentDispositionFallbackPreservesUnicode` | Unicode (e.g. `café.jpg`) passes through unchanged |
| `uploadMediaEscapesQuotesInContentDispositionFilename` | End-to-end: quoted filename with `"` produces valid `Content-Disposition` header |
| `uploadMediaStreamsFromFileNotHttpBody` | `uploadMedia(fileURL:)` uses `URLSession.upload(fromFile:)`, not `httpBody` (streaming regression guard) |
| `fetchMediaItemHitsCorrectEndpointWithEditContext` | `GET /media/{id}?context=edit`, returns decoded `WPMedia` |
| `fetchMediaByIdsSendsIncludeAndPerPage` | `fetchMedia(ids:)` sends `include` in the given order, `per_page` equal to the count, `context=edit` — the request `GallerySheet` makes to reopen a gallery |
| `fetchMediaByIdsSendsNothingForNoIds` | No ids, no request (an empty `include` would return the whole library) |
| `fetchMediaByIdsBatchesPastOneHundred` | 150 ids → requests of 100 and 50, WordPress's `per_page` cap; the two `include` lists are exactly ids 1–100 and 101–150 |
| `fetchMediaSendsTheRequestedPageAndPageSize` | `page`, `per_page` and `media_type` parsed back out of the query with `URLComponents` |
| `fetchMediaOmitsOffsetUnlessAsked` | no `offset` key unless one is passed; a passed offset reaches the query beside `per_page` — the paging mode `MediaLibraryView` depends on |
| `updateMediaAltTextSendsPostToMediaEndpoint` | `POST /media/{id}` with `application/json` |
| `updateMediaAltTextBodyContainsAltText` | Request body has `{"alt_text":"…"}` |
| `updateMediaAltTextReturnsDecodedMedia` | Response decoded into `WPMedia` |
| `updateMediaTitleSendsTitleInPostToMediaEndpoint` | `POST /media/{id}` whose body has `title` and no `alt_text` |
| `updateMediaTitleReturnsDecodedMedia` | Response decoded into `WPMedia`, with `title.raw` |
| `updateMediaCaptionSendsCaptionInPostToMediaEndpoint` | `POST /media/{id}` whose body is only `caption`, markup included |
| `mediaMatchesSearchSendsIncludeAndSearch` | `mediaMatchesSearch(id:search:)` sends `include=<id>`, `search`, `per_page=1` and `context=edit`, and returns true when the item comes back |
| `mediaMatchesSearchIsFalseForNoResults` | An empty list for that id and search → false, so the library removes just that tile |
| `deleteMediaSendsDeleteWithForceTrueQuery` | `DELETE /media/{id}?force=true` (permanent — vs trash's `force=false`) |
| `createAutosaveSendsToPostAutosavesEndpoint` | `POST /posts/{id}/autosaves` |
| `createPageAutosaveSendsToPageAutosavesEndpoint` | `POST /pages/{id}/autosaves` |
| `autosaveSendsTheAuthorizedJSONPayloadAndIgnoresTheReplyBody` | The autosave request carries `Content-Type: application/json`, a Basic `Authorization` header and the title and content in the body; a reply that is not JSON is not an error, since the response is not decoded |
| `autosaveFailureIsThrown` | A 403 on a page autosave throws `APIError`, so a failed autosave is never reported as saved |
| `fetchAllPostsRequestIncludesFieldsFilter` | `fetchAllPosts` query includes `_fields=` (list fetch omits content body) |
| `fetchPostRequestOmitsFieldsFilter` | `fetchPost` has no `_fields=` (full content required for editor) |

#### Taxonomy (10 tests)

| Test | What it checks |
|---|---|
| `fetchAllCategoriesHitsCategoriesEndpointWithPerPage100` | `per_page=100` |
| `fetchAllCategoriesPaginatesAcrossMultiplePages` | Follows `X-WP-TotalPages` to page 2 |
| `fetchAllTagsHitsTagsEndpointWithPerPage100` | `/tags` endpoint |
| `fetchAllTagsPaginatesAcrossMultiplePages` | Tags pagination |
| `createCategoryUsesPostMethodOnCategoriesEndpoint` | `POST /categories` with `{"name":…}` |
| `createTagUsesPostMethodOnTagsEndpoint` | `POST /tags` with `{"name":…}` |
| `createTagUsesTheExistingTermWhenWordPressSaysItExists` | A 400 `term_exists` (the tag was made elsewhere since the list was cached) fetches `GET /tags/{term_id}` and returns that tag instead of failing the save |
| `createCategoryUsesTheExistingTermWhenWordPressSaysItExists` | The same `term_exists` recovery for categories: `POST /categories`, then `GET /categories/4` from the error's `term_id`, returning that category |
| `createTagRethrowsTermExistsWithoutATermID` | A `term_exists` error with no `data.term_id` is thrown after one request, not looked up |
| `createCategoryRethrowsAnyOtherRejection` | Any other refusal still throws |

#### `currentUser` (9 tests)

Decides whether the Custom HTML sheet shows its CSS and JS tabs. The user's `unfiltered_html` capability is not enough on its own: a multisite non-super-admin, or any user on a site with `DISALLOW_UNFILTERED_HTML`, keeps the role capability but WordPress still strips their scripts and styles. The `wp:action-unfiltered-html` link on a post fetched with `context=edit` is what reflects the real permission (WordPress compacts `https://api.w.org/` relations through its `wp` CURIE; the full URI is accepted too).

| Test | What it checks |
|---|---|
| `canPostUnfilteredHTMLReadsTheCapabilityThenAPostsActionLink` | `GET users/me?context=edit`, then `GET posts` with `context=edit` and `_links`; the capability plus the action link gives true |
| `canPostUnfilteredHTMLAcceptsTheUncompactedRelation` | The full `https://api.w.org/action-unfiltered-html` relation counts as well as the compact `wp:` one WordPress sends |
| `canPostUnfilteredHTMLIsFalseWhenThePostHasNoActionLink` | The capability with no `action-unfiltered-html` link on the post gives false — the multisite and `DISALLOW_UNFILTERED_HTML` case |
| `canPostUnfilteredHTMLFallsBackToTheCapabilityWithNoPosts` | A site with no posts to read the link from falls back to the capability |
| `canPostUnfilteredHTMLIgnoresAPluginCapabilityThatIsNotABool` | siolon.com's `can_runPHP` is a string; decoding every capability as a Bool failed the whole response, so the CSS/JS tabs never showed |
| `canPostUnfilteredHTMLIsFalseWithoutTheCapability` | No `unfiltered_html` key gives false, and no posts request is made |
| `currentUserDecodesIDAndCapability` | `users/me` `{"id":7,…}` → `CurrentUserInfo(id: 7, canPostUnfilteredHTML: true)` |
| `currentUserKeepsTheIDWithoutTheCapability` | The ID is returned even when the capability check stops early |
| `currentUserKeepsTheIDWhenThePostsCheckFails` | A failing posts request (HTTP 500) no longer fails `currentUser`: the ID is returned with `canPostUnfilteredHTML` `nil` (unknown), so the masthead can still tell the user's drafts from other authors' |

#### Error mapping (9 tests)

| Test | What it checks |
|---|---|
| `fetchPostsThrowsOnHTTPError` | Non-2xx → `APIError.httpError` |
| `trashPostTreatsAlreadyTrashedAsDone` | WordPress's 410 `rest_already_trashed` for a post already in the Trash counts as done, for posts and pages (regression row 342) |
| `trashPostThrowsOnHTTPError` | DELETE non-2xx → error |
| `httpErrorPreservesStatusCode` | Status code in `APIError.httpError(statusCode:body:)` |
| `httpErrorPreservesBodyString` | Body string preserved in error |
| `nonUtf8ResponseBodyBecomesEmptyString` | Non-UTF8 body → `body = ""`, no crash |
| `successWithMalformedJsonThrowsDecodingError` | 200 + garbage JSON → `APIError.decodingError` (not `httpError`) |
| `phpWarningAheadOfJSONExplainsThePluginCause` | 200 + a PHP `Deprecated:` line ahead of the JSON → `APIError.decodingError` whose message says a plugin or theme may be adding text to the reply |
| `networkFailureThrowsNetworkError` | `URLError` from mock → `APIError.networkError` |

#### Cancellation (1 test)

| Test | What it checks |
|---|---|
| `urlErrorCancelledRethrowsAsCancellationError` | `URLError(.cancelled)` → `CancellationError`, not wrapped in `APIError.networkError` |

#### Trash (2 tests)

| Test | What it checks |
|---|---|
| `trashPostSendsDeleteRequest` | `DELETE /posts/{id}?force=false` (recoverable) |
| `trashPageSendsDeleteRequest` | `DELETE /pages/{id}?force=false` |

#### `searchLinks` (8 tests)

| Test | What it checks |
|---|---|
| `searchLinksReturnsMergedResults` | All three sub-requests succeed → merged list |
| `searchLinksIgnoresSubrequestFailures` | Media/term failure → others still returned |
| `searchLinksAllSubrequestsFailThrows` | All fail (offline, expired password) → throws, so the link picker shows the error instead of "no results" |
| `searchLinksPostsFailWhileTermsSucceed` | Posts sub-request fails → terms/media still returned |
| `searchLinksPageSubtypeMapsToPageType` | `subtype == "page"` → `.page` result type |
| `searchLinksPostTagTaxonomyMapsToTagType` | A term result with `type == "post_tag"` (WordPress sends no `subtype` for terms) → `.tag` result type |
| `searchLinksUnknownTermTypeFallsToCategory` | Any other term taxonomy in `type` → `.category` |
| `searchQueryPlusCharacterIsPercentEscaped` | A `+` in the search term is escaped to `%2B` in the query string (WordPress/PHP decodes a literal `+` as a space) |

#### Synced patterns (9 tests)

| Test | What it checks |
|---|---|
| `fetchSyncedPatternsAsksForPublishedPatternsInViewContext` | `GET /wp-json/wp/v2/blocks` with `include` (the ids in order), `per_page` equal to the count, `status=publish`, `_fields=id,title,content.protected` and no `context=edit`, which would silently drop every pattern an Author or Contributor can't edit |
| `fetchSyncedPatternsSendsNothingForNoIds` | No ids, no request (an empty `include` would return every pattern) |
| `fetchSyncedPatternsBatchesPastOneHundred` | 150 ids go out as two requests of 100 and 50, WordPress's `per_page` cap, and the results are joined |
| `fetchSyncedPatternsDecodesRawTitleAndProtection` | `title.raw`, and `hasPassword` from `content.protected` (WordPress's `(bool) post_password`, which reads a password of `"0"` as none, as the renderer's `empty()` does) |
| `fetchSyncedPatternsDecodesEntitiesInTheTitle` | A raw title stored as `Q&amp;A &#8211; live` reads `Q&A – live` on the card |
| `fetchSyncedPatternsToleratesMissingTitleAndContent` | `title: {}`, `content: {}`, no `title` and no `content` decode as an empty title and no password rather than throwing, so a sparsely described pattern still gets a card |
| `fetchSyncedPatternsThrowsHTTPError` | A 404 (`rest_no_route`) throws `APIError.httpError(404, _)`, which the editor shows as failed, not as not found |
| `syncedPatternEditURLAtDomainRoot` / `syncedPatternEditURLInSubdirectory` | `{site}/wp-admin/post.php?post={id}&action=edit`, with no doubled slash for a site at `/blog/` |

---

### 6. Storage — `JSONFileStoreTests` (9 tests)

File: `Tests/QuillTests/JSONFileStoreTests.swift`

Tests use an `in: baseDirectory` parameter pointing to a per-test temp dir — fully isolated, no global state.

| Test | What it checks |
|---|---|
| `roundTrip` | `save` → `load` returns equal value |
| `loadReturnsNilWhenAbsent` | No file → `nil`, no throw |
| `deleteRemovesFile` | File gone after `delete()` |
| `deleteWhenAbsentDoesNotThrow` | `delete()` on missing file is a no-op |
| `overwriteKeepsLatestValue` | Save twice → one file with the latest value |
| `savedFileHasChmod600` | Posix permissions after save are `0o600` (security regression guard) |
| `savingLeavesOnlyTheOwnerOnlyFileBehind` | Saving over a 0644 file leaves it 0600, readable, and no temporary file behind. The file is created 0600 before its contents are written; that ordering is not observable from a test |
| `decodeFailureThrows` | Malformed JSON on disk → `load()` throws |
| `distinctFilenamesDontCollide` | Two stores with different names are independent |

---

### 7. Storage — `CredentialsStoreTests` (10 tests)

File: `Tests/QuillTests/CredentialsStoreTests.swift`

`@Suite(.serialized)` — uses `AppSupportDirectory.override` (a global) so only one test at a time writes to the temp dir. Override is set in `init` and cleared in `deinit`.

#### `CredentialsStore` / credentials (3 tests)

| Test | What it checks |
|---|---|
| `saveAndLoad` | Credentials round-trip through `CredentialsStore` |
| `loadReturnsNilWhenEmpty` | No stored creds → `nil` |
| `deleteRemovesCredentials` | Credentials gone after delete |

#### `AppSupportDirectory` (4 tests)

| Test | What it checks |
|---|---|
| `appSupportDirectoryCreatesDir` | `directory()` creates the dir and returns it |
| `appSupportDirectoryIsIdempotent` | Calling `directory()` twice doesn't error |
| `appSupportFileURLJoinsCorrectly` | `fileURL(name:)` appends the name to the dir path |
| `appSupportOverrideKeepsFilesInTempDir` | With override set, no files created under real `~/Library/Application Support/Quill` |

#### `AISettingsStore` (3 tests)

| Test | What it checks |
|---|---|
| `aiSettingsRoundTrip` | Full `AISettings` (apiKey, styleGuide, samplePostIDs, siteURL) round-trips |
| `aiSettingsLoadReturnsNilWhenAbsent` | No file → `nil` |
| `aiSettingsDeleteRemovesSettings` | File gone after delete |

---

### 8. Storage — `DraftStoreTests` (19 tests)

File: `Tests/QuillTests/DraftStoreTests.swift`

Uses `AppDatabase.inMemory()` — each test gets an isolated DB.

| Test | What it checks |
|---|---|
| `createAndFetch` | Create → `fetchAll` returns it |
| `createPageDraft` | `type: "page"` stored correctly |
| `fetchAllPreservesType` | Multiple types returned with correct type field |
| `update` | Updated title/content reflected on next fetch |
| `delete` | Draft gone after delete |
| `loadByIdReturnsNilForUnknownId` | Unknown id → `nil` |
| `loadByIdReturnsCorrectDraft` | Correct draft by id |
| `loadByIdReflectsUpdates` | Load after update returns new content |
| `emptyTitleAndContentRoundTrip` | Blank strings store and load correctly |
| `updateNonExistentIdDoesNotThrow` | Update on missing id → no-op |
| `deleteNonExistentIdDoesNotThrow` | Delete on missing id → no-op |
| `fetchAllOrderedByUpdatedAtDesc` | Most recently updated sorts first |
| `unicodeAndEmojiRoundTrip` | Non-ASCII text, emoji, curly quotes preserved byte-exact |
| `footnotesSurviveCreateAndLoad` | The `footnotes` column round-trips on create → load |
| `updateReplacesFootnotes` | An update writes the new footnotes, not a merge of old and new |
| `draftCreatedWithoutFootnotesReadsBackEmpty` | A draft saved with no notes reads back `""`, never `nil`-shaped garbage |
| `fetchAllCarriesFootnotes` | The list fetch carries footnotes too, so switching posts does not drop them |
| `updateWithoutFootnotesErasesThem` | Saving a draft whose notes were all deleted clears the column |
| `footnotesSurviveAnEditThatOnlyChangesTheContent` | Editing only the body leaves the stored notes intact |

---

### 9. Storage — `AutosaveStoreTests` (18 tests)

File: `Tests/QuillTests/AutosaveStoreTests.swift`

Uses `AppDatabase.inMemory()`.

| Test | What it checks |
|---|---|
| `saveAndLoad` | Autosave round-trip |
| `loadReturnsNilForUnknownPost` | Unknown post id → `nil` |
| `saveOverwritesExisting` | Second save for same post replaces first (one row per post) |
| `deleteRemovesAutosave` | Gone after delete |
| `deleteOnMissingPostIDDoesNotThrow` | Delete on unknown id → no-op |
| `oneSavePerPostID` | Save twice for same id → exactly one row |
| `serverModifiedPreservedExactly` | `serverModified` timestamp stored and returned intact |
| `laterSaveHasNewerSavedAt` | `savedAt` on second save is ≥ first |
| `footnotesSurviveTheStash` | Footnotes round-trip through an autosave |
| `omittedFootnotesDefaultToEmpty` | An autosave written with no notes reads back `""` |
| `resavingWithoutFootnotesErasesThem` | A later autosave with no notes clears the stored ones |
| `replacingAnAutosaveKeepsTitleContentAndFootnotesInStep` | The three fields are replaced together, so a restore can never mix an old body with new notes |
| `deletingTheLastFootnoteStoresAnEmptyArrayNotAnEmptyString` | Deleting the last note stores `[]`, which is what clears the post meta on the next save |
| `samePostIDOnTwoSitesIsTwoStashes` | Post 7 on site A and post 7 on site B are separate rows; deleting one keeps the other |
| `unsitedStashesBelongToTheFirstSiteThatAdoptsThem` | A row from before the site key is invisible until `adoptUnsited`, and only the first site to adopt gets it |
| `adoptionKeepsTheSitedStashWhenBothExist` | When the site already has a stash for that post, the newer sited row wins and the unsited one is dropped |
| `stashTimesListsOnlyThatSite` | `stashTimes(site:)` returns each of that site's stashes with its `savedAt`, and none from another site |
| `savingAndDeletingAnnounceTheChange` | `save` and `delete` post `autosavesDidChange`, which the Continue Writing page uses to re-read stash times after the editor's leave-time flush |

---

### 10. Storage — `TaxonomyCacheTests` (12 tests)

File: `Tests/QuillTests/TaxonomyCacheTests.swift`

Uses `AppDatabase.inMemory()`.

| Test | What it checks |
|---|---|
| `saveAndLoadCategories` | Category list round-trip |
| `staleAfterTTL` | Cache is stale after 25h |
| `freshWithinTTL` | Cache is fresh within 24h |
| `saveAndLoadTags` | Tag list round-trip |
| `staleTagsAfterTTL` | Tags stale after TTL |
| `freshTagsWithinTTL` | Tags fresh within TTL |
| `staleJustAfterTTLBoundary` | Stale at exactly 24h01m |
| `freshJustBeforeTTLBoundary` | Fresh at exactly 23h59m |
| `saveCategoriesReplacesAll` | Save `[1,2]` then `[2,3]` → only `[2,3]` remain (full replace, not merge) |
| `categoryAndTagWithSameIDCoexist` | Category wp_id=1 and tag wp_id=1 don't collide (type is part of PK) |
| `saveEmptyCategoriesYieldsEmptyLoad` | `save([])` → `load()` returns `[]` |
| `isStaleWhenNoDataExists` | No data ever saved → `isStale` returns `true` |

---

### 11. Storage — `AppDatabaseTests` (6 tests)

File: `Tests/QuillTests/AppDatabaseTests.swift`

| Test | What it checks |
|---|---|
| `migrationIsIdempotent` | Running `migrate()` twice on same schema doesn't throw |
| `typeColumnMigratedFromOldSchema` | Old DB (without `type` column) → migrate adds it; existing rows default to `"post"` |
| `footnotesColumnMigratedOntoAnExistingDraftsTable` | A drafts table created before footnotes existed gains the column on migrate, with existing rows readable |
| `footnotesColumnMigratedOntoAnExistingAutosavesTable` | Same for the autosaves table |
| `autosavesTableRebuiltWithASiteKey` | An autosaves table keyed on `post_id` alone is rebuilt with a `(site, post_id)` key, keeping its rows as unsited; reopening does not rebuild again |
| `draftAndAutosaveFootnotesAreIndependent` | The two tables' footnotes do not bleed into each other |

---

### 12. AI — `AIPromptBuilderTests` (27 tests)

File: `Tests/QuillTests/AIPromptBuilderTests.swift`

Pure function tests — no network, no async. Generate Post's prompt text is copied from `docs/superpowers/specs/2026-10-07-ai-prompts-design.md`; the style-guide prompt and sample reduction must stay in step with `Scripts/style-guide-probe.py`.

| Test | What it checks |
|---|---|
| `generateSystemHasDateAndNoInventionRule` | Generate system has date and no invention rule |
| `withoutSearchOmitsSearchParagraphAndLinkSentence` | Without search omits search paragraph and link sentence |
| `generateSystemWithoutGuideOmitsTheVoiceParagraph` | Generate system without guide omits the voice paragraph |
| `generatePromptNamesHTMLElementsAndJSONFields` | Generate prompt names htmlelements and jsonfields |
| `parseGeneratedReadsTheFields` | Parse generated reads the fields |
| `parseGeneratedClosesSpaceBeforePunctuation` | A space before `,` or `.` is always closed; a space before `;` `:` `!` `?` is closed only where a stripped citation tag left it |
| `parseGeneratedKeepsFrenchSpacingBeforeHighPunctuation` | `Pourquoi ?` and `Attention :` keep their space — French typography puts one before `; : ! ?` |
| `parseGeneratedStripsCiteTagsAndNormalizesTables` | Parse generated strips cite tags and normalizes tables |
| `parseGeneratedRejectsAnEmptyPostOrTruncatedJSON` | Parse generated rejects an empty post or truncated JSON |
| `nonTableInlineStylesLeftAlone` | Non table inline styles left alone |
| `tableWithOwnClassKeepsIt` | Table with own class keeps it |
| `cleanOperationResultTrims` | Clean operation result trims |
| `cleanOperationResultNormalizesTables` | Clean operation result normalizes tables |
| `tableWithBothStyleAndClassKeepsOnlyTheClass` | Table with both style and class keeps only the class |
| `styleIsStrippedFromEveryTableTagIncludingCaptionAndFoot` | Style is stripped from every table tag including caption and foot |
| `strippingStyleLeavesTheOtherAttributesAndText` | Stripping style leaves the other attributes and text |
| `singleQuotedStylesAreStrippedToo` | Single quoted styles are stripped too |
| `multipleTablesEachGetTheDefaultLayoutClass` | Multiple tables each get the default layout class |
| `reduceSampleKeepsStructuralTagsWithoutAttributes` | Reduce sample keeps structural tags without attributes |
| `reduceSampleTurnsImagesIntoMarkersAndKeepsCaptions` | Reduce sample turns images into markers and keeps captions |
| `reduceSampleRemovesOtherTagsButKeepsText` | Reduce sample removes other tags but keeps text |
| `reduceSampleKeepsWordsApartAcrossBreaksAndRemovedBlocks` | Reduce sample keeps words apart across breaks and removed blocks |
| `reduceSampleDropsEmptyElements` | Reduce sample drops empty elements |
| `reduceSampleDecodesEntitiesButKeepsMarkupEncoded` | Reduce sample decodes entities but keeps markup encoded |
| `sampleHeaderHasTitleAndFormattedCount` | Sample header has title and formatted count |
| `styleGuidePromptHasTheEightLabelsInOrder` | Style guide prompt has the eight labels in order |
| `styleGuidePromptNumbersSamplesWithTitleAndCount` | Style guide prompt numbers samples with title and count |

The table tag match ends at a word boundary that excludes `-` and word characters (`(?![-\w])`). Without it, `table\b` matched the `table` in `<table-of-contents style="…">` and rewrote it into `<table class="has-fixed-layout"-of-contents>` — a custom element mangled into invalid markup.

---

### 13. AI — `AnthropicClientTests` (62 tests)

File: `Tests/QuillTests/AnthropicClientTests.swift`
Support: `Tests/QuillTests/Support/AnthropicMockURLProtocol.swift`, `Tests/QuillTests/Support/AIModelFixtures.swift` (the Models API values recorded on 2026-10-07)

`@Suite(.serialized)` — uses its own `AnthropicMockURLProtocol` subclass with a separate `static var requestHandler` to avoid races with `WordPressClientTests`' `MockURLProtocol`. Body reconstruction: URLSession clears `httpBody` in URLProtocol; `AnthropicMockURLProtocol.startLoading()` reads the body from `httpBodyStream`. The web search rejection fixture is the exact 400 the API returned on 2026-10-07 for an unknown tool type.

| Test | What it checks |
|---|---|
| `adaptiveModelDefault` | Adaptive model default |
| `adaptiveLevel` | Adaptive level |
| `enabledOnlyOff` | Enabled only off |
| `enabledOnlyMedium` | Enabled only medium |
| `enabledOnlyLowAndHighBudgets` | Enabled only low and high budgets |
| `requestForUnknownModelOmitsThinking` | Request for unknown model omits thinking |
| `adaptiveLevelTheModelDoesNotOfferSendsNoEffort` | An effort level missing from the model's list sends adaptive thinking with no `output_config.effort` |
| `enabledOnlyLevelWithoutABudgetSendsNoThinking` | `xhigh` and `max` have no enabled-thinking budget, so nothing is added to `max_tokens` |
| `neverSendsDisabledThinking` | Never sends disabled thinking |
| `maxTokensCappedAtModelLimit` | Max tokens capped at model limit |
| `jsonSchemaGoesInOutputConfigFormat` | Json schema goes in output config format |
| `webSearchToolIsDirect` | Web search tool is direct |
| `systemAndUserMessage` | System and user message |
| `optionsFromSettingsUseResolvedModelAndNormalizedReasoning` | Options from settings use resolved model and normalized reasoning |
| `refusalThrowsRefused` | Refusal throws refused |
| `textIsJoinedFromTextBlocksOnly` | Text is joined from text blocks only |
| `sharedSessionTimeoutIs600` | Shared session timeout is600 |
| `requestHasApiKeyHeader` | Request has api key header |
| `requestHasVersionHeader` | Request has version header |
| `requestHasContentTypeHeader` | Request has content type header |
| `noBetaHeaderSent` | No beta header sent |
| `toolsAbsentWhenWebSearchOff` | Tools absent when web search off |
| `toolsPresentWhenWebSearchOn` | Tools present when web search on |
| `systemBlockHasCacheControlEphemeral` | System block has cache control ephemeral |
| `singleTextBlockReturnsText` | Single text block returns text |
| `multipleTextBlocksAreJoinedInOrder` | Multiple text blocks are joined in order |
| `nonTextBlocksExcludedFromJoin` | Non text blocks excluded from join |
| `allNonTextBlocksThrowsNoTextContent` | All non text blocks throws no text content |
| `truncatedTrueWhenStopReasonIsMaxTokens` | Truncated true when stop reason is max tokens |
| `cutOffStructuredReplyThrowsCutOffWithTheTool` | A JSON reply cut off at `max_tokens` throws `cutOff`, carrying the accepted web search tool |
| `thinkingThatUsesTheWholeBudgetThrowsCutOff` | Thinking that uses the whole budget throws `cutOff`, not "no text content" |
| `cutOffMessageSuggestsLowerReasoningOnlyWhenThinkingWasSent` | `cutOff(reasoned:)`: the message mentions reasoning only when the request sent thinking, since lowering reasoning cannot help a request that had none |
| `truncatedFalseWhenStopReasonIsEndTurn` | Truncated false when stop reason is end turn |
| `missingStopReasonFieldDoesNotThrowAndIsNotTruncated` | Missing stop reason field does not throw and is not truncated |
| `nonOkStatusThrowsHttpError` | Non ok status throws http error |
| `httpErrorPreservesBodyString` | Http error preserves body string |
| `malformedJsonThrows` | Malformed json throws |
| `networkFailureThrows` | Network failure throws |
| `networkFailureWrapsAsAnthropicNetworkError` | Network failure wraps as anthropic network error |
| `networkErrorPassesThroughUnrecognizedMessage` | Network error passes through unrecognized message |
| `verifyKeyRequestsModelsWithKeyAndVersion` | Verify key requests models with key and version |
| `verifyKeySucceedsOn200` | Verify key succeeds on200 |
| `verifyKeyThrowsInvalidKeyOn401` | Verify key throws invalid key on401 |
| `verifyKeyThrowsHTTPErrorOn500` | Verify key throws httperror on500 |
| `verifyKeyWrapsTransportFailureAsNetworkError` | Verify key wraps transport failure as network error |
| `listModelsDecodesCapabilities` | List models decodes capabilities |
| `listModelsSortsNewestFirst` | List models sorts newest first |
| `listModelsFollowsPaging` | List models follows paging |
| `listModelsInvalidKeyThrowsInvalidKey` | List models invalid key throws invalid key |
| `triesNewestVersionFirst` | Tries newest version first |
| `matchingRejectionRetriesNextVersion` | Matching rejection retries next version |
| `unrelated400IsNotRetried` | Unrelated400 is not retried |
| `knownVersionIsUsedDirectly` | Known version is used directly |
| `knownToolOutsideTheListIsTriedFirstThenTheList` | A remembered version Quill doesn't list goes first; when it is rejected the list starts from the newest |
| `rejectedKnownVersionFallsBackOnlyToOlderOnes` | A rejected remembered version moves on to the versions after it, never back to newer ones |
| `oldestVersionRejectedSurfacesTheAPIError` | When every version is rejected, the last 400 is thrown as `httpError` after exactly one try each |
| `noToolWithoutWebSearch` | No tool without web search |
| `pauseTurnContinuesAndJoinsText` | Pause turn continues and joins text |
| `pauseTurnStopsAfterThreeContinuations` | Pause turn stops after three continuations |
| `structuredOutputAcrossPauseTurnParsesLastText` | Structured output across pause turn parses last text |
| `schemaPropertiesAreSentInRequiredOrder` | Schema properties are sent in required order |
| `invalidKeyMessage` | Invalid key message |

---

### 14. View-model — `PostItemTests` (11 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `remotePostIdFormatsAsRemoteDashId` | `PostItem.remote(post).id == "remote-5"` |
| `localDraftIdFormatsAsLocalDashId` | `PostItem.local(draft).id == "local-5"` |
| `remoteAndLocalWithSameNumericIdDoNotCollide` | `"remote-5" != "local-5"` (sidebar selection guard) |
| `remotePostTitleUsesRenderedTitle` | `post.title.rendered` used as display title |
| `remotePostWithEmptyTitleReturnsUntitled` | Empty rendered title → `"Untitled"` |
| `localDraftTitleUsesDraftTitle` | `draft.title` used as display title |
| `localDraftWithEmptyTitleReturnsUntitled` | Empty draft title → `"Untitled"` |
| `remoteStatusBadgeIsPostStatus` | `post.status` (e.g. `"draft"`) used directly |
| `localPostStatusBadgeIsLocalPost` | `type="post"` → `"local-post"` |
| `localPageStatusBadgeIsLocalPage` | `type="page"` → `"local-page"` |
| `onlyARemoteItemReportsItselfAsRemote` | `.isRemote` true for a remote post, false for a local draft — the sole gate on File → Revert to Saved and Preview in Browser |

### 15. View-model — `SidebarSectionTests` (8 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `postsIcon` | `.posts.icon == "doc.text"` |
| `pagesIcon` | `.pages.icon == "doc.plaintext"` |
| `localDraftsIcon` | `.localDrafts.icon == "pencil"` |
| `mediaIcon` | `.media.icon == "photo"` |
| `postsShortTitle` | `.posts.shortTitle == "Posts"` |
| `pagesShortTitle` | `.pages.shortTitle == "Pages"` |
| `localDraftsShortTitle` | `.localDrafts.shortTitle == "Drafts"` |
| `mediaShortTitle` | `.media.shortTitle == "Media"` |

### 16. View-model — `AppStateLoadingTests` (2 tests)

File: `Tests/QuillTests/AppStateTests.swift`

Tests that `AppState` initializes with loading flags set correctly — `isLoadingList`/`isLoadingMedia` start `true` and `hasLoadedList`/`hasLoadedMedia` start `false`, so views show a spinner instead of flashing an empty state before the first fetch completes.

| Test | What it checks |
|---|---|
| `initialListStateWaitsForFirstLoad` | `isLoadingList == true`, `hasLoadedList == false` on fresh `AppState` |
| `initialMediaStateWaitsForFirstLoad` | `isLoadingMedia == true`, `hasLoadedMedia == false` on fresh `AppState` |

### 17. View-model — `AppStateFilteredItemsTests` (15 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `postsSectionMapsRemotePosts` | `.posts` section → `[.remote(…)]` items |
| `pagesSectionMapsRemotePages` | `.pages` section → `[.remote(…)]` items |
| `localDraftsSectionMapsLocalDrafts` | `.localDrafts` section → `[.local(…)]` items |
| `mediaSectionReturnsEmpty` | `.media` section → always `[]` |
| `emptySearchReturnsAllItems` | `searchText == ""` → guard exits early, all items returned |
| `searchFiltersCaseInsensitively` | `"hello"` matches title `"Hello World"` |
| `searchReturnsEmptyForNoMatch` | `"zzz"` matches nothing |
| `partialTitleMatchReturnsItem` | `"World"` matches `"Hello World"` |
| `whitespaceOnlySearchFiltersOutAllNormalTitles` | `"   "` is non-empty so filtering applies; normal titles have no 3-space run → empty result |
| `searchOnlyAppliesToActiveSection` | Search on `.posts` doesn't bleed into `.pages` data |
| `newDraftClearsTheSearchSoItIsListed` | `createNewDraft` (⌘N) clears the search, so the new draft is listed in Drafts rather than hidden behind "No Results" (run-log issue 1) |
| `newDraftStartsWithAnEmptyTitle` | A new draft is stored with an empty title, so the editor shows the "Title" placeholder and WordPress never receives a literal "Untitled" |
| `switchingSectionClosesTheInspectorNowAndSwitchesAfterwards` | `switchSection(to:then:)` closes the open inspector and bumps `inspectorCloseToken` at once, leaves `selectedSection` alone until the close has played, then switches and runs the follow-up (the section picker no longer slides after an open inspector) |
| `switchingSectionWithoutAFollowUpStillSwitches` | The default empty follow-up still ends on the new section |
| `switchingToTheCurrentSectionRunsTheFollowUpAndLeavesTheInspectorOpen` | A switch to the section already showing runs the follow-up at once and neither closes the inspector nor bumps the token, so Upload Media… from Media keeps Media Info open |

---

### 18. View-model — `SectionIsEmptyTests` (5 tests)

File: `Tests/QuillTests/AppStateTests.swift`

Tests the `sectionIsEmpty` computed property on `AppState`, used by `SectionEmptyState` and `EmptyEditorPlaceholder` to show contextual empty-state messages.

| Test | What it checks |
|---|---|
| `postsEmptyWhenNoPosts` | `.posts` section with no posts → `true` |
| `postsNotEmptyWhenPostsExist` | `.posts` section with posts → `false` |
| `pagesEmptyWhenNoPages` | `.pages` section with no pages → `true` |
| `localDraftsEmptyWhenNoDrafts` | `.localDrafts` section with no drafts → `true` |
| `mediaEmptyWhenNoMedia` | `.media` section with no media → `true` |

---

### 19. Security — `EditorCoordinatorTests` (13 tests)

File: `Tests/QuillTests/EditorCoordinatorTests.swift`

Guards the `isAllowedExternalURL` scheme allowlist (linked to the S2 security finding: clicked links in the editor must not be handed to `NSWorkspace.shared.open` with arbitrary schemes) and `mediaSizesDict(for:)`, the pure helper `handleRequestMediaSizes` uses to build the size dict sent to `setMediaSizes` in the JS editor.

| Test | What it checks |
|---|---|
| `onlyTheEditorsOwnFileMayLoad` | The web view may load only `editor.html` itself (a fragment allowed): another bundle file, a local page, a `..` path out of the bundle, or a web URL of the same name is cancelled |
| `httpURLIsAllowed` | `http://` → allowed |
| `httpsURLIsAllowed` | `https://` → allowed |
| `mailtoURLIsAllowed` | `mailto:` → allowed |
| `fileURLIsNotAllowed` | `file:///` → blocked |
| `javascriptURLIsNotAllowed` | `javascript:` → blocked |
| `ftpURLIsNotAllowed` | `ftp://` → blocked |
| `schemeCheckIsCaseInsensitive` | `HTTPS://` → allowed (lowercased before compare) |
| `mediaSizesDictAddsFullFallbackWhenSizesOmitsIt` | `media_details.sizes` missing a `"full"` entry gets one synthesized from `source_url`/top-level width/height |
| `mediaSizesDictPreservesExistingFullEntry` | A server-provided `"full"` entry in `sizes` is not overwritten |
| `mediaSizesDictFallsBackToSourceURLWhenNoSizesAtAll` | No `media_details.sizes` at all still yields a single `"full"` entry from `source_url` |
| `mediaSizesDictReturnsNilWhenSourceURLIsEmpty` | Empty `source_url` → `nil` (no usable size data) |
| `everyHandlerThePagePostsToIsRegisteredAndHandled` | Every `messageHandlers.<name>` in `Resources/*.html` and `*.js` (read from the files) is registered in `EditorView` and has a `case` in `EditorCoordinator`: the jsdom suites stub every handler, so an unregistered name (`outlineChanged`, say) passes them all while the message goes nowhere |
---

### 20. Editor helpers — `PostEditorHelpersTests` (76 tests)

File: `Tests/QuillTests/PostEditorHelpersTests.swift`

Tests `PostEditorView` static helpers that are pure functions and can be exercised without instantiating the SwiftUI view.

#### `previewURL` (5 tests)

| Test | What it checks |
|---|---|
| `previewURLRefusesANonWebScheme` | A `file:` or `javascript:` link from the server gives no preview URL, so nothing is opened |
| `previewURLAppendsFreshQueryToCleanURL` | Pretty permalink gets `?preview=true` appended |
| `previewURLAppendsPreviewAlongsideExistingQuery` | Plain permalink `/?p=123` becomes `/?p=123&preview=true` (not double `?`) |
| `previewURLReplacesExistingPreviewFalseParam` | Existing `preview=false` is replaced, not duplicated |
| `previewURLPreservesMultipleExistingParams` | Other query params survive the transformation |
| `previewURLPreservesFragment` | `#section` fragment is preserved alongside the new query |

#### `autosaveRestoreBaseline` (4 tests)

A restored autosave keeps the server `modified` it was edited from as the conflict baseline, so ⌘S after a web edit raises the conflict alert instead of overwriting it (issue #11).

| Test | What it checks |
|---|---|
| `autosaveOnUnchangedServerKeepsTheServerBaseline` | Timestamps match → baseline equals the server's, so saving proceeds without an alert |
| `autosaveOnChangedServerKeepsItsOwnBaseline` | Server changed since the autosave → baseline is the autosave's older timestamp, so the save-time check fires |
| `autosaveWithBlankTimestampNeverMatchesTheServer` | Blank `serverModified` → blank baseline, which never matches, so the alert fires (the safe side) |
| `emptyAutosaveWithUnchangedTitleIsDiscarded` | Empty body and unchanged title → `nil`, the autosave is dropped |

#### `stashAfterSave` (3 tests)

`save()` can finish for a post the user has switched away from. It then cannot touch the editor's state, so it deletes that post's autosave stash if the stash holds what was just saved, and otherwise keeps it re-based on the saved version so a later save does not raise a false conflict.

| Test | What it checks |
|---|---|
| `stashMatchingTheSaveIsDeleted` | A stash with the saved title, content and footnotes → `nil` (delete it); no stash → `nil` |
| `stashWithLaterEditsIsKeptOnTheSavedVersion` | A stash whose content differs from what was saved is kept, with `serverModified` set to the saved post's |
| `stashDifferingOnlyInFootnotesIsKept` | A stash that matches in title and content but not footnotes is kept, so an edited note is not lost |

#### `adoptSavedSettings` (6 tests)

After a save the server's status, date and slug replace what was sent, unless the user changed that field while the save ran.

| Test | What it checks |
|---|---|
| `publishingShowsTheSlugWordPressAssigned` | A slug the server assigned on publish reaches both the inspector and the clean copy |
| `aSlugTypedDuringTheSaveIsKept` | A slug typed during the save stays in the inspector; the clean copy takes the server's |
| `theStatusAndDateWordPressStoredReplaceTheOnesSent` | A post sent as `publish` that WordPress stored as `future` with a date shows `future` and that date in the inspector and in the clean copy |
| `aStatusPickedDuringTheSaveIsKeptButTheBaselineMovesToWhatWasStored` | A status changed in the inspector during the save stays; the clean copy takes the stored status, so the change still counts as unsaved |
| `aDateChosenDuringTheSaveKeepsBothItAndTheStatus` | A date chosen during the save stays in the inspector with the status chosen alongside it; the clean copy keeps the stored status and no date |
| `publishingOverAFutureDateClearsTheDateOnceWordPressStoresNone` | Publishing a post that had a date, where WordPress stores none, clears the date in both copies |

#### Preview conflict check (1 test)

WordPress writes a preview of the author's own draft straight into the post, so Preview on a draft runs the same conflict check as Save first. Keep Local in the alert then continues the preview.

| Test | What it checks |
|---|---|
| `previewOverwritesOnlyADraft` | `previewOverwritesPost` is true for `draft` and false for `pending`, `publish`, `future` and `private`, which open the saved post without creating an autosave |

#### `PostStats` (3 tests)

| Test | What it checks |
|---|---|
| `readingTimeZeroWordsIsZero` | Zero-word post → `readingMinutes == 0` |
| `readingTimeShortTextIsOneMinute` | Word count ≤ 238 → `readingMinutes == 1` |
| `readingTimeRoundsUp` | Word count that doesn't divide evenly → reading time rounds up (e.g. 239 words → 2 min) |

#### Status helpers (9 tests)

| Test | What it checks |
|---|---|
| `publishButtonTitlePerStatus` | The button label names what the click does: a local draft reads `"Save to WordPress"`, a server draft `"Save Draft"`, a live post set back to Draft `"Switch to Draft"`, then `"Publish"`, `"Update"`, `"Schedule"`, `"Submit for Review"`, `"Publish Privately"` |
| `publishButtonIconPerStatus` | Drafts get the upload icon, a live post's Update gets `arrow.up.circle`, and only statuses that publish or queue the post get the paperplane, also when a live post is moved to Scheduled, Pending or Private |
| `toastMessagePerStatus` | Each status transition maps to the correct toast string; publishing an already published post says Updated |
| `statusChangeToFutureSetsDefaultDate` | Switching to `future` when no date exists → `publishDate` set to a non-nil default |
| `statusChangeToFuturePreservesExistingDate` | Switching to `future` when a date already exists → existing date preserved |
| `statusChangeToPrivateClearsScheduledDate` | Switching from `future` to `private` → `publishDate` cleared to `nil` |
| `statusChangeToPendingClearsScheduledDate` | Switching from `future` to `pending` → `publishDate` cleared to `nil` |
| `scheduledDateEarlierTodayHasPassed` | A `publishDate` hours in the past → `scheduledDateHasPassed` is true, so Schedule asks for confirmation before WordPress publishes immediately |
| `scheduledDateUnderAMinuteAwayHasPassed` | A `publishDate` 30s out → true; WordPress publishes anything under a minute away |
| `scheduledDateInTheFutureHasNotPassed` | A `publishDate` an hour out → false |
| `missingScheduledDateHasNotPassed` | No `publishDate` → false |
| `pastScheduledDateIsSentAsPublish` | `effectiveStatus` turns `future` with a past date into `publish`, so the toast and status picker report what WordPress actually did |
| `futureScheduledDateIsSentAsFuture` | `future` with a date an hour out stays `future` |
| `nonScheduledStatusIsSentUnchanged` | Any non-`future` status passes through untouched, even with a past `publishDate` |
| `publishingAScheduledPostSendsTheCurrentTime` | `payloadDate` sends the current time when a post whose server date is in the future is published; without it WordPress keeps the date and the post stays `future` (run-log issue 3) |
| `publishingAPastDatedPostSendsNoDate` | Publishing with a past or missing server date sends no date, so WordPress keeps its own |
| `draftOfAScheduledPostKeepsTheServerDate` | Only `publish` replaces a future server date; a draft keeps it |
| `chosenScheduleDateIsSent` | A `publishDate` chosen in the panel is sent as it is |
| `aChosenDateWinsOverTheServerDateWhenPublishing` | Publishing with a date chosen in the panel sends that date, not the current time, even when the server's date is in the future |
| `updatingAPublishedPostWhoseServerDateIsInTheFutureOnlyResetsItWhenPublishing` | With a future server date, `private` and `pending` send no date; only `publish` replaces it |

#### Pasted-image file extension (2 tests)

| Test | What it checks |
|---|---|
| `pastedImageFileExtensionFollowsTheBytesNotTheLabel` | JPEG, PNG, WebP, HEIC and GIF bytes pick their own extension whatever the label says; Word labels its JPEGs `image/png` and WordPress refuses a mismatched upload |
| `pastedImageFileExtensionFallsBackToItsType` | Unrecognised bytes fall back to the MIME type, then to `png` |

#### Settings from a WordPress post (5 tests)

| Test | What it checks |
|---|---|
| `settingsFromAPostCarryEveryField` | `PostSettings(post:)` maps status, categories, tags, featured image, slug, comment status, parent and the raw excerpt, and starts with no pending term names — Revert and load both go through it |
| `settingsFromAScheduledPostReadTheGMTDateAsUTC` | A `future` post's `date_gmt` without a zone suffix is read as UTC |
| `settingsFromAScheduledPostWithoutAGMTDateReadTheLocalDateAsUTC` | An empty `date_gmt` falls back to `date`, also read as UTC |
| `settingsFromAScheduledPostAcceptAZoneSuffix` | A `date_gmt` ending in `Z` gives the same instant |
| `plainExcerptStripsTagsAndOuterWhitespace` | `plainExcerpt` drops tags and surrounding whitespace, and leaves plain text alone |

#### Dropped-image upload feedback (11 tests)

Static message builders behind the Finder-drop progress pill and its summary toast. The pill and toast themselves are SwiftUI view state and are covered manually (§7.4).

| Test | What it checks |
|---|---|
| `uploadStatusTextForSingleFile` | A one-file drop reads `"Uploading image…"` — no "1 of 1" counter |
| `uploadStatusTextForMultipleFiles` | A multi-file drop counts up: `"Uploading image 2 of 3…"` |
| `uploadSuccessMessageForSingleFile` | One file → `"Image inserted"`, or `"Converted to JPEG · Image inserted"` when HEIC conversion ran |
| `uploadSuccessMessageForTwoFilesUsesThePluralForm` | Two files → `"2 images inserted"` (one summary toast, not one per file) |
| `uploadSuccessMessageForMultipleFiles` | Three files → `"3 images inserted"`; the conversion note is dropped for batches |
| `uploadSuccessMessageWithNothingInsertedFallsThroughToPlural` | `inserted: 0` → `"0 images inserted"`. Unreachable from `handleDroppedImages`; pinned deliberately so the branch can't drift into a crash or a singular string |
| `uploadFailureMessageForSingleFileKeepsUnderlyingError` | One failed file → `"Upload failed: <error>"` with the underlying error text intact |
| `uploadFailureMessageForMultipleFilesSummarizes` | Two of three failed → `"2 of 3 images failed to upload"` |
| `uploadNotInsertedMessageNamesTheMediaLibrary` | An upload that finished after the user left the post → `"Image uploaded to the Media Library but not inserted, because a different post is open"`, plural for a batch |
| `uploadFailureMessageWhenEveryFileInAMultiDropFails` | All three failed → `"3 of 3 images failed to upload"` |
| `uploadFailureMessageForPartialMultiDropOmitsTheErrorText` | Partial batch failure summarizes as a count and deliberately drops the per-file error text |

#### Outline keyboard moves (3 tests)

| Test | What it checks |
|---|---|
| `outlineMoveTargetMovesTheSelectedBlock` | With the Outline focused, ⌃⌘↓ moves the selected block past its neighbour; the last block cannot move down |
| `outlineMoveTargetMovesASelectedHeadingAlone` | ⌃⌘↑/↓ move a selected heading as one block, as the editor's own ⌃⌘↑/↓ do |
| `outlineMoveTargetIsNilWithoutFocusOrSelection` | Without focus, a selection or a snapshot, or at the first block, nothing moves (the keys go to the editor, or beep) |

#### Outline section moves (4 tests)

| Test | What it checks |
|---|---|
| `sectionMoveItemsAreEnabledForASelectedHeadingInAFocusedList` | Edit → Move → Section Up/Down (⇧⌃⌘↑/↓) are enabled for a selected heading in the focused Outline that can move both ways |
| `sectionMoveItemsAreDisabledInADirectionWithNowhereToGo` | As in the right-click menu, the first section's Up and the last section's Down are disabled |
| `sectionMoveItemsAreDisabledOtherwise` | Disabled with the editor focused, a paragraph selected, nothing selected, or no list yet |
| `outlineSectionMoveTargetMovesTheSelectedHeadingsSection` | ⇧⌃⌘↓/↑ send the heading's whole section to the nearest section boundary (an H2 may go above its H1); nil at the first section, without focus, or for a paragraph |

#### ⌃⌘O (5 tests)

| Test | What it checks |
|---|---|
| `controlCommandOOpensAClosedPane` | A closed pane opens |
| `controlCommandOClosesAFocusedPane` | Pressed in the focused list, it closes |
| `controlCommandOFocusesAnOpenListThatIsNotFocused` | An open list without focus takes it |
| `controlCommandOClosesAnOpenPaneWithNothingToFocus` | A loaded post with no headings closes the pane instead of leaving a focus request that would later take focus from the editor |
| `controlCommandOWaitsForAPostStillLoading` | While a post loads, the request waits for its rows |

#### Toolbar pane buttons (3 tests)

`paneButton(_:current:)`: what the Outline, Post Settings and Evaluate buttons do.

| Test | What it checks |
|---|---|
| `paneButtonOpensAClosedInspectorOnItsPane` | With the inspector closed, each button opens it on its own pane |
| `paneButtonSwitchesFromAnotherPane` | Post Settings from the Outline or Evaluate shows settings (it used to close the inspector); Outline from settings and Evaluate from the Outline switch too |
| `paneButtonClosesItsOwnPane` | A button pressed on its own pane closes the inspector |

### 21. App — `UpdateCheckerTests` (12 tests)

File: `Tests/QuillTests/UpdateCheckerTests.swift`

Tests the `isNewer(remote:local:)` semantic version comparison used by the update checker, and `normalizeVersion(_:)`, which strips the `v` prefix from a GitHub release tag before that comparison.

| Test | What it checks |
|---|---|
| `newerMajorVersion` | `2.0.0` > `1.0.0` → `true` |
| `newerMinorVersion` | `1.1.0` > `1.0.0` → `true` |
| `newerPatchVersion` | `1.0.1` > `1.0.0` → `true` |
| `sameVersionIsNotNewer` | `1.0.0` == `1.0.0` → `false` |
| `olderVersionIsNotNewer` | `1.0.0` < `2.0.0` → `false` |
| `differentSegmentCounts` | `1.0.1` > `1.0` → `true`; `1.0` < `1.0.1` → `false` |
| `largeVersionNumbers` | `10.20.30` > `10.20.29` → `true`; `10.20.30` == `10.20.30` → `false` |
| `stripsLeadingVFromTag` | `v2.0.0` → `2.0.0` |
| `leavesBareVersionUnchanged` | `2.0.0` → `2.0.0` |
| `stripsOnlyTheFirstCharacter` | `v1.11.0` → `1.11.0` |
| `normalizedTagIsNewerThanCurrentBuild` | normalized `v2.0.0` > `1.11.0` → `true` |
| `unnormalizedTagSilentlyFailsToCompare` | raw `v2.0.0` vs `1.11.0` → `false`, pinning the failure mode `normalizeVersion` exists to prevent |

### 22. API — `MimeTypeTests` (12 tests)

File: `Tests/QuillTests/MimeTypeTests.swift`

Tests the single shared `MimeType.forExtension`/`forFile` helper (backed by `UTType.preferredMIMEType`) that replaced three independently-drifted `mimeType(for:)` functions in `PostEditorView`, `MediaSidebarSection`, and `MediaPickerView`.

| Test | What it checks |
|---|---|
| `jpegExtension` | `jpg`/`jpeg` → `image/jpeg` |
| `pngExtension` | `png` → `image/png` |
| `gifExtension` | `gif` → `image/gif` |
| `webpExtension` | `webp` → `image/webp` |
| `pdfExtension` | `pdf` → `application/pdf` |
| `heicExtension` | `heic` → `image/heic` |
| `tiffExtension` | `tiff`/`tif` → `image/tiff` |
| `extensionIsCaseInsensitive` | `JPG`/`PNG` → same result as lowercase |
| `unknownExtensionFallsBackToOctetStream` | Unrecognized extension → `application/octet-stream` |
| `emptyExtensionFallsBackToOctetStream` | Empty string → `application/octet-stream` |
| `forFileUsesURLPathExtension` | `forFile(url:)` reads the extension from the URL's path |
| `forFileWithNoExtensionFallsBackToOctetStream` | File URL with no extension → `application/octet-stream` |

---

### 23. API — `ImageConversionTests` (17 tests)

File: `Tests/QuillTests/ImageConversionTests.swift`
Source: `Sources/QuillKit/API/ImageConversion.swift`

Tests `ImageConversion.prepareForUpload(_:)` and `Prepared.cleanup()`. WordPress 7.1 accepts HEIC over the REST API but cannot generate sub-sizes for it, so the attachment lands with no dimensions and no sizes; Quill converts HEIC/HEIF to JPEG locally before upload. Test images are written with ImageIO into a temp directory, so the suite exercises the real decode/re-encode path rather than a stub.

| Test | What it checks |
|---|---|
| `heicIsConvertedToJPEG` | A `.heic` input comes back as a JPEG (`public.jpeg` type) with `didConvert == true` |
| `heifExtensionIsConvertedToJPEG` | `.heif` is treated the same as `.heic` |
| `uppercaseHEICExtensionIsConverted` | `IMG_1234.HEIC` (the real camera-roll casing) still converts — extension match is case-insensitive |
| `convertedFilenameUsesJPGExtension` | Output filename swaps the extension to `.jpg` |
| `dotsInTheFilenameAreKeptAndOnlyTheExtensionIsReplaced` | `my.photo.v2.heic` → `my.photo.v2.jpg`; only the final extension is replaced |
| `conversionWritesToADifferentFileAndLeavesTheOriginalInPlace` | The source file is never mutated or moved |
| `conversionPreservesEXIFOrientation` | Orientation metadata survives the re-encode, so photos do not upload sideways |
| `conversionPreservesPixelDimensions` | Output pixel width/height match the input — guards against a silent downscale that an output-type-only assertion would miss |
| `twoFilesWithTheSameNameConvertToSeparateTempFiles` | Two different `photo.heic` files converted in one pass land in separate per-upload temp directories and do not clobber each other |
| `cleanupRemovesTheConvertedTempFile` | `cleanup()` deletes the converted file after upload |
| `cleanupRemovesTheWholeTempDirectoryNotJustTheFile` | `cleanup()` removes the per-upload UUID directory, leaving no empty dirs behind |
| `cleanupOnAPassedThroughFileDoesNotDeleteIt` | `cleanup()` is a no-op when nothing was converted — a user's own file on disk is never deleted |
| `jpegPassesThroughUntouched` | `.jpg` returns the original URL, `didConvert == false` |
| `pngPassesThroughUntouched` | `.png` passes through |
| `pdfPassesThroughUntouched` | `.pdf` passes through (media library uploads are not images only) |
| `unreadableHEICFallsBackToTheOriginalFile` | A file ImageIO cannot decode falls back to uploading the original — conversion never blocks an upload |
| `aFileWithNoExtensionPassesThroughWithoutCrashing` | Extensionless file passes through instead of trapping |

---

### 24. Editor — `BlockRiskAlarmTests` (15 tests)

File: `Tests/QuillTests/BlockRiskAlarmTests.swift`

Covers the banner Quill shows when its tripwire finds that content went missing between the post it loaded and the document it holds, plus the rule that decides whether the banner should still be on screen at all.

| Test | What it checks |
|---|---|
| `singleBlockUsesSingularWording` | One missing block → singular copy |
| `multipleBlocksUsePluralWording` | Two or more → plural copy |
| `bodyNamesEveryAffectedBlock` | Every affected block is named in the body, not just the first |
| `bodyExplainsItIsNotTheAuthorsFault` | The copy says this is Quill's limitation, not something the user did |
| `acknowledgedStageUnblocksSavingAndChangesCopy` | Acknowledging changes the wording and lets the save through |
| `savedStageIsPastTenseAndPointsAtRevisions` | After saving, the banner is past tense and points at WordPress revisions as the way back |
| `savedStagePluralisesCorrectly` | Plural wording holds in the saved stage too |
| `noStringContainsAnEmDash` | House-style guard across every string in every stage |
| `displayNamesAreHumanReadable` | Block names are shown as a person would say them (Synced Pattern, Page Break, Read More, Custom HTML), and a namespaced third-party block degrades sensibly |
| `onlyTheUnacknowledgedStageBlocksSaving` | Only the first stage blocks saving |
| `acknowledgingKeepsTheBlockNames` | Acknowledging does not lose the list |
| `anEmptyReportClearsTheAlarm` | An empty at-risk list clears the banner — this is how a post repaired in code view stops blocking saves without reopening it |
| `repeatingTheSameReportKeepsAnAcknowledgedStage` | The same list reported again keeps an `.acknowledged` or `.saved` stage rather than re-raising the banner the user already dismissed |
| `aDifferentReportRaisesTheAlarmAgain` | A different list raises the banner afresh, unacknowledged |
| `aFirstReportRaisesTheAlarm` | The first report on a clean state raises it |

---

### 24a. Editor — `TitleTextFieldTests` (3 tests)

File: `Tests/QuillTests/TitleTextFieldTests.swift`

| Test | What it checks |
|---|---|
| `pastedLinesBecomeOneLine` | Pasted lines join with one space (regression row 339) |
| `spacesAroundBreaksAndBlankEdgesGo` | Blank lines and the spaces around each break are dropped |
| `otherLineSeparatorsCountToo` | U+2028 and U+2029 count as breaks |

---

### 24b. Editor — `TitleTextFieldCoordinatorTests` (3 tests)

File: `Tests/QuillTests/TitleTextFieldTests.swift` (second suite in the file). Drives `TitleTextField.Coordinator`'s `textView(_:shouldChangeTextIn:replacementString:)`, the delegate check that applies `singleLine`, through a real `RestrictedTextView`.

| Test | What it checks |
|---|---|
| `textWithLineBreaksGoesInAsOneLineAtTheSelection` | Text with breaks inserted at the caret lands joined, in the field and the binding, with the caret after it |
| `aPasteReplacingASelectionIsJoinedToo` | A paste from a pasteboard over a selection replaces it with the joined line |
| `textWithoutLineBreaksIsLeftToTheTextView` | Text with no break, and a deletion, are allowed through unchanged |

---

### 25. Editor — `EditorPushDecisionTests` (16 tests)

File: `Tests/QuillTests/EditorCoordinatorTests.swift` (second suite in the file). The same struct also holds the `changeBaselineJS` and `BaselinePushState` tests, the spell-check main-actor test and the `PastedImage` tests.

`EditorPushState` decides whether a `setContent` into the web view is worth making. Pushing needlessly resets the caret; not pushing when the content genuinely differs loads the wrong post. The dedupe key is the HTML **and** the footnotes together, because footnote bodies live in post meta rather than in the content.

| Test | What it checks |
|---|---|
| `identical content and footnotes is skipped` | Same pair → no push |
| `a footnote-only difference still pushes` | Same body, different notes → push |
| `nil and empty footnotes are the same absence` | `nil` and `""` are not treated as a change |
| `a content difference pushes whatever the footnotes say` | Body differs → push regardless of notes |
| `recording the HTML alone leaves the recorded footnotes intact` | `contentChanged` only knows the HTML; if it reset the notes half, the next update would re-push identical content and wipe the caret |
| `recording the footnotes alone leaves the recorded HTML intact` | The mirror image, for `footnotesChanged` |
| `switching between two posts with the same body still pushes each time` | A → B → A, where the two posts differ only in their notes, pushes all three times |
| `an empty post is skipped on a fresh state and pushed after any load` | A fresh state matches an editor that has loaded nothing, so an empty post is legitimately skipped once — but only the first time |
| `changeBaselineJSEscapesQuotesAndNewlines` | `changeBaselineJS` JSON-encodes the HTML into `window.setChangeBaseline?.(…)` |
| `changeBaselineJSPassesFootnotesThrough` | Both arguments decode back to what was passed |
| `firstEmptyBaselineIsSent` | `BaselinePushState`, unlike `EditorPushState`, counts nothing as sent until something is, so a new empty local draft still gets its `""` baseline and its first paragraph a bar |
| `misspelledWordsReturnsOnMainActorWithoutTrapping` | NSSpellChecker's callback, which arrives on its own queue, reaches a main-actor completion without Swift's isolation check trapping the process (the Check Spelling crash) |
| `pastedImageDecodesDataURL` | A base64 image data URL from the editor decodes to its bytes, MIME type and token |
| `pastedImageWithoutToken` | A screenshot paste has no token, so it is inserted at the cursor |
| `pastedImageRefusesOtherURLs` | A non-image, non-base64 or non-data URL is refused |
| `pastedImageForgetScript` | Every token Swift is done with becomes one `window.forgetPastedImage` call, JSON-encoded (a quote in a token stays escaped), and an empty list makes no call at all, so a pasted image whose upload ended, failed or was rejected can be sent again when pasted again |

---

### 26. AI — `AIOutputFixtureTests` (2 tests)

File: `Tests/QuillTests/AIOutputFixtureTests.swift`

The Swift half of the AI output validity suite: keeps each `Scripts/fixtures/ai/` sample's `.html` equal to what `parseGenerateResponse`/`cleanOperationResult` make of its `.raw.txt`, so the JS suite is checking what the app would really hand the editor rather than a hand-written approximation.

---

### 31. Editor — `GalleryEditTests` (33 tests)

File: `Tests/QuillTests/PostEditorHelpersTests.swift` (its own suite). The Swift half of editing a gallery: decoding what `window.editGallery` posts, and building what `window.insertGallery` receives. Spec: `docs/superpowers/specs/2026-09-11-gallery-editing-design.md`.

| Test | What it checks |
|---|---|
| `galleryEditDecodesTheEditBody` | Images decode in order, a null or missing key becomes nil/empty, sizes that differ give `initialSizeSlug == "mixed"` |
| `galleryEditDecodesDefaultColumnsAsNil` | A `columns-default` gallery (`columns: null`) still decodes, so it opens in edit mode |
| `galleryPayloadKeepsDefaultColumnsWhenUntouched` | Columns the user never changed go back as `null`, keeping core's default layout |
| `galleryEditIsNilForAnInsertBody` | The toolbar's `{}` body opens the sheet in insert mode |
| `galleryEditSharedSizeIsTheInitialSize` | One shared size starts the Size menu there |
| `galleryEditShowsKeepLinksForAttachmentGalleries` | `attachment` shows Keep Current Links; `media` with every image linked to its own file does not |
| `galleryEditShowsKeepLinksForACustomLinkInAnUnlinkedGallery` | A custom link inside a `none` gallery shows it; an unlinked gallery does not |
| `galleryEditShowsKeepLinksForAFullImageGalleryWithOtherLinks` | A `media` gallery whose images all link to their own file does not show it; one with a custom link or an unlinked image does |
| `galleryPayloadKeepsUntouchedKeys` | `blockAttrs`, `extraClasses`, `extraAttrs`, `captionHTML` go back unchanged, plus `replace: true` |
| `galleryPayloadDropsCaptionHTMLWhenCaptionChanged` | A changed caption is sent as plain text only |
| `galleryPayloadMixedKeepsEachSize` | Mixed keeps each image's size and URL; a new image gets Large; no gallery `sizeSlug` is sent |
| `customHTMLRequestReadsAnInsertBody` | The insert menu's `{}` body opens the Custom HTML sheet in insert mode |
| `customHTMLRequestReadsAnEditBody` | `{ html }` opens it in edit mode with that HTML |
| `customHTMLRequestRejectsAMalformedBody` | A non-dictionary body, or an `html` that is not a string, opens no sheet |
| `customHTMLPartsSplitGutenbergsMarkedStyleAndScript` | Gutenberg's `<style data-wp-block-html="css">` and `<script data-wp-block-html="js">` come out into their tabs and join back to the same bytes |
| `customHTMLPartsLeaveUnmarkedContentAsHTMLByteForByte` | An unmarked `<style>`/`<script>` stays in the HTML tab, whitespace and all |
| `customHTMLPartsLeaveACommentedOutMarkerAlone` | A marked script inside an HTML comment stays in the HTML tab; extracting it would make commented-out code live on save |
| `customHTMLPartsOnlyReadMarkersWhereGutenbergWritesThem` | A marker after the HTML is not split out; Gutenberg always writes style, then script, then HTML |
| `customHTMLPartsJoinInGutenbergsOrder` | CSS, then JavaScript, then HTML, a blank line apart; empty parts are left out |
| `customHTMLPartsReportWhetherTheyHoldCode` | `hasCode` keeps the tabs on for a block that already has CSS or JS; whitespace-only parts count as empty |
| `customHTMLPartsReadAMarkedScriptWithoutAStyle` | A block with only Gutenberg's marked `<script>` splits into JS and HTML with empty CSS |
| `customHTMLScriptCarriesSpecialCharactersIntact` | The `insertCustomHTML(…)` call Swift evaluates decodes back to the same HTML, with quotes, a backslash, `</script>`, an emoji and U+2028 |
| `galleryPayloadPickedSizeAppliesToEveryImage` | Picking a size resizes an existing image through its `WPMedia` |
| `galleryPayloadKeepLinksLinksNewImagesByGalleryLinkTo` | Keep Current Links keeps existing `href`s, links a new image to its attachment page with `linkDestination: attachment` in core's key order, sends the gallery's own `linkTo` and `keepLinks: true` |
| `galleryPayloadUnchangedSizeKeepsEachImagesOwnURL` | With the Size menu left where it started (`initialSizeSlug`), an existing image keeps its own `src`, including a `-e…` edited-copy URL, while a new image gets the gallery size |
| `galleryPayloadUnchangedSharedSizeGivesNewImagesThatSize` | A gallery that shares one non-default size (Thumbnail) keeps its images' URLs, and a new image is added at that size |
| `galleryPayloadKeepLinksLinksNewImagesToTheFileInAFullImageGallery` | Keep Current Links in a `media` gallery keeps existing `href`s, links a new image to its file with no invented `blockAttrs`, and sends `linkTo: media` |
| `galleryPayloadKeepLinksLeavesNewImagesUnlinkedInAnUnlinkedGallery` | Keep Current Links in a `none` gallery keeps an existing custom `href`, leaves a new image with `href: null` and sends `linkTo: none` |
| `galleryPayloadFollowsTheSheetOrder` | Images come out in the order the sheet shows them, ids and URLs together, not in the order they were in the block |
| `galleryPayloadFullImageReplacesLinks` | Full Image links every image to its full-size file (`fullUrl` for an image with no `WPMedia`), `keepLinks: false` |
| `galleryPayloadNoneUnlinksEveryImage` | None sends `href: null` for every image |
| `galleryPayloadImageWithoutMediaKeepsItsURL` | An image the library did not return keeps its URL and size, and sends no id |
| `galleryPayloadInsertKeepsTheInsertShape` | With no edit, the payload is exactly the insert keys it always was |

### 32. App — `SiteSwitchTests` (4 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `anotherSiteFlushesTheOpenPostThenClearsTheOldSitesState` | The open post's persist hook runs while the old credentials and the open post are still set; afterwards selection, posts, pages, media and the selected media are empty |
| `theFirstSiteConnectsWithoutFlushingAnything` | With no site connected yet, `connect` runs no flush and keeps the open local draft |
| `theSameSiteWithNewCredentialsKeepsTheOpenPost` | A new password for the same site (trailing slash aside) runs no flush and keeps the selection |
| `connectingForgetsWhetherTheAccountCanPostUnfilteredHTML` | Another account on the same site may not have `unfiltered_html`, so every connection asks again |

### 33. App — `MediaUpdateTests` (4 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `theItemIsFoundByIDWhereverItNowSits` | After an item before it was removed, the saved item is still updated in the list and as the selection |
| `anItemNoLongerListedIsNotAddedBack` | A save for an item that left the list changes neither the list nor another item's selection |
| `aSaveThatReturnsAfterASiteSwitchLeavesTheNewSiteAlone` | An alt-text save from the old site that returns after a switch changes neither the new site's list nor its selection, even when the IDs match |
| `aLateTitleSaveKeepsANewerAltText` | A Title save applied after a newer Alt Text save changes only the title, so the newer alt text stays |

### 34. API — `SiteDiscoveryTests` (40 tests)

File: `Tests/QuillTests/SiteDiscoveryTests.swift`, with its own `DiscoveryMockURLProtocol`. Spec: `docs/superpowers/specs/2026-10-02-first-run-onboarding-design.md`.

| Test | What it checks |
|---|---|
| `loadIconDataReturnsTheBytes` | A 200 response's body comes back as the icon's bytes |
| `loadIconDataSendsNoCredentials` | The icon request carries no `Authorization` header, so a CDN never sees the site's credentials |
| `loadIconDataIsNilForAMissingIcon` | A 404 gives nil |
| `loadIconDataRefusesPlainHTTPExceptOnALocalHost` | A site-supplied icon URL on plain http loads only from a loopback host, so a site can't point Quill at the local network |
| `loadIconDataRefusesAnOversizedIcon` | A body over 2 MB gives nil, so it never reaches `site_profiles.json` |
| `normalizeAddsHTTPSToBareHost` | `lanternandink.com` becomes `https://lanternandink.com` |
| `normalizeTrimsLowercasesAndDropsTrailingSlash` | Whitespace, host case and a trailing slash are cleaned up |
| `normalizeKeepsSubdirectory` | A WordPress install under `/blog` keeps its path |
| `normalizeStripsWPAdmin` | A pasted `/wp-admin/` URL becomes the site address |
| `normalizeStripsWPLoginAndQuery` | A pasted `wp-login.php?redirect_to=…` URL becomes the site address, subdirectory kept |
| `normalizeAddsHTTPSWhenQueryHoldsAURL` | A bare login URL whose query holds `https://…` still gets `https://` added and is cut back to the site |
| `normalizeAllowsHTTPOnLocalhost` | `http://localhost:8080` is accepted |
| `normalizeAllowsHTTPOnIPv6Loopback` | `http://[::1]:8080` is accepted |
| `normalizeRefusesHTTPElsewhere` | `http://example.com` throws `insecure` |
| `normalizeRefusesEmptyInput` | An empty field throws `invalidAddress` |
| `normalizeRefusesGarbage` | `not a site` throws `invalidAddress` |
| `normalizeDropsCredentialsAndFragment` | `user:secret@` and `#top` are removed from a pasted address |
| `normalizeRefusesANonWebScheme` | `ftp://example.com` throws `invalidAddress` |
| `profileURLFollowsAuthorizationURLAdminPath` | The profile link uses the admin path WordPress reported, so a subdirectory install works |
| `profileURLFallsBackToSiteAdmin` | With no authorization URL, the link is `{site}/wp-admin/profile.php#application-passwords-section` |
| `discoverMapsEveryField` | Name, icon, authorization URL and install URL (`url`) come from the REST index |
| `discoverRequestsRESTIndex` | The request goes to `{site}/wp-json/` |
| `discoverTreatsEmptyAuthenticationArrayAsNoApproval` | WordPress's `"authentication": []` gives no authorization URL |
| `discoverDropsInsecureAuthorizationURL` | An `http://` approval page on a non-local host is dropped, so the user goes to manual entry instead of logging in over plain HTTP |
| `discoverDropsInsecureInstallURL` | An `http://` install URL on a non-local host (often a proxy's internal address) is dropped |
| `discoverTreatsEmptyStringsAsNil` | `"name": ""` and `"site_icon_url": ""` become nil |
| `discoverRejectsHTML` | An HTML body throws `notWordPress` |
| `discoverRejectsErrorStatus` | 404, 401 and 403 throw `notWordPress` |
| `discoverRejectsJSONWithoutNamespaces` | JSON without `namespaces` throws `notWordPress` |
| `discoverReportsTransportFailureAsUnreachable` | A transport error throws `unreachable(host:)` |
| `discoverKeepsRedirectedAddress` | A redirect to `www.` gives the final address as the site URL |
| `discoverKeepsTheSubdirectoryOfARedirectedIndex` | An index answered at `/blog/wp-json/` gives `https://example.com/blog` |
| `discoverKeepsTheTypedAddressWhenTheIndexRedirectsOffSite` | Parameterized over four redirects: a downgrade to `http`, another host, another port, and `http` on a `.local` host. Each leaves the typed address alone; only an HTTPS (or local http) address on the same port, on the typed host or its `www`/bare twin, is adopted |
| `discoverDecodesEntitiesInTheSiteName` | `Chris&#039;s Blog &amp; Notes` is shown as `Chris's Blog & Notes` |
| `discoverKeepsTheTypedAddressWhenTheIndexMovedOffWPJSON` | An index answered at `/?rest_route=/` leaves the typed address alone |
| `discoverAdoptsWWWHomeForBareAddress` | A bare address whose `home` is the `www` form saves the `www` form, so per-site local data (autosaves, taxonomy cache) matches a connection made with `www` |
| `discoverAdoptsBareHomeForWWWAddress` | The reverse: a `www` address whose `home` is the bare form saves the bare form |
| `discoverKeepsAddressWhenHomeDiffersBeyondWWW` | A `home` on another subdomain, another path, `http`, another domain, or another port leaves the typed address alone, so a staging copy or a proxy's internal address never redirects Quill's API calls |
| `discoverSendsNoAuthorizationHeader` | Discovery is unauthenticated |
| `discoverAsksForJSONSoWordPressHidesPHPWarnings` | The request sends `Accept: application/json`, so WordPress hides PHP warnings that would otherwise come ahead of the JSON (QA #151, same as `WordPressClient`) |

### 35. Auth — `AppAuthorizationTests` (10 tests)

File: `Tests/QuillTests/AppAuthorizationTests.swift`

| Test | What it checks |
|---|---|
| `nonceIs64LowercaseHexCharacters` | 32 random bytes, hex-encoded |
| `noncesDiffer` | Two nonces are not equal |
| `approvalURLCarriesEveryParameter` | `app_name` ("Quill on <device> (<date and time to the second>)"), `app_id`, `success_url` and `reject_url` decode to the expected values |
| `approvalURLEncodesReservedCharactersInValues` | `:`, `/`, `?` and `=` in the callback URL are percent-encoded, so they can't leak into WordPress's query |
| `approvalURLEncodesNonASCIIDeviceName` | An accented name with a curly apostrophe survives the round trip as the `app_name` prefix |
| `approvalURLNamesEachAttemptUniquelyForWordPress` | Two attempts a second apart get different `app_name`s, because WordPress rejects a duplicate application-password name and a retry after a failed check would otherwise dead-end |
| `approvedCallbackDecodesPlusAsSpace` | `user_login=John+Doe` gives `John Doe` (PHP `urlencode`) |
| `approvedCallbackKeepsEncodedPlus` | `user_login=a%2Bb` gives `a+b` |
| `declinedCallbackIsRejected` | `success=false` with the right nonce gives `.rejected` |
| `unmatchedCallbackIsIgnored` | Wrong or missing nonce, missing password, empty username, wrong scheme and wrong host each give `.ignored` |

### 36. Auth — `ConnectSiteTests` (2 tests)

File: `Tests/QuillTests/ConnectSiteTests.swift`, with its own `ConnectSiteMockURLProtocol` and a recording `save` closure, so it never touches the real credentials file.

| Test | What it checks |
|---|---|
| `savesCredentialsAfterASuccessfulCheck` | One request to `/wp-json/wp/v2/posts`, then the same credentials are saved |
| `savesNothingWhenTheCheckFails` | A 401 throws and nothing is saved |

### 37. Onboarding — `OnboardingModelTests` (29 tests)

File: `Tests/QuillTests/OnboardingModelTests.swift`. Every effect goes through recording fake `Dependencies`, so the suite makes no requests and writes nothing. It uses a real `AppState()` and sets `aiSettings` explicitly after creating it.

| Test | What it checks |
|---|---|
| `continueOpensApproval` | Continue goes to `.waiting` and opens one approval URL whose `success_url` carries the nonce |
| `continueWithoutAuthorizationGoesManual` | A site with no approval URL goes to `.manual(automatic: true)` and opens nothing |
| `continueShowsDiscoveryError` | `.notWordPress` stays on Welcome with the not-WordPress copy |
| `continueIgnoredWhenNotWelcome` | A second Continue while waiting runs no second discovery and opens no second browser |
| `continueIgnoredWhileBusy` | Two overlapping Continues run one discovery |
| `declineReturnsToWelcome` | `success=false` returns to Welcome with the declined notice, not a field error |
| `continueClearsNotice` | Continue clears a notice left by an earlier decline |
| `staleNonceIgnored` | After Cancel, an approval for the old nonce changes nothing and saves nothing |
| `approvalWithoutKeyGoesToAISetup` | Approval verifies the callback's credentials, connects `AppState` and shows the AI step with the site name |
| `approvalWithKeySkipsAI` | With an API key already saved, approval goes straight to `.finished` |
| `approvalCheckFails` | A failed check returns to Welcome with a notice carrying the error and leaves `AppState` without credentials |
| `replayedCallbackIgnored` | The same approval URL a second time does not verify again |
| `manualConnectGoesToAISetupWithoutName` | Manual entry without discovery connects and shows the AI step with no name |
| `profileURLFromDiscovery` | In the automatic manual state, the profile URL is built from the discovered (redirected) site |
| `profileURLUsesInstallAddress` | With no approval URL, the profile URL uses WordPress's own install address, so a bare domain that serves the REST API without redirecting to `www` still reaches the profile after login |
| `skipSavesNothing` | Skip goes to `.finished` without saving AI settings |
| `saveRejectedKey` | `invalidKey` stays on the AI step with "Anthropic didn't accept this key." and saves nothing |
| `saveUnreachable` | A network error stays on the AI step with the "Couldn't reach Anthropic…" copy |
| `saveGoodKey` | A good key is checked, saved, and turns on `AppState.aiEnabled` |
| `thePanelStaysUpThroughAISetupAfterTheSiteConnects` | `showsPanel` stays true on the AI step although `AppState` now has credentials, and turns false on Skip |
| `thePanelIsHiddenWhenASiteIsAlreadyConnected` | A connected `AppState` hides the panel |
| `theKeyIsTrimmedBeforeItIsCheckedAndSaved` | Whitespace around a pasted key is removed before the check, the save and `AppState.aiSettings` |
| `manualConnectAfterDiscoveryUsesTheDiscoveredAddressAndName` | Manual entry after discovery verifies the discovered (`www`) address and shows the AI step with the site name |
| `manualConnectWithAnEditedAddressIgnoresTheEarlierDiscovery` | Once the address field changes, the typed address is verified, no name is shown, and the profile link follows the new address |
| `aFailedManualConnectStaysOnTheFormWithTheReason` | A failed check stays on the manual form with the error, not busy, and leaves `AppState` without credentials |
| `aManualConnectThatCannotReachTheSiteSaysWhatTheWelcomePanelSays` | A transport failure on the manual form (a TLS error from an HTTP-only host) shows the Welcome panel's "Couldn't reach ‹host›" message, not the system text |
| `aManualConnectToAnUnusableAddressChecksNothing` | An `http://` address shows the HTTPS error without a check; an invalid address has no profile link and opens nothing |
| `theSiteIconShowsWhileWaiting` | The discovered icon is shown on the waiting screen |
| `anIconThatArrivesAfterCancellingIsDropped` | An icon that loads after Cancel is not shown |

### 38. Editor — `EditorCoordinatorBridgeTests` (24 tests)

File: `Tests/QuillTests/EditorCoordinatorTests.swift`. A `WKWebView` subclass records each script and answers it from canned replies (or holds a `setContent` reply back), and a `WKScriptMessage` subclass delivers `contentChanged`/`footnotesChanged`, so no page loads.

| Test | What it checks |
|---|---|
| `flushHandsTheUnpostedTypingToSwiftAndRecordsIt` | The `flushContent` snapshot reaches `onContentChange` and `onFootnotesChange`, and is recorded, so pushing the same content back is not re-sent to the editor |
| `flushWithNothingPendingChangesNothing` | A `null` reply calls neither handler |
| `flushBeforeTheEditorIsReadyAsksNothing` | Before `editorReady`, no script is run |
| `aContentMessageAlreadyReceivedLandsBeforeTheFlush` | A `contentChanged` received before the flush is delivered first, so the older copy cannot overwrite the flushed one |
| `messagesFromTheReplacedDocumentAreDroppedUntilSetContentAnswers` | `contentChanged` and `footnotesChanged` arriving while a `setContent` is unanswered are dropped; once it answers, messages flow again |
| `insertImagePassesTheMediaWidthForAnInlineImage` | `insertImage` hands the editor the media's width (or `null`), which an inline image in a table cell is capped by (run-log issue 10) |
| `insertImagePassesTheLibraryCaptionWhenThereIsOne` | A caption is passed as a fifth, JSON-escaped argument; an empty one is left off, so the call is unchanged |
| `aSyncedPatternRequestAnswersEachRefWithItsOwnGeneration` | `requestSyncedPatterns` with refs `[1, 2]` and generation 4 calls `onRequestSyncedPatterns` once with `[1, 2]` and runs two `setSyncedPattern(4, ref, …)` scripts, one loaded (with the title) and one `notFound` |
| `aRefTheHandlerLeftOutIsAnsweredAsFailed` | A ref missing from the handler's answer still gets a `setSyncedPattern` script, as `failed`, so its card never stays loading |
| `aSyncedPatternRequestWithoutAHandlerSendsNothing` | With no `onRequestSyncedPatterns`, no script is run |
| `aMalformedSyncedPatternRequestIsIgnored` | A body missing `refs` or `generation`, with a string ref, or that is not a dictionary asks the handler nothing and runs no script |
| `openingASyncedPatternHandsTheRefToTheHandler` | `openSyncedPattern` passes `onOpenSyncedPattern` the ref only when it is an `Int`; a string ref or an empty body is dropped |
| `setContentCarriesTheSyncFlagOnlyForTheNextPush` | With `syncAfterNextSetContent` set, the next `setContent` is pushed with its sync flag true and a `syncContentToSwift` call follows once; the push after it carries the flag false, so a flag set for one load never leaks into the next |
| `aRepeatedBaselineOrDirtyFlagIsSentOnce` | `setChangeBaseline` and `setBodyDirty` are deduped on the last value sent |
| `newContentResendsAnUnchangedBaseline` | A content push resends the baseline even when it is unchanged (Revert), because `window.setContent` drops the editor's copy |
| `theBaselineWaitsForReadyAndFollowsTheContent` | Before `editorReady` nothing is sent; on ready the scripts run as content, then baseline, then dirty flag |
| `outlineChangedMessageReachesTheCallback` | An `outlineChanged` body reaches `onOutlineChanged` as an `OutlineSnapshot` with its `rev`, rows and `moved` |
| `malformedOutlineMessageIsIgnored` | A body with a string `rev`, or one that is not a dictionary, calls nothing |
| `outlineCurrentMessageReachesTheCallback` | `outlineCurrent` passes an `Int` (including `-1`) to `onOutlineCurrent`; a string is dropped |
| `historyChangedMessageReachesTheCallback` | `historyChanged` passes `undo` and `redo` to `onHistoryChanged` (the Outline list's Edit → Undo / Redo); a body without two `Bool`s is dropped |
| `codeViewMessageReachesTheCallback` | `codeViewChanged` passes a `Bool` to `onCodeViewChanged` (the View menu's Show/Hide Code View title); a string is dropped |
| `editorReadyReopensTheOutlineFeedAfterTheContent` | With the pane open, `editorReady` sends `window.setOutlineActive?(true)` after the pending `setContent`, so a reloaded editor posts the post's snapshot, not the empty page's |
| `editorReadySendsNoOutlineCallWhileThePaneIsClosed` | With the pane closed, no outline call is made (keeps the ready order test unchanged) |
| `outlineScriptOpensOrClosesTheFeed` | `outlineActiveScript` passes `true` or `false` |

### 39. API — `NetworkFailureTests` (8 tests)

File: `Tests/QuillTests/NetworkFailureTests.swift`

| Test | What it checks |
|---|---|
| `connectivityCodesAreConnectivityFailures` | Each of `.notConnectedToInternet`, `.networkConnectionLost`, `.cannotConnectToHost`, `.cannotFindHost`, `.timedOut`, `.dnsLookupFailed` is a connectivity failure |
| `otherURLErrorCodesAreNot` | `.badURL` and `.secureConnectionFailed` are not |
| `englishOfflineTextWithoutAURLErrorIsNot` | A non-`URLError` whose description says "offline" or "not found" is not, so the check never reads description text |
| `urlErrorBridgedThroughNSErrorIsRecognised` | An `NSError` in `NSURLErrorDomain` is recognised the same as a `URLError` |
| `apiErrorShowsFriendlyMessageForConnectivityFailure` | `APIError.networkError(URLError(.cannotFindHost))` reads "Couldn't reach your site…" |
| `apiErrorSaysOfflineWhenTheMacHasNoConnection` | `APIError.networkError(URLError(.notConnectedToInternet))` reads "You're offline. Connect to the internet and try again.", not the site message that tells the user to check the URL |
| `apiErrorPassesThroughOtherNetworkErrors` | Any other error's own message is shown unchanged |
| `anthropicErrorShowsFriendlyMessageForConnectivityFailure` | `AnthropicError.networkError(URLError(.notConnectedToInternet))` reads "Couldn't reach the Claude API…" |

### 40. Errors — `ErrorMessageTests` (19 tests)

File: `Tests/QuillTests/ErrorMessageTests.swift`

| Test | What it checks |
|---|---|
| `settingsFixableErrors` | 400 with no WordPress message, 401, 403, a host that can't be found or times out, an invalid URL, a web page instead of data, and no site connected are fixed in Settings — each of these messages points at the password or the URL |
| `errorsSettingsCannotFix` | 404, 500, no internet connection, a bad server response and a decoding error are not, so the sidebar offers only Retry |
| `aRejectedRequestQuotesWordPresssOwnMessageAndDoesNotPointAtSettings` | A 400 whose body is a WordPress error reads "WordPress didn't accept the request: …" with WordPress's message, and does not offer Settings |
| `aRejectedRequestStripsMarkupAndShortensALongMessage` | WordPress's 400 message has its tags removed and entities decoded (`<strong>Error:</strong> Tom &amp; Jerry` reads "Error: Tom & Jerry"); a 300-character message is cut to 200 characters and ends in "…" |
| `aRejectedRequestWithoutAMessageKeepsTheGenericText` | A 400 with an HTML body or an empty message keeps the generic text |
| `onlyTermExistsCarriesAnExistingTermID` | `existingTermID` is set only for `term_exists` with a `data.term_id` |
| `loadFailureCarriesTheMessageAndTheSettingsFlag` | `LoadFailure` keeps the error's message and `APIError.isFixedInSettings` |
| `loadFailureFromANonAPIErrorDoesNotPointAtSettings` | A `URLError` never offers Settings |
| `anthropicRateLimitSaysToWait` | HTTP 429 reads "You've hit Anthropic's rate limit…" |
| `anthropicOverloadAndServerErrorsSayTryAgainLater` | 529 and 500 read "The Claude API is busy or having problems…" |
| `anthropicRejectedRequestQuotesAnthropicsOwnMessage` | A 400 with Anthropic's JSON error quotes its `error.message` |
| `anthropicErrorWithoutAReadableBodyNamesTheStatus` | A non-JSON body, JSON without `error.message`, or an empty message falls back to the status code, never the raw body |
| `anthropicServerErrorIgnoresTheBodyMessage` | A 5xx with a readable `error.message` still reads "busy or having problems"; 499 quotes the message |
| `anthropicUnauthorizedReadsLikeAnInvalidKey` | 401 from `complete` reads the same as `invalidKey` |
| `aiFailureShowsAnthropicsReason` | An AI rewrite failure shows `AnthropicError`'s own message |
| `aiFailureFromAnythingElseIsGeneric` | Any other error shows "Claude couldn't finish that rewrite. Try again." |
| `aRetryClearsItsOwnBannerError` | An operation that runs again clears the banner it set, so a successful retry leaves no stale error |
| `anotherOperationLeavesTheBannerAlone` | A different operation leaves the banner in place |
| `errorToastsStayLongerThanSuccessToasts` | Error toasts stay 6 seconds; success and info toasts 2 |

### 41. View-model — `AppStateStatusFilterTests` (16 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `filterDefaultsToAll` | A fresh section filters nothing |
| `draftFilterShowsOnlyDrafts` | `.draft` keeps only `draft` posts, in server order |
| `filterCombinesWithSearch` | Status filter and title search both apply |
| `postsAndPagesKeepSeparateFilters` | A Posts filter does not carry into Pages, and is still set on return |
| `localDraftsAndMediaIgnoreTheFilter` | Local Drafts read `.all` and setting a filter there does nothing |
| `pendingAndPrivateAreOfferedOnlyWhenPresent` | `availableStatusFilters` adds Pending/Private only when the section has some |
| `filterFallsBackToAllWhenItsStatusIsGone` | A Pending filter reads back as All once no pending post is left, and as Pending again once one returns |
| `publishedDraftAndScheduledAreOfferedEvenWhenEmpty` | An empty section still offers All, Published, Draft and Scheduled |
| `pagesFilterTheirOwnList` | A Pages filter and its counts read `pages`, not `posts` |
| `mediaIgnoresTheFilter` | Media reads `.all`, a filter set there does nothing, and counts are zero |
| `listErrorIsHiddenOnlyForLocalDrafts` | `sectionListError` is the list error on Posts, Pages and Media, and `nil` on Local Drafts |
| `countsCoverTheWholeSectionAndIgnoreSearch` | `statusCount` counts the loaded section, not the searched list |
| `scheduledListsSoonestFirst` | `.future` sorts by date ascending |
| `scheduledSortsByUTCWhenLocalTimesOverlap` | `.future` sorts by `date_gmt`, so the hour repeated when clocks go back keeps publication order |
| `otherFiltersKeepServerOrder` | Every other filter keeps WordPress's order |
| `titlesMatchTheRowStatusWords` | Menu titles are "All Posts"/"All Pages" and the row status words, Pending and Private included |

### 42. Settings — `FeaturedImageSectionTests` (3 tests)

File: `Tests/QuillTests/FeaturedImageSectionTests.swift`

| Test | What it checks |
|---|---|
| `droppedImageIsCopiedAloneIntoAFreshTempFolder` | The copy keeps the dropped file's name (`photo.png`, not the type-named `PNG image.png` that `loadFileRepresentation` produces), its bytes and extension, and sits alone in a new folder directly under the temp directory, so `uploadFeaturedImage` deleting that folder removes nothing else; the original is untouched |
| `twoDropsOfTheSameFileGetSeparateFolders` | Each drop gets its own folder |
| `providerWithoutAnImageYieldsNil` | A provider holding no image returns `nil` instead of hanging |

### 43. AI — `AISettingsTests` (22 tests)

File: `Tests/QuillTests/AISettingsTests.swift`

Pure tests of `AISettings` and its model rules; fixtures from `Support/AIModelFixtures.swift`.

| Test | What it checks |
|---|---|
| `decodesSettingsWrittenBeforeModelSelection` | Decodes settings written before model selection |
| `roundTripsNewFields` | Round trips new fields |
| `defaultModelIsNewestHaiku` | Default model is newest haiku |
| `defaultModelFallsBackWithoutAList` | Default model falls back without alist |
| `defaultModelFallsBackWithoutAHaiku` | Default model falls back without ahaiku |
| `pinnedModelWins` | Pinned model wins |
| `adaptiveOptionsHaveNoOff` | Adaptive options have no off |
| `adaptiveOptionsListOnlyTheModelsLevelsInOrder` | The model's effort levels are offered in low-to-max order whatever order the API lists them |
| `enabledOnlyOptions` | Enabled only options |
| `unknownModelOnlyOff` | Unknown model only off |
| `switchingToEnabledOnlyResetsModelDefaultToOff` | Switching to enabled only resets model default to off |
| `switchingToAdaptiveResetsOffToModelDefault` | Switching to adaptive resets off to model default |
| `offeredReasoningIsKept` | Offered reasoning is kept |
| `reasoningLabelsReadAsWords` | `PreferencesView.label(for:)`: Off, Model default, Extra High for `xhigh`, and each other level capitalized |
| `fetchKeepsPinnedModelThatStillExists` | Fetch keeps pinned model that still exists |
| `fetchDropsMissingPinnedModelWithNotice` | Fetch drops missing pinned model with notice |
| `fetchWithoutPinnedModelHasNoNotice` | Fetch without pinned model has no notice |
| `fetchNormalizesReasoningForTheResolvedModel` | Fetch normalizes reasoning for the resolved model |
| `rememberedWebSearchToolIsUsedWhileTheVersionListIsUnchanged` | A remembered tool is reused while `webSearchVersions` keeps its head |
| `rememberedWebSearchToolIsIgnoredOnceANewerVersionShips` | A tool probed against an older list is ignored, so the newest version is tried |
| `settingsWithoutAVersionsHeadReprobe` | Settings saved before the head was recorded probe again |
| `rememberingAfterANewerVersionShipsDropsToolsProbedAgainstTheOldList` | Remembering after an update clears the old entries and records the new head |

---

### 44. AI — `EvaluationPromptsTests` (30 tests)

File: `Tests/QuillTests/EvaluationPromptsTests.swift`

Pure tests of Evaluate's two prompts. `postTextMatchesEditorText` reads `Scripts/fixtures/evaluate/`, whose editor-text file the JS evaluate suite keeps equal to the real editor.

| Test | What it checks |
|---|---|
| `postTextMarksStructure` | Post text marks structure |
| `postTextMarksEachTabLabelBeforeItsPanel` | Each Tabs label is its own `[Tab]` line just before its panel's text, not run together in the tab list (a real run read "Day 1Day 2Day 3" as a stray line) |
| `postTextPairsNestedTabsWithTheirOwnPanels` | A Tabs block inside a panel pairs its labels with its own panels; a label with no panel still comes out |
| `postTextMarksEachImageOfACaptionlessGallery` | Each gallery image is an `[Image: alt]` line (`[Image]` with no alt), so a captionless gallery under a heading isn't read as an empty section |
| `postTextMarksASingleImageBeforeItsCaption` | A single image's marker comes before its `[Caption]` |
| `postTextMarksAnImageAloneInAParagraph` | An image alone in a paragraph (linked or not, as a classic post has it) is marked, since the editor makes it an image block (`_isInlineImage`) |
| `postTextLeavesInlineImagesUnmarked` | An image inside a paragraph or table cell gets no marker, which would split the line or row the editor's text matches |
| `postTextReadsAltInAnyCaseAndUnquoted` | `<IMG ALT="…">` and an unquoted `alt=…` are read |
| `postTextReadsAnAltHoldingAngleBrackets` | An alt holding `>` or `<` is read whole and the rest of the tag never leaks into the text: the tag pattern consumes a quoted value whole (wrap-up review, 2026-12-08) |
| `postTextLeavesImagesInATabLabelOrACaptionUnmarked` | An icon inside a tab label or a caption gets no marker, so the label and caption lines stay as the editor's text has them |
| `postTextQueuesLabelsOnlyForTheExactTabsClass` | `wp-block-tabs` with another class pairs labels with panels; a look-alike class (`wp-block-tabs-extra`) is no Tabs block, so its labels are marked where they stand |
| `postTextMarksATabLabelOutsideATabsBlockWhereItStands` | A tab label outside any Tabs block is a `[Tab]` line in place |
| `postTextHeadingLevelsAndTableRows` | Post text heading levels and table rows |
| `postTextMarksFootnotes` | Post text marks footnotes |
| `postTextLeavesOutCodeAndEmbeds` | Post text leaves out code and embeds |
| `postTextKeepsNonBreakingSpacesAsTheEditorDoes` | Source whitespace collapses but each `&nbsp;` stays a space, as ProseMirror keeps it, so a finding over a typed double space can be applied |
| `postTextLeavesOutScriptsAndStyles` | A Custom HTML block's `<script>` and `<style>` text never reaches Claude |
| `postTextJoinsInlineElementsWithoutPhantomSpaces` | Post text joins inline elements without phantom spaces |
| `postTextKeepsTheAuthorsOwnSpaceBeforePunctuation` | Post text keeps the authors own space before punctuation |
| `appendingFootnotesBuildsTheList` | Appending footnotes builds the list |
| `postTextMatchesEditorText` | Every line of the fixture post (Tabs and a captionless gallery included) is findable in the editor's text once its marker is removed; image lines are skipped, since alt text isn't in the editor's text |
| `reviewSystemHasDateAndGuide` | Review system has date and guide |
| `reviewSystemOmitsGuideParagraphWithoutGuide` | Review system omits guide paragraph without guide |
| `reviewPromptHasDateAndPublishLine` | Review prompt has date and publish line |
| `factCheckPromptsCarryDateAndSearchLimit` | Fact check prompts carry date and search limit |
| `reviewAndFactCheckPromptsNameEveryMarkerPostTextWrites` | Both prompts name `## `, `- `, the table-row form, `[Tab]`, `[Image: …]`, `[Image]`, `[Caption]` and `[Footnote]`, and say alt text is not the post's text and is never quoted as an original |
| `reviewSchemaListsTheCategories` | Review schema lists the categories |
| `parseReviewDropsNoOpItems` | Parse review drops no op items |
| `parseFactCheckCountsClaims` | Parse fact check counts claims |
| `parseReviewRejectsMalformedJSON` | Parse review rejects malformed JSON |

---

### 45. AI — `EvaluationStateTests` (14 tests)

File: `Tests/QuillTests/EvaluationStateTests.swift`

Pure tests of the state `EvaluationPanel` draws.

| Test | What it checks |
|---|---|
| `startsLoadingBothHalves` | Starts loading both halves |
| `unavailableFactsWhenSearchOff` | Unavailable facts when search off |
| `factsNoticeNamesTheModelWhenItCantSearch` | With a model that can't search, Facts says to choose another model |
| `factsFailureKeepsReview` | Facts failure keeps review |
| `reviewFailureKeepsFacts` | Review failure keeps facts |
| `appliedFindingIsMarked` | Applied finding is marked |
| `statusesComeBackInOrder` | Statuses come back in order |
| `factChecksWithoutReplacementAreNotApplicable` | Fact checks without replacement are not applicable |
| `applyAllSkipsMissingAndAmbiguous` | Apply all skips missing and ambiguous |
| `unknownStatusMeansNotYetChecked` | Unknown status means not yet checked |
| `pageCountsWaitForTheirOwnRequest` | Each page's count and loading state follow its own request |
| `failedOrUnavailablePagesHaveNoCount` | A failed review or unavailable facts has no count and is not loading |
| `applicableListsCorrectionsThenSuggestionsThenWordedFactChecks` | `applicable` is corrections, suggestions, then only the fact checks with a replacement, in that order, with their originals and replacements |
| `anAppliedFindingHasNoApplyNote` | An applied finding shows no "Text has changed" note even when the text it replaced is now missing |

---

### 46. AI — `SelectionPromptsTests` (8 tests)

File: `Tests/QuillTests/SelectionPromptsTests.swift`

Pure tests of the right-click rewrite prompts.

| Test | What it checks |
|---|---|
| `targetsMatchToday` | Targets match today |
| `userPromptWrapsSelectionAndContext` | User prompt wraps selection and context |
| `instructionPerOperation` | Instruction per operation |
| `convertInstructionsNameTheirTags` | Convert instructions name their tags |
| `listAndTableKeepContainerInstruction` | List and table keep container instruction |
| `convertingInsideAListOrTableUsesTheGeneralConvertInstruction` | Convert to Table and Convert to List ignore the list/table context and use their general instruction |
| `systemPromptHasGuideOrNot` | System prompt has guide or not |
| `parseReadsHTMLField` | Parse reads htmlfield |

---

### 47. App — `AIModelLoadingTests` (6 tests)

File: `Tests/QuillTests/AppStateTests.swift`

`ContentView` runs `loadAIModelsIfNeeded` whenever the API key changes, so launch, an upgrade and onboarding all fill an empty list. Without one every AI call falls back to no thinking.

| Test | What it checks |
|---|---|
| `fillsAnEmptyModelListAndSavesIt` | An empty list is fetched, applied and saved |
| `aFetchDropsAPinnedModelThatIsGoneAndFitsTheReasoningToTheNewDefault` | The fetched list goes through `applyingFetchedModels`: a retired pinned model is cleared and the reasoning normalized, in memory and on disk |
| `leavesAnExistingListAlone` | No fetch when a list is cached |
| `doesNothingWithoutAKey` | No fetch with an empty key |
| `dropsTheListWhenTheKeyChangedDuringTheFetch` | A result for a key that's no longer current is neither applied nor saved |
| `aFailedFetchChangesNothing` | A network failure leaves the settings as they were |

### 48. Editor — `LinkPickerModelTests` (5 tests)

File: `Tests/QuillTests/LinkPickerModelTests.swift`

| Test | What it checks |
|---|---|
| `aFailedSearchSaysWhy` | A search that throws leaves `searchError` holding the reason and `isSearching` false |
| `clearingTheFieldRemovesTheError` | An empty field clears the error |
| `aSearchThatWorksAgainClearsTheErrorAndListsTheResults` | After a failed search, a later search that succeeds lists its results and clears `searchError` |
| `aFailedSearchEmptiesTheResultsTheLastOneListed` | A failed search empties the results the previous search listed, so the picker never shows old hits next to the error |
| `typingAURLRemovesTheErrorAndSearchesNothing` | Typing a URL clears `searchError` and runs no search |

### 53. Storage — `SiteProfileStoreTests` (2 tests)

File: `Tests/QuillTests/SiteProfileStoreTests.swift`

| Test | What it checks |
|---|---|
| `storesProfilesPerSiteKey` | A profile (name, icon URL and icon bytes) set for one `siteKey` is not returned for another |
| `nilProfileRemovesTheEntry` | `setProfile(nil, for:)` removes that site's profile and keeps the others |

### 54. App — `SiteProfileRefreshTests` (11 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `refreshShowsStoredNameThenFetched` | `siteName` holds the stored name while the fetch runs, then the fetched name, which is also saved |
| `refreshDropsAResultForAnotherSite` | Credentials changed during the fetch → neither the name nor the icon is shown |
| `aFailedRefreshKeepsTheStoredProfile` | A network failure leaves the stored name and icon showing |
| `aSiteWhoseNameWasClearedFallsBack` | A fetched nil clears `siteName` and the stored name, so the header shows the host |
| `aNewIconIsDownloadedShownAndStored` | A new `site_icon_url` is downloaded once, shown as `siteIcon` and its bytes stored |
| `anUnchangedIconIsNotDownloadedAgain` | The same URL with stored bytes downloads nothing |
| `aSiteThatDropsItsIconClearsIt` | No `site_icon_url` clears `siteIcon` and the stored bytes |
| `aFailedDownloadKeepsTheOldIconAndTriesAgainNextTime` | A failed download for a new URL keeps the old icon under its old URL, so the next refresh downloads the new one |
| `bytesThatAreNotAnImageCountAsAFailedDownload` | A 200 that returns an HTML error page keeps the old icon and URL, so the next refresh tries again |
| `anotherAccountOnTheSameSiteForgetsTheUserID` | Signing in as someone else on the same site clears `currentUserID`, so the page stops filtering by the old author |
| `connectingToAnotherSiteForgetsTheProfileAndUser` | `connect` to another site clears `siteName`, `siteIcon` and `currentUserID` |

### 55. App — `MissedScheduleTests` (12 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `aStillFutureFetchConfirmsTheMiss` | A post still `future` with the same `date_gmt` goes into `confirmedMissed` |
| `aPublishedFetchUpdatesTheListAndDoesNotConfirm` | A post WP-Cron published replaces its row in `posts` |
| `aPublishedPageUpdatesThePagesList` | The same for `pages` |
| `aFailedFetchConfirmsNothing` | A thrown fetch leaves the post unconfirmed and the list unchanged |
| `eachPostIsFetchedOnce` | After a successful fetch, a second call for the same passed schedule fetches nothing |
| `aFailedFetchIsRetriedOnTheNextCall` | A fetch that throws is not remembered: the next call fetches again, and a still-`future` result then confirms the miss |
| `aRescheduledPostIsCheckedAgain` | A new `date_gmt` is a new key: it is fetched, and the old key's confirmation does not mark it |
| `aPostCrossingTheGraceIsPickedUpOnALaterCall` | Inside the 5-minute grace nothing is fetched; 6 minutes later, with the lists unchanged, it is |
| `aResultAfterASiteSwitchIsDropped` | A fetch that returns after `connect` to another site changes nothing |
| `aCheckFinishesWhenTheTaskThatStartedItIsReplaced` | The page's task restarts while a check is in flight; the replacement skips the key and the original check still confirms it |
| `aLateResponseDoesNotOverwriteANewerListEntry` | A refresh that changed the post during the fetch keeps its newer entry |
| `connectingToAnotherSiteForgetsConfirmations` | `connect` to another site empties `confirmedMissed` |

### 56. App — `OpenFromMastheadTests` (6 tests)

File: `Tests/QuillTests/AppStateTests.swift`

| Test | What it checks |
|---|---|
| `openingALocalDraftFromPostsSwitchesToDrafts` | A local draft opens selected in Local Drafts |
| `openingAStashedPageFromPostsSwitchesToPages` | A remote page opens selected in Pages |
| `openingClearsAFilterThatWouldHideTheItem` | Published filter, open a draft → the filter goes to All and the draft is listed |
| `openingKeepsAFilterThatShowsTheItem` | Draft filter, open a draft → the filter stays |
| `openingClearsASearchThatWouldHideTheItem` | A search that doesn't match the title is cleared |
| `openingKeepsASearchThatShowsTheItem` | A search that matches the title stays |

### 57. App — `MastheadLeadTests` (21 tests)

File: `Tests/QuillTests/MastheadTests.swift`. Fixed `now` and the `en_GB` locale.

| Test | What it checks |
|---|---|
| `postsLeadPrefersANewerLocalDraft` | On Posts a local draft edited after the WordPress draft leads, in Local Drafts |
| `postsLeadPrefersANewerWordPressDraft` | And the other way round, with "Draft · edited 1 minute ago" |
| `aStashedPublishedPostLeadsWithItsMetaLine` | A published post with a newer stash leads with "Published · unsaved changes on this Mac", timed by the stash |
| `aStashedPageLeadsThePostsPageAndLivesInPages` | A stashed page leads on Posts and opens in Pages |
| `pageDraftsWithoutAStashStayOffThePostsPage` | Page drafts count on Posts only with a stash |
| `aStashForAPostNoLongerListedIsIgnored` | A stash whose post is not in the lists is ignored |
| `anotherAuthorsDraftIsSkippedOnceTheUserIsKnown` | With the user ID known, another author's newer draft does not lead |
| `anotherAuthorsDraftCountsBeforeTheUserIsKnown` | Before the ID arrives, it does |
| `pendingPostsNeverLead` | A pending post is not a candidate |
| `pagesLeadIgnoresPostsAndLocalPostDrafts` | Pages skips posts and local post drafts |
| `pagesLeadTakesALocalPageDraftAndOpensItInDrafts` | A local page draft newer than the WordPress page leads on Pages, opens in Drafts, and reads "Page draft · on this Mac · edited 10 minutes ago" |
| `draftsLeadIgnoresRemotePosts` | Drafts considers only local drafts, stash or not |
| `theNewestThreeLeadInOrder` | Five candidates across WordPress and local drafts → the newest three, newest first |
| `fewerCandidatesGiveFewerRows` | Two candidates give two rows; none give none |
| `mediaHasNoLead` | Media has no lead |
| `untitledLocalDraftShowsUntitled` | An empty title reads "Untitled" |
| `tiesResolveRemoteFirstThenLowerID` | Equal timestamps: remote first, then the lower ID |
| `localDraftMetaNamesItsType` | "Post draft · on this Mac · edited yesterday" and the Page version |
| `aClockAheadOfTheDeviceReadsAsNow` | A time an hour ahead of the device clock gives the same phrase as now, not a future time |
| `aDraftWithoutAModifiedTimeLeadsOnlyThroughItsStash` | A WordPress draft whose `modified_gmt` is empty is not a candidate by itself; with a stash it leads, timed by the stash |
| `editedPhraseIsRelativeForAWeekThenADate` | "2 hours ago", "yesterday", then "23 Oct" after a week |

### 58. App — `MastheadScheduledTests` (9 tests)

File: `Tests/QuillTests/MastheadTests.swift`

| Test | What it checks |
|---|---|
| `scheduledKeepsTheNextTwoWeeksCappedAtThree` | `future` posts in the next 14 days, earliest first, at most three; drafts and posts further out are left off |
| `missedComeFirstOnlyWhenConfirmed` | A confirmed miss comes first; an unconfirmed passed post is not shown |
| `aConfirmationForAnEarlierScheduleDoesNotCarryOver` | A confirmation keyed on an old `date_gmt` does not mark the rescheduled post |
| `missedCountsTowardTheCapOfThree` | A miss takes one of the three places |
| `missedWaitsOutTheFiveMinuteGrace` | 4 minutes late is not a candidate and still shows with its date; 6 minutes late is a candidate |
| `onlyScheduledPostsCanBeMissed` | `missedCandidates` takes a passed `future` post and skips a passed published post or draft |
| `pagesShowScheduledPages` | Pages shows scheduled pages, not posts |
| `draftsSectionHasNoScheduled` | Drafts shows none |
| `scheduleDateNamesTheWeekdayAndTime` | "Tue, Nov 3 at 9:00 AM" in en_US and "Tue 3 Nov at 09:00" in en_GB, in UTC |

### 59. App — `MastheadCopyTests` (6 tests)

File: `Tests/QuillTests/MastheadTests.swift`

| Test | What it checks |
|---|---|
| `displayNameFallsBackToHost` | No name, or an empty one, shows the host |
| `emptyLineAsksForASelectionWhenTheSectionHasItems` | "Select a post to edit", and the page and draft versions |
| `emptyLineSaysTheSectionIsEmpty` | "No posts yet", "No pages yet", "No drafts yet" |
| `emptyDetailSaysNewWorkStaysOnThisMac` | The line under the empty title says a new post or page, or a draft, stays on this Mac until it is saved to WordPress |
| `newItemTypesOfferTheSectionsOwnTypeFirst` | Posts offers a post, Pages a page, Drafts a post then a page, Media none |
| `spokenLabelReadsAsOnePhrase` | "Continue writing, Packing for the coast, Draft, edited 2 hours ago": the meta line's " · " becomes a comma |

### 60. App — `MastheadRecentlyEditedTests` (5 tests)

File: `Tests/QuillTests/MastheadTests.swift`. Fixed `now` and the `en_GB` locale.

| Test | What it checks |
|---|---|
| `listsAnyStatusNewestEditFirst` | Published and private posts, newest `modified_gmt` first, with "Private · edited 2 hours ago" |
| `capsAtThree` | Five candidates give the newest three |
| `leavesOutScheduledPosts` | A `future` post is left to Scheduled |
| `leavesOutAnotherAuthorsPostOnceTheUserIsKnown` | Shown before the user's ID arrives, left out after |
| `staysInsideItsOwnSection` | Posts lists posts, Pages lists pages and opens them in Pages, Drafts lists nothing |

### 61. App — `TitlebarDoubleClickActionTests` (8 tests)

File: `Tests/QuillTests/TitlebarDoubleClickActionTests.swift`. The values are the ones the Desktop & Dock pane writes.

| Test | What it checks |
|---|---|
| `minimizeSettingMinimizes` | "Minimize" minimizes |
| `zoomSettingZooms` | "Maximize" zooms |
| `fillZoomsBecauseFillHasNoPublicAPI` | "Fill" zooms |
| `doNothingDoesNothing` | "None" does nothing, even with the legacy flag set |
| `newSettingWinsOverTheLegacyFlag` | `AppleActionOnDoubleClick` beats `AppleMiniaturizeOnDoubleClick` |
| `noSettingFallsBackToTheLegacyFlag` | With no setting, the legacy flag picks minimize, otherwise zoom |
| `unknownValueFallsBackLikeNoSetting` | An unknown value behaves like no setting |
| `currentReadsTheSettingFromTheDefaultsItIsGiven` | `current(_:)` reads `AppleActionOnDoubleClick` from the defaults it is given. Every check sets that key itself, because a suite falls back to the machine's real Desktop & Dock setting for any key it leaves unset |

---

### 62. Editor — `OutlineModelTests` (64 tests)

File: `Tests/QuillTests/OutlineModelTests.swift`. A Blocks fixture: Intro (0), H2 A (1), a, H3 A1 (3), a1, H2 B (5), b, Accordion (7), H2 C (8), c — `movableCount` 10, each heading with its `sectionEnd`. Spec: `docs/superpowers/specs/2026-12-05-document-outline-design.md`, revised by `2026-12-05-outline-single-view-design.md`.

| Test | What it checks |
|---|---|
| `decodesABlocksMessageWithSectionEndOnHeadings` | A WebKit message body decodes; `level` and `sectionEnd` only on headings; `moved` is read; `codeView` is false when absent |
| `decodesCodeViewOnlyWhenTheEditorSaysSo` | `codeView: true` decodes, so the pane says it is unavailable in code view |
| `malformedMessagesDecodeAsNil` | A string, a body without a snapshot, one without `blocks`, or the old Headings shape decodes as `nil` |
| `rowIDsSurviveATextEdit` | Typing in a block keeps every row ID, so SwiftUI never rebuilds the list |
| `rowIDsAfterAMoveFollowTheirRows` | After A's section is moved below B, every row keeps its ID through `moved` |
| `undoingASwapOfSameShapedSectionsKeepsEachRowOnItsBlock` | An undo carries no `moved`: two (H2, paragraph) sections trading places, with more than one title changed, match by title, not position |
| `swappingSameShapedSectionsKeepsIdentity` | Two same-shaped sections swapped: each ID follows its own section (positional reuse would swap them) |
| `swappingSameTitledSectionsKeepsTheMovedRowsID` | Two sections that read the same swapped: only `moved` tells them apart, and the IDs follow |
| `indexAfterMoveMapsInsideAndOutsideTheRange` | `indexAfterMove` for a move down and a move up, every index |
| `noMoveAndAChangedStructureMatchesByTitle` | A paragraph added at the top shifts indexes but keeps IDs by (kind, level, title); the new row gets a fresh ID |
| `repeatedRowsEachKeepTheirOwnIDWhenMatchedByTitle` | Two separators that read the same, shifted by a new paragraph, keep their two IDs in order: each previous row is taken once, never a duplicate `List` ID |
| `freshIDsAreAboveEveryPreviousID` | A new row gets an ID above every earlier one, and IDs stay unique |
| `rowsCarryMarkerLevelAndSectionEnd` | Rows carry their marker, a heading's level and `sectionEnd`, none on a paragraph |
| `aSelectedH2TintsItselfThroughTheRowBeforeTheNextH2` | ⌘ on A tints A through a1; on B, through the Accordion, stopping before C |
| `anH3TintsOnlyItsOwnSection` | ⌘ on A1 tints A1 and a1 |
| `aParagraphRowHasNoSection` | A paragraph or container row tints nothing |
| `aHeadingDraggedWithCommandMovesItsSection` | ⌘ at the drop: B's section (5..<8) to before A, before the H3 A1 (a gap the old rule refused), or the end; with the snapshot's `rev` |
| `aHeadingDraggedWithoutCommandMovesAlone` | Without ⌘ the heading is one block |
| `aParagraphDraggedWithCommandIsABlockMove` | ⌘ on a paragraph changes nothing |
| `aDropBelowTheLastRowGoesPastTheUnlistedGeneratedParagraph` | With a final table, a drop below the last row is gap `movableCount` (3), past the unlisted generated paragraph, not the row count (2); the JS side is `test-editor-outline.js`'s `a drop below the last row lands past a final table` |
| `aDropOnItsOwnRangeIsNil` | A drop inside or at either edge of its own range sends nothing |
| `sectionMoveTargetGoesToTheNearestSectionBoundary` | ⇧⌃⌘↑ moves B before A; ⇧⌃⌘↓ skips C's start (a no-op) to the end |
| `sectionMoveTargetIsNilAtTheEdges` | A cannot move up, C cannot move down |
| `anH3SectionCrossesIntoTheNextSection` | A1 down lands before C (B has no H3); up, before A |
| `sectionMoveTargetIsNilForANonHeading` | A paragraph or container row has no section move |
| `moveTargetMovesAHeadingAsOneBlock` | ⌃⌘↑/↓ move a heading one block, with the snapshot's `rev` |
| `moveTargetAtTheLastListedBlock` | A final table (the generated paragraph after it unlisted) cannot move down; the first block cannot move up |
| `aHeadingRowShowsItsText` | A heading row reads its text |
| `otherRowsShowOnlyTheirType` | A paragraph reads "Paragraph" and a table "Table", not their text (as Gutenberg's List View) |
| `anEmptyBlockShowsItsLabelAlone` | An empty paragraph, an image and an empty heading show their type label alone |
| `voiceOverReadsAHeadingsLevelOnce` | A heading's label is its text ("Empty heading" when empty) and "Heading 2" its value, so the level is read once |
| `voiceOverReadsABlocksTypeAndText` | Any other block reads its type, then its text ("Paragraph, Alpha body text"); an image its type alone |
| `glyphShapesMatchTheEditorGrip` | The Outline's glyph shapes and their `<svg>` wrapper equal `blockGlyphSVG` in `block-grip.js`, read from the file; an unknown glyph draws `html`, as there |
| `everyGlyphMarkerHasAShapeThatDraws` | Every glyph value `blockMarker` emits (read from `block-move.js`) has a shape that loads as a 13pt template image |
| `aGlyphIsCentredOnTheCapitalsAndOverhangsThemEvenly` | At the grip's 13pt and line weight, a glyph's middle is the capitals' middle (`glyphDrop`), so a full-height shape reaches as far above the capitals as below the baseline; its box stays within the line so the row keeps its height |
| `thePilcrowAndBracesAreRaisedOntoTheCapitalsMiddle` | ¶ and `{}` dip below the baseline by design, so `textMarkerLift` raises them (measured from their outlines) until their middle is the capitals' middle, as the glyphs' is; every other mark is left as text sets it |
| `textMarkersAreSetAsTheGripSetsThem` | ¶, •, ” and the small-caps heading levels and `pre` take the `.block-grip-mark-*` sizes in `editor.html` (” 3pt lower); other text marks are 11pt |
| `lightRowsUseTheSystemsDynamicInk` | Light rows, selected or not, keep the dynamic styles, with or without Increase Contrast (the drag image redraws the dragged row as unselected; the selection is a pale wash) |
| `darkRowsUseFixedInkAtTheSystemsLabelLevels` | Dark rows: 85% / 55% white, 100% / 75% under Increase Contrast (the drag image redraws the row as unselected) |
| `aCaretMoveInTheEditorClearsAStaleSelection` | With the list unfocused, the selection goes once the caret is in another block (a click in the editor, Esc after arrowing); it stays on the caret's own block, with focus in the list, or with no current block |
| `theCurrentRowBarIsHiddenOnTheSelectedRow` | The caret's bar shows beside its row, but not when that row is the selected one: the selection already marks it |
| `announcementNamesTheRowItLandsAbove` | "Moved section A above C" |
| `announcementForTheEndNamesTheRowAboveIt` | "Moved section A below c" at the end |
| `announcementUsesTheMarkerLabelForAnEmptyBlock` | "Moved Paragraph Body above Alpha", a block with no text by its label, "below" at the end |
| `aFocusRequestIsTakenWhenThereAreRows` | ⌃⌘O focuses a list with rows |
| `aFocusRequestWaitsWhileThePostLoads` | The request is kept until the post's rows arrive |
| `aFocusRequestIsDroppedWhenThereIsNothingToFocus` | On a loaded post with nothing listed the request is dropped, so the first block typed doesn't pull focus into the list |
| `noRequestDoesNothing` | No request, no focus change |
| `decodesARemovedRange` | A delete's `removed` range decodes; a message without one has none |
| `indexAfterRemovalShiftsLaterBlocksAndDropsDeletedOnes` | Indexes before the range stay, deleted ones are `nil`, later ones move up by its length |
| `aDeletedRowsIDDoesNotPassToASameLookingRowBelow` | Deleting the middle of three separators (empty titles) drops its ID; by title alone it would pass to the next one |
| `rowIDsAfterASectionDeleteFollowTheirRows` | After A's section is deleted, every remaining row keeps its ID through `removed` |
| `aDeletedSelectionPassesToTheRowThatTookItsPlace` | A selected row inside a deleted section passes to the row now at its index; a selection elsewhere (a right-click delete on another row) stays; none stays none |
| `aSelectionTheListNeverHadIsDroppedAfterADelete` | A selection ID no row ever had gives no selection after a delete |
| `deletingEveryBlockSelectsTheEmptyParagraphLeftInTheirPlace` | The paragraph the editor leaves takes no deleted row's ID, and the selection goes to it |
| `deletingTheLastRowSelectsTheRowAbove` | With nothing after the deleted row, the row above is selected, as the editor's caret goes there |
| `deleteTargetIsTheRowsBlockAloneEvenForAHeading` | Delete Block (and ⌫) on a heading is its one block, with the snapshot's `rev` |
| `deleteTargetIsNilForARowTheSnapshotNoLongerLists` | A row kept from an older snapshot, its block gone, has no delete target, so the delete never reaches another block |
| `sectionDeleteTargetCoversTheSectionAndItsSubsections` | Delete Section on H2 A covers 1..<5 (its H3 included), on H3 A1 3..<5; nil for a paragraph; the item reads "Delete Section (4 Blocks)" |
| `aHeadingWithNothingUnderItHasNoSectionDelete` | A heading straight before the next heading of its level has no Delete Section (it would equal Delete Block), and the item reads plainly |
| `deletionAnnouncementNamesWhatWent` | "Deleted section Setup"; an empty block reads its type alone |
| `decodesAnInsertedRange` | An undone delete's `inserted` range decodes |
| `indexAfterInsertionShiftsBlocksFromTheRangeOn` | Indexes before the range stay; the rest move down by its length |
| `undoingADeleteKeepsTheSelectionOnTheSurvivingRow` | Two captionless images, the second selected and the first deleted from its menu, then undone: the selection stays on the second image, and the restored one gets a new ID rather than the selection (by title it would take it) |

---

### 63. View — `ListSelectionTests` (7 tests)

File: `Tests/QuillTests/ListSelectionTests.swift`. The amber washes and line that Quill's list selection (`ListSelectionBackground`, `Views/ListSelection.swift`) and the editor page share, and `NearestTableAnchor` (`Views/Sidebar/SidebarView.swift`), which hands keyboard focus to the sidebar's list. `TableProbe` is private; its focus rule is §7.2's manual check.

| Test | What it checks |
|---|---|
| `amberWashOpacitiesMatchTheEditorsCSS` | The three `--amber-wash-*` in `editor.html`'s `:root` and `body.dark`, read from the file, equal `Color.AmberWash`'s light and dark opacities |
| `amberWashStrengthsAreOrderedInBothAppearances` | faint < selection < strong in light and in dark, and each is stronger in dark |
| `amberWashResolvesToEachAppearancesOpacity` | `Color.amberWash(_:)` resolves to the light or dark opacity in each appearance |
| `accentLineInDarkIsTheEditorsDarkAccent` | `Color.accentLine` in dark is the `--accent` of `body.dark`, opaque |
| `nearestTableIsTheSidebarsOwnNotAnEarlierTableInTheWindow` | With the Outline's table first in the window, the anchor finds the sidebar's own |
| `nearestTableIsNilWithoutAViewOrATable` | No view, or no table anywhere above it, gives nil |
| `theNearestTableWinsOverAFartherOne` | A table beside the anchor is found before one higher up the tree |

---

## JS block parser tests (87 tests)

File: `Scripts/test-block-parser.js`
Under test: `Sources/QuillKit/Resources/block-parser.js`
Reference: `@wordpress/block-serialization-default-parser`, pinned in `Scripts/package.json` `devDependencies`. It is a test tool and never ships.

Pure Node. Holds Quill's `parseBlocks` to WordPress's own parser: for every input, Quill's tree with `start`, `end` and `closed` removed must deep-equal WordPress's. When a comparison fails, WordPress's output is the correct one; change `block-parser.js`, not the test. The one exception is two or more blocks left open at the end of a post, where Quill nests them instead of repeating the inner block's text (see the design spec, `docs/superpowers/specs/2026-09-25-block-parser-rewrite-design.md`).

### `matches WordPress` (82 tests)

| Test | What it checks |
|---|---|
| `fixture <name>` (54 tests) | One per `*.html` in `Scripts/fixtures/` and `Scripts/fixtures/ai/`, globbed at load time |
| 27 named edge cases | The delimiter grammar and tree-building rules measured against WordPress: whitespace and text between blocks, invalid and array attributes, unclosed blocks, stray and misnamed closers, nested text, near-miss comments (no space, uppercase), namespaced names, `}  -->` inside an attribute string, multi-line attributes, attributes on a closer, tab/CRLF/no-break-space delimiter whitespace, delimiters inside a `<script>` or an attribute value, empty nested blocks (`innerContent: [""]`), a closer with a self-closing slash, and non-JSON whitespace after the attributes (which WordPress parses as `attrs: null`) |
| `matches WordPress on 2,000 generated inputs` | A seeded generator mixes openers, closers (some ending `/-->`), self-closing comments, near-misses and text, with names such as `9a`, `x/y/z` and `a/`, and every kind of delimiter whitespace — tab, CRLF, form feed, no-break space, U+2028. Inputs with two or more unclosed blocks are skipped (the deliberate difference), and the test fails if more than a quarter are skipped (about 9% are) |

### Other tests (5 tests)

| Test | What it checks |
|---|---|
| `two unclosed blocks nest instead of repeating text` | The one deliberate difference from WordPress: `<!-- wp:a --><!-- wp:b --><p>x` gives one `core/a` holding `core/b`, both `closed: false`, with `<p>x` in one `innerHTML` only |
| `top-level slices join back into the input` | Over every input above, the top-level `start`/`end` ranges cover the input with no gaps or overlaps |
| `each block range re-parses as that block` | Cut out on its own, every named block's range parses back to exactly one block with the same name, attributes, `innerHTML` and `closed` flag, so an offset that lands on a neighbouring comment fails; inner ranges lie within their parent's; a top-level freeform block's range is its `innerHTML` |
| `non-ASCII text keeps exact offsets` | Emoji and CJK around and inside a block: offsets are UTF-16 indices and slices come back exact |
| `a long run of unterminated attributes parses in under a second` | 5,000 repetitions of `<!-- wp:a {` with no closing brace, so a malformed paste cannot hang the editor |

---

## JS block serializer tests (165 tests)

File: `Scripts/test-block-serializer.js`
Under test: `Sources/QuillKit/Resources/block-parser.js`, `block-descriptors.js`, and `serializeAttributes` and the preservation helpers in `editor-transforms.js`. The file keeps its name from `block-serializer.js`, which was removed on 2026-09-26 along with its GPL-derived code.

Pure Node — no Tiptap; jsdom only supplies a `document` for the wrap tests — which makes this the cheapest suite in the project and the fastest guard against the round-trip regression class that produced the three shipped comment-stripping bugs. Each file is loaded from `Sources/`, so the suite tests the shipped source rather than a copy.

**What is live:** every file under test is loaded by `editor.html`. `block-descriptors.js` is read by `toWordPressHTML` — that is how saves get their `wp:` delimiters, with attributes written by `serializeAttributes`. `block-parser.js` (Quill's own parser, held to WordPress's by the block parser suite above) enumerates a post's top-level blocks on load with their source offsets, and each preserved block's stored text is cut from the original by those offsets.

### `block parser` (2 tests)

| Test | What it checks |
|---|---|
| `parses a delimited paragraph` | `<!-- wp:paragraph -->` markup yields one block with `blockName: 'core/paragraph'` and its `innerHTML` intact |
| `parses undelimited HTML as a freeform block` | Classic content with no delimiters yields a single `blockName: null` freeform block |

### `serializeAttributes matches WordPress` (15 tests)

`serializeAttributes` in `editor-transforms.js` writes a delimiter's attribute JSON with `\"`, `\\`, `<`, `>`, `&` and each `--` pair as `\uXXXX` escapes, so the JSON can never end or corrupt its HTML comment. It is Quill's own, written from WordPress's measured output. The reference is `serializeRawBlock` from `@wordpress/blocks` (test-only, loaded through `Scripts/wp-validator.js`).

| Test | What it checks |
|---|---|
| 14 named cases | Ampersands, angle brackets, odd and even hyphen runs, a comment opener and closer, backslashes (alone, trailing, before a quote), quotes, control characters, U+2028 and emoji, special characters in a key, nested objects and arrays with numbers |
| `2,000 generated attribute objects` | Seeded random keys and nested values built from the characters that need escaping |

### `block descriptors` (5 tests)

| Test | What it checks |
|---|---|
| `maps heading to core/heading with its level attribute` | `descriptorFor('heading')` returns `core/heading`, shape `text`, and `attrsFrom` reads `{ level: 3 }` off an `<h3>` |
| `maps paragraph to core/paragraph with no attributes` | The common case emits an empty attribute object, so no `{}` is written into the delimiter |
| `returns null for an unknown node` | An unregistered node name gets no descriptor, which is how `toWordPressHTML` knows to leave it alone |
| `level 2 headings emit level 2, not a default` | Guards against a hardcoded level slipping in behind the `<h3>` case |

### `blockSourceSlices` (15 tests)

Each top-level block paired with its literal slice of the original `post_content`, cut by the `start`/`end` offsets `parseBlocks` reports. A block the parser had to close at the end of the input also gets the closing comments it was missing.

| Test | What it checks |
|---|---|
| `a canonical block yields an exact slice of the original` | The slice is the input, with `blockName` and `attrsJSON` populated |
| `slices concatenate back to the original` | Nothing is lost between blocks |
| `inter-block whitespace is preserved as a freeform slice` | The `\n\n` WordPress writes between blocks comes back as a `blockName: null` slice, not dropped |
| `a non-canonical self-closing block does not derail the blocks after it` | `<!-- wp:calendar  /-->` (two spaces) keeps its own bytes and the blocks after it are unaffected |
| `a non-canonical opening comment keeps its own bytes` | Extra spacing in an opening comment survives |
| `a nested block does not end its parent early` | An inner block's closing comment does not end the outer block's slice |
| `a self-closing block yields an exact slice` | `<!-- wp:calendar /-->` round-trips |
| `freeform content is reported with a null blockName` | Classic prose is not a block |
| `non-canonical attribute formatting keeps its own bytes` | `{"width":33.0}` is stored as written, not re-serialised to `{"width":33}` |
| `a non-canonical block does not desynchronise the blocks after it` | The block after it is still its own exact slice |
| `a nested block with non-canonical attrs keeps its own bytes` | Same, for attributes on an inner block |
| `a self-closing block with non-canonical attrs keeps its own bytes` | Same, for `{"x":1e3}` on a self-closing block |
| `an unclosed block keeps its text and gains its closing comment` | `<!-- wp:group -->…unclosed` is stored as the original text plus `<!-- /wp:group -->` |
| `nested unclosed blocks gain closers innermost first` | `<!-- wp:group --><!-- wp:acme/x -->t` gains `<!-- /wp:acme/x --><!-- /wp:group -->`, keeping the third-party namespace |
| `a stray close comment is left as freeform, the way the parser reads it` | Matches WordPress: the stray comment and everything after it is one freeform slice |

### `blockSourceSlices over the real fixtures` (48 tests)

One test per `Scripts/fixtures/*.html`: the slices concatenate to the file byte for byte.

See `Scripts/fixtures/README.md` before changing a fixture — they are recordings of what one WordPress version wrote, never a specification of what core emits now, and `accordion-block.html` deliberately holds the old heading shape.

### `blockNeedsWrapping` (23 tests)

| Test | What it checks |
|---|---|
| `a block with a wp-block class root is left alone` | The existing `gutenbergPassthrough` catch-all already holds it |
| `a paragraph is left alone even though its markup carries no class` | `core/paragraph` saves bare `<p>`, so the class test alone would freeze every paragraph into a card |
| `a modeled block that saves no markup is wrapped` | A self-closing `<!-- wp:separator /-->` carries a name Quill models but no markup for any node to parse, so the modeled exemption must not reach it. Found by the alarm firing on a real draft |
| `a modeled block that does save markup is still left alone` | The separator WordPress actually writes stays an editable rule |
| `every block Quill models is left alone` | Paragraph, heading, list, quote, code and separator all stay editable |
| `core/html is wrapped, because its markup has no wp-block class` | |
| `core/shortcode is wrapped, because it has no element at all` | |
| `a self-closing dynamic block is wrapped` | Calendar and friends save no markup to attach to |
| `a page break is wrapped` | |
| `freeform prose is never wrapped` | |
| `a nested block inside a claimed block does not make the parent wrap` | A `wp:query` holding a `wp:post-title` is one top-level block, not two |
| `a group whose blocks Quill models is left alone` | A Group of modeled blocks is not wrapped; the `groupBlock` node holds it |
| `a group Quill cannot open is wrapped whole` | An empty Group, and a Group holding `wp:calendar`, take the exact-slice path |
| `columns holding a group that opens are left alone` | |
| `columns holding a group that cannot open are wrapped whole` | `holdsBlockItCannotOpen` looks through Columns, so the unopenable Group is not rewritten through the Columns node |
| `a group holding columns holding a group that cannot open is wrapped whole` | Group > Columns > Group, wrapped when the inner Group cannot open |
| `a group holding columns holding a group that opens is left alone` | Same nesting, inner Group opens: nothing wraps |
| `only the group that cannot open is wrapped among its siblings` | A list of three top-level blocks flags only the empty Group |
| `a pullquote of paragraphs and a citation is left alone` | Two paragraphs and a final `cite` fit the `paragraph+ cite?` node |
| `a pullquote holding another block is wrapped` | A `<pre>` inside the blockquote, with or without its own block comments, takes the exact-slice path; the node would push it out and turn the citation into a paragraph |
| `a pullquote whose citation is not last is wrapped` | A `cite` before a paragraph does not fit the node either |
| `a container holding such a pullquote is wrapped whole` | A Group holding one is wrapped as a whole, as for a Group that cannot open |

### `wrapUnsupportedBlocks` (19 tests)

| Test | What it checks |
|---|---|
| `leaves a fully supported post untouched` | Returns the input string identically when nothing needs wrapping |
| `leaves every real-site fixture untouched` | The four live-site captures are unaffected by the new pass |
| `wraps exactly the eight unsupported blocks in the corpus fixture` | The counter-example: eight wrappers, prose untouched |
| `replaces a shortcode block with a wrapper carrying its source` | The wrapper carries `data-quill-unsupported-source` and a readable label |
| `stores quotes and ampersands in the source without corruption` | Setting the attribute through the DOM escapes correctly and `getAttribute` returns the original |
| `a styled div outside any block becomes a Custom HTML block` | An unmodeled element in classic HTML is wrapped with `<!-- wp:html -->` delimiters, the way Gutenberg's Convert to Blocks keeps it, instead of losing its wrapper in the editor |
| `a bare div wrapping prose is left for the editor to unwrap` | A grouping tag with no attributes changes nothing on the page, so its paragraphs stay editable paragraph blocks |
| `a styled element inside a bare wrapper is kept, the wrapper is not` | The search goes through bare wrappers to the element that needs keeping |
| `big and strike are inline prose, not Custom HTML` | `<big>` and `<strike>` in classic content stay editable text, like other inline tags |
| `a styled wrapper around blocks is not kept as an empty Custom HTML block` | A styled `<div>` that opens before blocks and closes after them is split across freeform slices; the opener's slice parses as an empty element with no closing tag, and `isSlicedWrapperOpener` skips it instead of keeping an empty card |
| `an empty styled div that closes in its own slice is still kept` | An empty `<div id>` whose closing tag is in the same slice is still kept as Custom HTML |
| `an element whose tag carries its meaning is kept even without attributes` | `iframe`, `center` and the like are not grouping tags, so they are kept bare |
| `classic prose with inline formatting is untouched` | Loose text, inline elements, a classed `<p>` and a list return the input unchanged |
| `an element with a wp-block class is left to its own parse rule` | The class rules and the passthrough catch-all still own `wp-block-*` markup outside a block |
| `a Custom HTML block is labelled Custom HTML` | Not "Html" |
| `freeform elements and unsupported blocks are each wrapped in document order` | Freeform elements and an unsupported block in one post become three cards in source order, with the paragraph and loose prose left in place |
| `a kept element nested two bare wrappers deep is lifted out alone` | The search recurses through more than one bare wrapper and leaves the wrappers and prose around the card |
| `keeps supported blocks in place around a wrapped one` | Document order survives |

### `Custom HTML source` (9 tests)

| Test | What it checks |
|---|---|
| `a new block is wrapped in bare wp:html delimiters` | `customHTMLSource` writes core's shape |
| `the inner HTML comes back without the delimiters or their newlines` | `customHTMLBlock` returns what the sheet shows |
| `nested block delimiters inside the HTML are kept` | The HTML is sliced from the source; the parser's `innerHTML` would drop the nested block |
| `comments, blank lines and edge whitespace survive a round trip` | Only the one newline on each side is removed |
| `the opening comment is kept byte for byte` | An edit keeps the original comment, `33.0` included |
| `a self-closing block reads as empty and is written as a pair` | `<!-- wp:html /-->` opens empty and saves as an open/close pair with its attributes |
| `whitespace around the one block does not count as another block` | Blank freeform text around a lone `wp:html` block still opens it |
| `an opener with no closer reads to the end` | An unclosed `wp:html` comment yields the HTML after it |
| `anything but a single Custom HTML block is null` | Another block, two blocks, or prose around one, is not editable as Custom HTML |

### `cardLabel` (2 tests)

| Test | What it checks |
|---|---|
| `a custom name follows the block type` | `metadata.name` (List View's Rename) reads `Cover: Hero` |
| `an empty, non-string or missing name falls back to the block type` | |

### `groupLabel` (5 tests)

| Test | What it checks |
|---|---|
| `a custom name follows the layout` | `Group: Hero`, `Row: Nav` |
| `an empty custom name falls back to the layout` | |
| `a flex layout without a vertical orientation is a Row` | `flexWrap` alone, or `orientation: horizontal` |
| `a vertical flex layout is a Stack` | |
| `anything else is a Group` | Constrained, default, or no attributes |

### `groupFullySupported` (14 tests)

The rule that decides whether a Group opens for editing or stays one locked card (`docs/block-model.md`).

| Test | What it checks |
|---|---|
| `a group of a paragraph and a heading is supported` | |
| `a group in a group is supported` | |
| `a group holding a spacer is not` / `a group holding a group holding a spacer is not` | Any unmodeled block at any depth |
| `an empty group is not` | `content: 'block+'` would add a paragraph and change the saved markup |
| `an old inner-container group is not` | `wp-block-group__inner-container` is a child element of the wrapper |
| `a nav group is not` | The node parses seven tags; `nav` is not one |
| `a group holding a modeled block that saves no markup is not` / `a group holding a column that holds a markup-less image is not` | The no-markup guard at every depth |
| `a wrapper with a script handler is not supported, since the carrier would drop it` | An `on*` attribute (or a `data-quill-*` one) on the wrapper would be lost on edit, so the Group stays a byte-exact card |
| `a tagName the element does not match is not supported` | An explicit `"tagName":"div"`, a `tagName` on a different tag, or a `section` with no `tagName` would be rewritten on edit |
| `stray text inside the wrapper is not supported, before, between or after the blocks` / `a stray element inside the wrapper is not supported` / `text outside the wrapper element is not supported` | The wrapper must be one bare element with only whitespace beside and inside it |

### `countBlockNames and unrepresentedBlockNames` (8 tests)

| Test | What it checks |
|---|---|
| `reports nothing when every block is accounted for` | |
| `reports a block the document does not hold` | |
| `ignores freeform blocks, which are prose not blocks` | |
| `strips the core prefix and de-duplicates` | |
| `keeps a third-party namespace intact` | `acme/widget` is reported whole, not truncated to `acme` |

---

## JS AI output validity tests (73 tests)

`Scripts/test-ai-output-validity.js` runs each `Scripts/fixtures/ai/*.html` sample through the editor exactly as the app does (`setContent` + `syncContentToSwift` for Generate Post; `beginAIOperation` / `showAIResult` / `acceptAIResult` for right-click rewrites), captures the bytes posted to Swift, and judges them with WordPress's own `@wordpress/blocks` validator (pinned versions; see `Scripts/fixtures/ai/README.md`). Its Swift half is `AIOutputFixtureTests` (2 tests, 7 cases), which keeps each `.html` equal to what Swift's cleanup makes of its JSON `.raw.txt`. The replacement tests compare the whole document through `topLevelTexts()` (the text of each top-level block, in order), so a split, merged or emptied paragraph fails the test.

| Test | What it checks |
|------|----------------|
| `the validator itself` (4 tests) | Accepts core-authored markup; flags a heading/comment level mismatch, a styled table cell, and HTML outside any block — proof the checker is live, not vacuous |
| `a generated post saves as valid blocks` (5 tests) | No invalid, classic or unregistered block, and `serialize(parse(saved))` is byte-identical; heading levels 2–4 survive; no `style=` reaches the save; the table saves like a toolbar table; a second save is a no-op |
| `markup Claude sometimes writes saves as valid blocks` (8 tests) | Validity for the six shapes that used to fail, then one test each that the heading `id` becomes `anchor`, a custom class becomes `className`, `start` reaches the delimiter, a code language class moves to the `<pre>`, a table `<caption>` and a figure caption land in `<figcaption>`, plus idempotency |
| `everything else Claude might write saves as valid blocks` (3 tests) | Validity for h1–h6, legacy inline tags, entities, divs, bare text, mixed lists, three quote shapes, header-less / merged-cell / foot-section tables, `<pre>`, images, `<dl>`, `<details>`, sectioning tags; no listed phrase is lost; idempotency |
| `a right-click AI result saves as valid blocks` (3 tests) | The same validity check for a rewritten table, list, and pair of paragraphs; a link Claude wrote without a stub is saved as plain text |
| `a right-click AI result replaces only the selection` (21 tests) | This row covers twelve of them; the nine `↳` rows below cover the rest. A sentence selected at the start, middle or end of a paragraph is replaced in place and the paragraph is not split; a selection across bold text and one across two paragraphs keep the text outside them (exactly `Before one.` / `Merged.` / `After two.`); a two-paragraph result for the whole paragraph, or its start, middle or end, leaves no empty paragraph and no stray edge space, checked against the exact paragraph sequence; a second operation after a paragraph-splitting result still replaces the right text; Discard restores the original |
| ↳ `the highlighted result is exactly the inserted text, and accepting puts the caret after it` | After `showAIResult` the selection covers `Short.` and nothing else; after Accept the selection is an empty caret directly after it |
| ↳ `discarding keeps a space the author just typed at the end of a paragraph, and tells Swift` | Discard restores the ProseMirror doc exactly, trailing space included, and posts the restored HTML to Swift once |
| ↳ `a plain-text result holding an entity goes in as text, not markup` | `R&amp;D` is inserted as `R&D`, and the save holds no `&amp;amp;` |
| ↳ `a plain-text result holding a non-breaking space goes in as text, not markup` | `&nbsp;` is inserted as a U+00A0 character, not the literal entity |
| ↳ `a plain-text result holding a line break and indent goes in as text, not markup` | A newline plus indent inside the `<p>` collapses to one space |
| ↳ `a selection with a trailing space keeps the space` | Selecting `…wordy. ` (with the space) still leaves `Short. Last sentence stays.` with one space between |
| ↳ `a selection with a leading space keeps the space` | Selecting ` Middle…` (with the space) still leaves `stays. Short.` with one space between |
| ↳ `showAIResult reports whether it inserted anything` | A whitespace-only result returns `null` and Discard restores the text; a real result returns `true` |
| ↳ `a result that arrives after the post changed leaves the new post alone` | `setContent` between `beginAIOperation` and `showAIResult` makes `showAIResult` return `null` and leaves the new doc unchanged |
| `editing while Claude responds` (16 tests) | The "✶ Rewriting…" placeholder is a decoration, so a save during the operation holds the original text, and the view shows the label right before the dimmed (`.ai-pending`) text until Accept; typing at the collapsed caret lands after the result; a result for text deleted meanwhile is not inserted, and Discard then frees the next operation; Discard after the paragraph holding the result, exactly the result text, or the whole document was deleted brings none of it back; Discard after a table result that ends the post leaves no empty trailing paragraph; a list rewrite still replaces its own list, and only it, after text is typed above; an edit in another paragraph survives Accept and Discard, whether made before the result arrives or while it is shown; an edit before the selection moves the result with it; Discard before a result leaves the document as edited; a second operation is refused with `{ busy: true }` while one is pending or waiting for Accept/Discard, the first still lands in its own range, and a new one starts once the first is settled |

| `a selection goes to Claude as reduced HTML with stubs` (13 tests) | `beginAIOperation` sends the selection as HTML with links as `<a id="L1">` and footnote markers as `<sup id="F1"></sup>` and no other attribute, a list or table as its whole container, and the rest of the paragraph plus one paragraph on each side as `before`/`after`; `showAIResult` restores link attributes and the marker by ID (its footnote body kept), unwraps an unknown or repeated stub, one on the wrong tag, or an invented footnote marker with no stub id, survives a dropped marker, puts a plain-text result in as text with its whitespace collapsed, and puts an inline result inside its paragraph without splitting it or losing the spaces around it; a plain `<sup>` with no stub id (`E=mc<sup>2</sup>`) goes to Claude and comes back intact |

## JS evaluate tests (24 tests)

`Scripts/test-editor-evaluate.js` loads the real `editor.html` in jsdom and drives Evaluate's Apply.

| Test | What it checks |
|------|----------------|
| `applyEvaluationFinding` (22 tests) | Applies a correction inside emphasis and keeps the mark; returns `missing` after the text changed and `ambiguous` when it appears twice, changing nothing; keeps a link on unchanged words and across a link boundary; an empty replacement deletes; applies inside a caption and a table cell; one ⌘Z restores the original; matches through typographic quotes; never matches across two paragraphs, even when the quote has the space the search text puts between them; is case-sensitive; an inserted word lands between the right words; a footnote marker inside a changed run is kept; a non-breaking space matches a plain one; refuses with `code-view` while code view is open; matches whole words only; a line break matches a space and stays, including inside a changed phrase; a non-breaking space typed after a sentence matches two spaces; several changed runs each keep their marks; a word added at the end lands after the last word; a word that only starts a longer word is not a match |
| `findingStatus` (1 test) | Reports `ok`, `missing` and `ambiguous` for a list of originals without editing |
| `the editor search text` (1 test) | `_editorSearchText()` for `Scripts/fixtures/evaluate/post.html` equals `post.editor-text.txt`, the fixture `EvaluationPromptsTests.postTextMatchesEditorText` checks against |

## JS fixture validity sweep (100 tests)

`Scripts/test-fixture-validity.js` loads each `Scripts/fixtures/*.html`, forces a save through Tiptap, and compares WordPress's validator findings on the save against those on the fixture, then the block-comment attributes WordPress parses from each.

| Test | What it checks |
|------|----------------|
| one test per fixture (40 tests) | Quill's save has no validator finding the fixture lacked; if the fixture re-saves byte-identically in WordPress, so does Quill's save |
| `<fixture> keeps every block's comment attributes` (40 tests) | Every block core parses as valid in the fixture is still present and valid in the save, with the same comment attributes (those with no `source` in the markup), matched by its path of block names. A block missing from the save fails; it used to be skipped. The one allowed change: in `accordion-block.html` and `post-17780.html` a paragraph comment around a `<ul>` is saved as a list at the same position. Catches a setting rewritten or dropped even when the result still validates — how galleries lost their link destination and size unnoticed |
| `the sweep can fail` (3 tests) | A heading level mismatch and invented classic HTML are reported as new; classic prose Quill converts to blocks is not |
| `older block editors` › `a resized image comment carries the height:auto its style shows` | WordPress's parser reads `height: 'auto'` back out of Quill's comment. The current validator cannot catch its absence (block-library 9.47+ adds `height:auto` itself), but editors on an older block-library — the Jetpack iOS app's GutenbergKit 0.19.0 ships 9.41.0 — rebuild the style from the comment alone and flag the image as invalid |

---

## JS preservation tests (98 tests)

File: `Scripts/test-editor-preservation.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Loads the **real `editor.html`** in jsdom and drives `window.setContent` / `window.getContent`, the same approach as the container and gallery suites. The pure helpers above cannot reach this path: preservation crosses `setContent`'s wrap, the `gutenbergPassthrough` parse rule, the node view, and `toWordPressHTML`'s unwrap. It is also the only layer that catches the classic-script `const`-is-not-on-`window` class of bug (see the root `CLAUDE.md` gotcha) — the pure-Node suite `require`s the module and so cannot see it.

### `the block parser is live in the editor` (1 test)

| Test | What it checks |
|---|---|
| `window.parseBlocks is callable` | The `block-parser.js` `<script>` tag is present and `parseBlocks` is reachable on `window` (a top-level `const` would not be) |

### `unsupported blocks become passthrough cards` (7 tests)

| Test | What it checks |
|---|---|
| `a wrapped shortcode parses into one gutenbergPassthrough node` | One node, with `unsupportedSource` holding the exact original and the right label |
| `the card shows the label and a peek at the content` | A bare "Shortcode" label cannot tell two shortcodes apart, so the card carries the text |
| `the peek is truncated for a long block` | Capped at 120 characters plus an ellipsis |
| `the peek renders markup as text, never as live DOM` | `textContent`, not `innerHTML` — a Custom HTML block must not execute in the editor |
| `the card points to Code View` | The hint reads `Edit in Code View (</>)` |
| `an ordinary unmodeled block with no text renders a labelled card without a preview` | The common case: a block Quill has no node for is shown as a named, non-editable card; a Spacer has no text, so no preview line |
| `an unmodeled block nested in a modeled container still matches by class` | The class-based card is what is left of the old path, and it is the only thing covering a block nested inside a container Quill does model |

### `styled HTML outside any block becomes a Custom HTML block` (4 tests)

| Test | What it checks |
|---|---|
| `it loads as a Custom HTML card` | The disclosure box from post 17780 shows as a labelled card, not bare text |
| `an edit elsewhere saves it as a wp:html block, styling intact` | Before this, an edited save turned the box into a plain paragraph and dropped its class |
| `a bare wrapper still saves its paragraphs as paragraph blocks` | Unwrapping a bare `<div>` still converts its prose to blocks |
| `an unedited post still round-trips byte-identically` | Opening and saving without an edit changes nothing |

### `Custom HTML insert and edit` (22 tests)

| Test | What it checks |
|---|---|
| `inserted from the middle of a paragraph, the card goes after it and leaves its text whole` | A mid-text caret no longer splits the paragraph around the card |
| `insert adds one Custom HTML card at the selection` | One labelled card, saved as a `wp:html` block after the paragraph |
| `editCustomHTML posts the inner HTML` | The sheet receives the HTML without its delimiters |
| `a replace changes only that card and keeps its comment attributes` | The other block is untouched; the edited one keeps `metadata` |
| `saving the editor unchanged leaves the post byte-exact and unedited` | Edit… then Save with no change returns the original source byte for byte, so an unchanged sheet does not rewrite the post |
| `a replace after the card was deleted changes nothing` | A replace applies only to the card the sheet was opened on |
| `undo after a replace restores the old HTML in one step` | Waits past `newGroupDelay`, like the gallery's undo test |
| `editCustomHTML ignores other cards` | A shortcode card posts nothing |
| `inserting inside a column puts the block after the columns` | A nested `core/html` would have no card on reload |
| `inserting with a block selected inside a quote puts the block after the quote` | A selected block's `$from` sits one level shallower than a caret's, so depth alone put the card inside the quote |
| `inserting with a top-level block selected puts the card right after it` | A selected top-level separator stays, and the card follows it |
| `an insert after an edit was opened adds a card and leaves the edited one alone` | A cancelled edit leaves nothing behind for a later insert to replace |
| `a replaced card opens with its new HTML the next time` | A replace updates the card's source, so the sheet opens on the new HTML |
| `a malformed payload changes nothing` | Unparseable JSON or a non-string `html` is ignored |
| `inserting in a footnote does nothing` | Same guard as the gallery |
| `special characters survive the JSON payload` | The JS side of the bridge; the Swift side is `customHTMLScriptCarriesSpecialCharactersIntact` |
| `inserted HTML never runs a handler` | An `<img onerror>` never fires; `--check-fixtures` repeats this in WebKit |
| `a Custom HTML card offers Edit…` | The hint and button, and the button posts the HTML |
| `double-clicking Edit… opens the editor once` | The click, second click and dblclick of a real double-click on the button post one message |
| `double-clicking a Custom HTML card opens the editor` | |
| `other cards keep the Code View hint` | A calendar card is unchanged |
| `the insert menu offers Custom HTML` | After Preformatted; posts `{}` |

### `the wrap applies at post_content entry points only` (5 tests)

Four call sites set editor content; two receive `post_content` and must wrap, two restore `editor.getHTML()` and must not. Getting this wrong is silent, so each is pinned.

| Test | What it checks |
|---|---|
| `setContent wraps, so an edit elsewhere cannot destroy the block` | The shortcode survives a keystroke in another paragraph |
| `an unedited post still round-trips byte-identically` | The raw-HTML store keeps the unwrapped original |
| `code view shows the real source, not the wrapper` | The user never sees Quill's placeholder markup |
| `a block hand-edited in code view is re-wrapped on exit` | Missing this would mean a hand-edited Custom HTML block is shredded by the next visual edit |
| `the AI reject path does not double-wrap` | Restoring already-wrapped internal HTML adds no second wrapper |

### `the unsupported-block corpus survives an edit` (8 tests)

Runs `Scripts/fixtures/unsupported-blocks.html` — one of each shape that used to be destroyed — through load, edit elsewhere, save.

| Test | What it checks |
|---|---|
| `round-trips byte-identically with no edit` | |
| `every unsupported block survives an edit elsewhere` | All eight delimiters and all three inner-markup shapes intact |
| `the edit itself lands in the prose` | The test is actually editing the document, not silently no-opping |
| `every block comes back byte-for-byte, in order, but for the edit` | The markers above are substrings, so a delimiter that came back respaced, reordered or in the wrong place would still pass them. This compares the whole output. **The fixture is written with single newlines between blocks and Quill writes core's blank line, so that one gap difference is normalised away** — the save is not byte-identical to the fixture, and everything except the gaps has to match exactly |
| `and the blocks are separated the way core separates them` | Exactly one blank line per gap, never two |
| `saving twice is idempotent` | No growth or drift across repeated saves |
| `no wrapper markup reaches the saved output` | No `quill-unsupported` string in what goes to WordPress |
| `each unsupported block renders its own card` | Eight cards, so paragraphs are not being swallowed |

### `the alarm reports only genuine loss` (11 tests)

| Test | What it checks |
|---|---|
| `the transform helpers the editor needs are on window` | Guards the classic-script global-exposure boundary |
| `a fully preserved post posts nothing` | |
| `an ordinary post posts nothing` | |
| `every real fixture posts nothing` | No false alarm on any live-site capture |
| `every real fixture loaded twice in one post posts nothing` | A second copy of any block is accounted for; before the gallery fix, `gallery-block.html` and `post-17780.html` failed here and no other fixture did |
| `a post whose block the wrap missed is reported` | Stubs `wrapUnsupportedBlocks` to a no-op and asserts the exact eight names are posted — the only way to prove the tripwire does not share the wrap's assumptions |
| `the tripwire goes quiet again once the wrap is restored` | The stub did not leave state behind |
| `one of two blocks with the same name going missing is reported` | The count is per instance, not per name, so losing one of a pair is still a loss |
| `a second gallery in the same post is not reported` | Each source-backed `galleryBlock` counts its own name, so the second gallery is not treated as missing |
| `a block nested inside a modeled container is counted too` | The count walks every depth, not just the top level |
| `a code-view edit that loses a block is reported` | Hand-editing the source is the other way content goes missing, and it raises the banner the same way |

The editor posts its at-risk list on **every** load and code-view edit, an empty list included — that is how a post the user repaired clears its own banner. These tests therefore compare the reported *names*, not the number of messages.

### `reopening a post that already lost a block is quiet` (1 test)

| Test | What it checks |
|---|---|
| `content saved with the wrap disabled reloads with no alarm` | Banner state 4: once a block really is gone from the saved content, reopening the post finds nothing missing and stays silent, so the author is not nagged about a loss they already accepted |

### `a modeled block that saves no markup is preserved, not reported` (3 tests)

| Test | What it checks |
|---|---|
| `it raises no alarm on load` | The gap the alarm found on a live draft is closed |
| `it survives an edit elsewhere` | `<!-- wp:separator /-->` comes back intact, with no wrapper markup in the output |
| `a separator WordPress actually wrote stays an editable rule` | The fix does not freeze ordinary separators into cards |

### `loading an image post after an atom-only post` (3 tests)

| Test | What it checks |
|---|---|
| `an image loads after a gallery-only post` | A post whose whole document is one atom node leaves ProseMirror in a state where the next `setContent` silently no-ops; this pins that it does not |
| `an image loads after an embed-only post` | Same, for the other atom node |
| `the gallery-only post itself still loads` | The guard did not break the first load |

### `an attribute that could run script is not carried` (7 tests)

The raw-attribute carrier snapshots a loaded element's attributes and replays them onto the live contenteditable inside the privileged web view. An `on*` handler from post content would execute there. `isCarryableAttr` filters at snapshot time, and it has to be applied at all three snapshot points, so each one gets a test.

| Test | What it checks |
|---|---|
| `a block-level event handler is dropped` | `onmouseover` on a paragraph never reaches the live DOM, while an ordinary `data-` attribute still does |
| `an inline mark event handler is dropped` | Same through the `rawInline` mark, with `title` still carried |
| `a link event handler is dropped but its other attributes are kept` | Same through the link mark's own carrier |
| `a javascript: URL is dropped from a carried attribute` | A `javascript:` value in a URL-bearing attribute (here a quote's `cite`) is dropped |
| `whitespace inside a scheme does not get it past the filter` | Padding the scheme with whitespace or control characters does not evade the check |
| `an ordinary cite URL is still carried` | The filter is not a blanket ban — real URLs survive |
| `a handler never survives an edit back into post_content` | End to end: load, edit, save, and the handler is gone from what goes to WordPress |

### `preserved block bytes cannot be relocated by post text` (1 test)

| Test | What it checks |
|---|---|
| `text that looks like the old sentinel is left alone` | The placeholder `toWordPressHTML` leaves where a preserved block sat is a per-save random nonce. With the old fixed token, an author who typed it into a post had the preserved block's bytes moved to that spot — silently, because the block count never changed |

### `a group with an unsupported block stays locked` (4 tests)

Over `Scripts/fixtures/group-unsupported-children.html`, one Group per reason a Group stays locked.

| Test | What it checks |
|---|---|
| `every top-level group and the columns load as cards holding their exact source` | Including a Columns whose Column holds a failing Group: the whole Columns is locked, so every Group stays on the byte-exact path |
| `every slice survives an edit elsewhere byte for byte` | |
| `the alarm posts nothing` | |
| `a group that opens raises no alarm, on load or after an edit` | The edited save is loaded again, since the alarm is computed on load |

### `a group with no block comments stays a card` (3 tests)

A `<div class="wp-block-group">` with no `wp:group` comment holding a `<video>`, an `<iframe>`, or nothing loads as a card and comes back whole after an edit elsewhere. Only a delimited Group has passed the fully-supported check, so only a delimited one may open; before the gate, the first edit dropped the video.

### `a class-only card is separated like any other block` (3 tests)

A class-only card is a `wp-block-*` element with no block comment, which loads as a `gutenbergPassthrough` card through the class catch-all and saves with no comments around it. `separateSiblingBlocks` joins sibling blocks with core's blank line by looking for a closing comment followed by an opening one, so it saw neither around this card and the first edit glued it to its neighbours (issue 22). It now counts the card as a whole block in one element, as it already did the unsupported-block wrapper.

| Test | What it checks |
|---|---|
| `an edit elsewhere keeps the blank line on both sides of the card` | Issue 22's post: a reusable block, an undelimited Group card and a paragraph. After editing the paragraph, the save is the source byte for byte apart from that edit |
| `saving twice is idempotent` | A second load and save adds no further blank lines |
| `two class-only cards in a row are separated from each other` | The card counts as both the end of one block and the start of the next |

### `Tiptap 3 migration: saved markup` (5 tests)

Characterization tests for the Tiptap 2 → 3 migration (`docs/superpowers/plans/2026-11-11-tiptap-v3-migration.md`). Each expected value is what Tiptap 2.27.3 saved; a difference on a newer Tiptap is fixed in `editor.html`, never by editing the value.

| Test | What it checks |
|---|---|
| `an ordered list styled with list-style-type gains no type attribute` | Tiptap 3 derives `type` from `list-style-type`; `OrderedListWithClass` keeps v2's definition so no `type="I"` is written |
| `an ordered list with type="a" keeps it, in the editor and on save` | The attribute stays in `getHTML()` and in the save |
| `an ordered list with type="1" keeps it on save` | Tiptap 3 stops rendering `type="1"`; Quill's `renderHTML` still does |
| `table cell align attributes save as authored` | Tiptap 3's cell `align` attribute would add `style="text-align: …"`; `_cellAttrsAsV2` removes it |
| `a table with a colgroup saves no colwidth on its cells` | Tiptap 3 reads a cell's `colwidth` from the table's `<col width>`, so every cell saved `colwidth`, which core/table rejects; `_cellAttrsAsV2` reads only the cell's own, as v2 did |
| `a table renders in the editor as a bare table, with no node-view wrapper` | Tiptap 3's Table draws through `TableView` (`div.tableWrapper`) even when not resizable; `View: null` keeps v2's bare `<table>` |
| `a link title saves as authored` | Tiptap 3 models `link.title`; the save is unchanged |

---


### `undoing a code-view parse takes its alarm back` (8 tests)

| Test | What it checks |
|---|---|
| `the lossy parse raises the alarm` | A code-view parse that loses an unknown block posts its name |
| `undo clears it, and redo raises it again` | `_riskSides`: the document before the parse posts its own alarm (none), the one after posts the loss (regression row 334) |
| `an edit after the parse keeps the alarm` | Typing after the parse does not clear it |
| `a lossy parse that changes nothing visible keeps its alarm through undo and redo` | The parse must leave the document equal for the test to count; equal documents on both sides of the parse are not recorded, so the alarm stays up through undo and redo (Codex review) |
| `an edit after the parse, undone along with the parse, clears the alarm` | Undoing a later edit, made as its own undo step, keeps the alarm; undoing the parse as well restores `Start` and clears it |
| `two code-view sessions with the same alarm, both undone, clear it` | A second parse that raises the same alarm no longer forgets the first's record; undoing both clears the banner and redo raises it again (regression row 343) |
| `a later parse that changes nothing visible is not cleared by an earlier clean record` | After an undone lossy parse recorded the shown document as clean, a parse that drops a block without changing that document records its own alarm for it, so typing and undoing the typing keeps the banner up (regression row 343) |
| `a post loaded afterwards is judged on its own` | Loading a post clears `_riskSides`, so the new post, though it equals the parse's document, posts no alarm, and an edit and undo there raise none |

## JS editor tests (304 tests)

File: `Scripts/test-editor.js`
Transforms file: `Sources/QuillKit/Resources/editor-transforms.js`

Tests run under Node's built-in test runner with jsdom for DOM support. They test `toWordPressHTML`, `extractAlignment`, `formatHTML`, `countStats`, `findMatches`, `findMatchesLoose`, `fuzzyAnchorRegex`, `detectEmbedProvider`, `embedClassFor`, `passthroughLabelFromClass`, `passthroughLabelFromBlockName`, `parsePassthroughBlock`, and `isModeledFigure`/`QUILL_MODELED_FIGURE_CLASSES` from `editor-transforms.js`.

### `extractAlignment` (8 tests)

| Test | What it checks |
|---|---|
| `alignleft returns left` | `"alignleft"` → `"left"` |
| `alignright returns right` | `"alignright"` → `"right"` |
| `aligncenter returns center` | `"aligncenter"` → `"center"` |
| `empty string returns null` | `""` → `null` |
| `unrelated class returns null` | `"wp-block-image"` → `null` |
| `alignment class mixed with others is still detected` | `"wp-block-image alignright size-large"` → `"right"` |
| `alignwide and alignfull return wide and full` | `"wp-block-image alignwide size-large"` → `"wide"`, `"alignfull"` → `"full"` (cpoteet/Quill#39) |
| `a class that only contains alignwide is not wide` | `"my-alignwide-thing"` → `null`: wide and full match whole class tokens only |

### `toWordPressHTML` — headings (4 tests)

| Test | What it checks |
|---|---|
| `h1 gains wp-block-heading class` | `<h1>` → `class="wp-block-heading"` |
| `h2 through h6 each gain wp-block-heading` | All heading levels |
| `existing classes on heading are preserved` | Pre-existing classes kept alongside new class |
| `headings are idempotent` | Running twice doesn't duplicate the class |

### `toWordPressHTML` — lists (2 tests)

| Test | What it checks |
|---|---|
| `ul gains wp-block-list` | `<ul>` → `wp-block-list` |
| `ol gains wp-block-list` | `<ol>` → `wp-block-list` |

### `toWordPressHTML` — list item `<p>` unwrapping (8 tests)

| Test | What it checks |
|---|---|
| `single-child <p> inside <li> is unwrapped` | `<li><p>text</p></li>` → `<li>text</li>` |
| `multi-child <li> is left untouched` | Two `<p>` in one `<li>` → unchanged |
| `leading <p> is unwrapped when the rest of the <li> is a nested list` | `<li><p>text</p><ul>…</ul></li>` → text unwrapped, nested list kept |
| `unwrapping works at every level of a deep nest` | Applies recursively, not just at the top level |
| `ordered nested lists unwrap the same way` | `<ol>` nesting behaves identically to `<ul>` |
| `a paragraph AFTER the nested list keeps the item untouched` | `<li><ul>…</ul><p>text</p></li>` → unchanged |
| `an <li> whose first child is a list is left untouched` | Leading nested list → no unwrap |
| `already-Gutenberg nested markup passes through unchanged` | Idempotency on markup WordPress already produced |

### `toWordPressHTML` — blockquote & cite (5 tests)

| Test | What it checks |
|---|---|
| `blockquote gains wp-block-quote class` | `<blockquote>` → `wp-block-quote` |
| `empty cite is stripped` | `<cite></cite>` → removed from saved HTML |
| `whitespace-only cite is stripped` | `<cite>   </cite>` → removed |
| `non-empty cite is preserved` | `<cite>— Author</cite>` → survives |
| `cite stripping only applies inside blockquote` | `<cite>` outside blockquote not touched |

### `toWordPressHTML` — code blocks (1 test)

| Test | What it checks |
|---|---|
| `pre gains wp-block-code class` | `<pre>` → `wp-block-code` |

### `toWordPressHTML` — horizontal rules (2 tests)

| Test | What it checks |
|---|---|
| `hr gains wp-block-separator class` | `<hr>` → `wp-block-separator has-alpha-channel-opacity` |
| `hr class is idempotent` | Running twice doesn't duplicate the class |

### `toWordPressHTML` — images (10 tests)

| Test | What it checks |
|---|---|
| `figure with plain img gets wp-block-image class` | `<figure><img></figure>` gains `wp-block-image` class |
| `data-media-id produces wp-image-{id} class on img inside figure` | `data-media-id="42"` → `class="wp-image-42"` on `<img>` |
| `alignleft on img is moved to figure class` | `alignleft` moved from `<img>` to `<figure>` |
| `alignright on img is moved to figure class` | `alignright` moved from `<img>` to `<figure>` |
| `aligncenter on img is moved to figure class` | `aligncenter` moved from `<img>` to `<figure>` |
| `both alignment and media-id: figure gets align class, img gets wp-image class` | Both transforms applied together |
| `empty figcaption is removed from output` | `<figcaption></figcaption>` stripped |
| `non-empty figcaption gets wp-element-caption class` | Non-empty caption → `class="wp-element-caption"` |
| `whitespace-only figcaption is removed` | `<figcaption>   </figcaption>` treated as empty |
| `table figure is not treated as image figure` | `<figure class="wp-block-table">` → image transforms not applied |

### `toWordPressHTML` — image dimensions (12 tests)

Core stores a resized image as an inline `style` on the `<img>` plus an `is-resized` class on the figure, and repeats the numbers in the block comment. Quill models `width`/`height` as attributes, so the save has to translate.

| Test | What it checks |
|---|---|
| `width and height attributes become an inline style on the img` | Translated to core's `style`, which is what `save()` regenerates |
| `width and height attributes are removed from the img` | The attribute form does not survive alongside the style |
| `width alone forces height:auto, matching core save()` | |
| `height alone emits height only` | |
| `dimensions add is-resized to the figure` | |
| `no dimensions means no is-resized and no style` | |
| `stale is-resized is stripped when the image has no dimensions` | Resizing back to the original must not leave the class behind |
| `dimensions are carried into the wp:image comment attributes as px strings` | Core stores them as `"320px"`, not numbers |
| `width alone carries height:auto into the comment attributes, as core does` | Core's resize drag stores `height: 'auto'`; without it, pre-9.47 block editors report the image as invalid |
| `an unresized image carries no width or height comment attribute` | |
| `an existing width style on the img survives without duplicating` | |
| `dimension handling is idempotent across a second save` | |

### `toWordPressHTML` — decorative images (4 tests)

| Test | What it checks |
|---|---|
| `role="none" on the img sets isDecorative in the comment attributes` | WP 7.1's "mark as decorative" toggle; `save()` regenerates the role from this attribute |
| `role="presentation" also sets isDecorative` | Both spellings accepted |
| `an image with no role carries no isDecorative attribute` | |
| `the role attribute stays on the img` | It rides the markup as well as the comment |

### `toWordPressHTML` — tables (10 tests)

| Test | What it checks |
|---|---|
| `table is wrapped in figure.wp-block-table` | `<table>` → `<figure class="wp-block-table">` |
| `all-th first row is promoted from tbody to thead` | All-`<th>` row moves to `<thead>` |
| `mixed th/td first row is NOT promoted to thead` | Mixed `<th>`/`<td>` → no promotion |
| `table already having thead is not modified` | Pre-existing `<thead>` → untouched |
| `table figure is wrapped in wp:table block comments` | The figure gets its own `wp:table` delimiter pair |
| `re-saving a delimited table does not stack wp:table comments` | Idempotency guard against the comment-stacking regression class |
| `table already inside wp-block-table is not double-wrapped` | Idempotency: one `wp-block-table` after two passes |
| `Tiptap table style and colgroup are stripped` | `style` attribute and `<colgroup>` removed from tables |
| `default colspan=1 and rowspan=1 are stripped from cells` | `colspan="1"` and `rowspan="1"` removed; non-default values preserved |
| `paragraph wrapper inside table cells is unwrapped` | Single `<p>` in `<td>` unwrapped; multi-`<p>` left as-is |

### `toWordPressHTML` — idempotency & edge cases (3 tests)

| Test | What it checks |
|---|---|
| `full document is idempotent across all transform types` | `toWordPressHTML(toWordPressHTML(x)) == toWordPressHTML(x)` for all element types |
| `empty paragraph is stable` | `<p></p>` → `<p></p>` |
| `unicode and emoji in text are preserved` | café, 🎉, curly quotes survive |

### `formatHTML` — block elements (4 tests)

`formatHTML` is the HTML pretty-printer used by code view (`_enterCodeView`). Tests verify structural indentation and inline element handling.

| Test | What it checks |
|---|---|
| `single paragraph renders on one line with no surrounding blank lines` | `<p>text</p>` → one line, no extra blank lines |
| `two top-level blocks are separated by a blank line` | Adjacent block elements have a blank line between them |
| `inline elements stay on the same line as their parent block` | `<strong>`, `<em>` etc. not moved to their own lines |
| `links stay inline` | `<a>` treated as inline, not block |

### `formatHTML` — nested block elements (5 tests)

| Test | What it checks |
|---|---|
| `list items are indented inside ul` | `<li>` indented one level inside `<ul>` |
| `table cells are indented under their row and section` | `<td>` indented inside `<tr>` inside `<tbody>` |
| `blockquote with p and cite each on their own indented lines` | `<p>` and `<cite>` inside `<blockquote>` each on own indented line |
| `div wrapping block children is indented like other block tags` | `<div>` (needed for `gutenbergPassthrough` code-view display) indents and recurses into children the same as `<figure>`/`<table>` |
| `a div with only raw-newline text content (e.g. EmbedBlock's wrapper) does not leave the URL and closing tag unindented (regression)` | Adding `div` to `formatHTML`'s `BLOCK` set for the row above initially broke code-view formatting of the pre-existing `EmbedBlock` wrapper div, whose only child is a text node containing literal `'\n'+url+'\n'` — without trimming that text, the URL and closing `</div>` landed flush-left on unindented lines. Fixed by trimming a block tag's text when it has no element children at all |

### `formatHTML` — special elements (5 tests)

| Test | What it checks |
|---|---|
| `img void element has no closing tag` | `<img>` serialized without `</img>` |
| `img is indented inside figure` | `<img>` child of `<figure>` gets proper indentation |
| `pre content is preserved verbatim without re-indenting` | Content of `<pre>` not touched (code block gotcha) |
| `empty input returns empty string` | `formatHTML("")` → `""` |
| `unicode and emoji are preserved` | Non-ASCII content survives pretty-printing |

### `formatHTML` — entity escaping (5 tests)

Guards the C1 code-view corruption bug: text nodes and attribute values must be re-escaped when serializing, since the DOM decodes entities on parse.

| Test | What it checks |
|---|---|
| `text node with < is escaped so it round-trips safely` | `5 < 10` → `5 &lt; 10` in output |
| `text node with & is escaped` | `a & b` → `a &amp; b` |
| `text node with > is escaped` | `a > b` → `a &gt; b` |
| `attribute value with " is escaped` | `"` inside attribute value → `&quot;` |
| `attribute value with & is escaped` | `&` inside attribute value → `&amp;` |

### `formatHTML` — HTML comments (5 tests)

Guards block comment preservation: WordPress block comments (`<!-- wp:paragraph -->` etc.) are HTML comment nodes (nodeType 8); if `formatHTML` drops them, code view silently strips all Gutenberg block markup.

| Test | What it checks |
|---|---|
| `block comment before an element is preserved` | `<!-- wp:paragraph -->` and `<!-- /wp:paragraph -->` survive `formatHTML` |
| `block comment with JSON attributes is preserved` | `<!-- wp:image {"id":42,"sizeSlug":"full"} -->` — JSON payload inside comment is not mangled |
| `opening comment appears on its own line before the element` | Opening comment is a separate line above the element, not concatenated inline |
| `closing comment appears on its own line after the element` | Closing comment is a separate line below the element, not concatenated inline |
| `multiple wrapped blocks each keep their block comments` | Two blocks each wrapped in open/close comments: all four comments present, in correct order |

### `countStats` (8 tests)

| Test | What it checks |
|---|---|
| `empty string returns zero counts` | `""` → `{ words: 0, chars: 0, readingTime: 1 }` |
| `null/undefined input returns zero counts` | `null` and `undefined` both return zero stats without throwing |
| `single word` | `"Hello"` → `words: 1` |
| `multiple words counted correctly` | `"Hello world foo"` → `words: 3` |
| `whitespace-only returns zero words` | `"   \t\n"` → `words: 0` |
| `chars counts all non-whitespace characters` | Punctuation and letters counted, spaces excluded |
| `unicode words counted correctly` | Multi-byte characters treated as words correctly |
| `reading time rounds up` | 400-word text → `readingTime: 2` (at 200 wpm, ceil) |

### `findMatches` (7 tests)

| Test | What it checks |
|---|---|
| `case-insensitive match by default` | `"hello"` matches `"Hello World"` |
| `case-sensitive flag respected` | `caseSensitive: true` → `"hello"` does not match `"Hello"` |
| `empty query returns no matches` | `""` → `[]` |
| `no match returns empty array` | Query not in text → `[]` |
| `regex special chars are escaped` | `"a.b"` matches literal `"a.b"`, not `"axb"` |
| `non-overlapping matches` | `"aa"` in `"aaaa"` → 2 matches, not 3 |
| `unicode offsets are correct` | Match positions in text containing multi-byte characters are byte-correct |

### `findMatchesLoose` (7 tests)

| Test | What it checks |
|---|---|
| `matches when editor text has a space before a comma but anchor does not` | `"DSPM , Content"` matches anchor `"DSPM, Content"` — the primary phantom-spacing case |
| `matches when the anchor has the extra space and editor text does not` | Reverse direction: anchor `"DSPM , Content"` matches editor `"DSPM, Content"` |
| `tolerates missing space after a comma` | `"A, B"` matches anchor `"A,B"` |
| `collapses multiple spaces between plain words` | Multiple spaces between words match `\\s+` |
| `still matches an exact phrase` | No regression on exact matches |
| `empty / whitespace query returns no matches` | `""` and `"   "` → `[]` |
| `does not require whitespace between plain words to be absent` | `"quickbrown"` does NOT match anchor `"quick brown"` — word gaps stay required |

### `fuzzyAnchorRegex` (3 tests)

| Test | What it checks |
|---|---|
| `makes whitespace around punctuation optional` | `"DSPM, Content"` → `DSPM\\s*,\\s*Content` |
| `collapses a leading space before punctuation into \\s*` | `"DSPM , Content"` → same regex as without the space |
| `requires a gap between plain words` | `"quick brown"` → `quick\\s+brown` (not optional) |

### `detectEmbedProvider` (6 tests)

| Test | What it checks |
|---|---|
| `youtube.com and youtu.be map to youtube` | Both `youtube.com` and `youtu.be` → `"youtube"` |
| `vimeo maps to vimeo with video type` | `https://vimeo.com/…` → `"vimeo"` |
| `x.com and twitter.com map to twitter` | Both `x.com` and `twitter.com` → `"twitter"` |
| `each provider carries the name WordPress spells it with` | `name` is YouTube, Vimeo, Twitter, Spotify, SoundCloud, TikTok, Instagram; the embed card title uses it |
| `unknown host returns null` | `https://example.com/…` → `null` |
| `invalid URL returns null` | `"not a url"` → `null` |

### `embedClassFor` (3 tests)

| Test | What it checks |
|---|---|
| `youtube gets full Gutenberg class list with aspect ratio` | `embedClassFor("youtube", "video")` → `"wp-block-embed is-type-video is-provider-youtube wp-block-embed-youtube"` |
| `twitter gets rich type without aspect classes` | `embedClassFor("twitter", "rich")` → includes `is-type-rich is-provider-twitter` |
| `unknown provider gets bare wp-block-embed` | `embedClassFor(null, null)` → `"wp-block-embed"` |

### `toWordPressHTML` — embeds (5 tests)

| Test | What it checks |
|---|---|
| `embed figure gets Gutenberg block comment wrappers` | `<figure class="wp-block-embed …">` → wrapped with `<!-- wp:embed … -->` / `<!-- /wp:embed -->` Gutenberg block comments |
| `block comment wrapping is idempotent` | Running `toWordPressHTML` on already-wrapped embed doesn't double-wrap |
| `embed figure does not gain wp-block-image` | No `wp-block-image` class added, no alignment transform |
| `embed figure with caption gets block comment wrappers` | Embed `<figure>` containing a `<figcaption>` still gets wrapped correctly |
| `two embeds with the same URL are each wrapped exactly once` | Two identical embed figures both get their own open/close block comments — regression for the `String.replace()` first-match-only bug |

### `toWordPressHTML` — footnotes (5 tests)

| Test | What it checks |
|---|---|
| `marker anchors are numbered in document order` | First `<sup data-fn>` gets `[1]`, second gets `[2]`, etc. |
| `renumbering is idempotent and corrects stale numbers` | Running `toWordPressHTML` twice does not change numbers, and a wrong number is fixed |
| `sup without data-fn is left alone` | Plain `<sup>` not treated as a footnote marker |
| `footnotes list does not gain wp-block-list` | `<ol class="wp-block-footnotes">` → no `wp-block-list` added |
| `ordinary ol still gains wp-block-list` | Regular `<ol>` without `wp-block-footnotes` still receives `wp-block-list` |

### `toWordPressHTML` — footnote marker anchors (3 tests)

Footnote bodies now live in post meta rather than in `post_content` (`docs/footnotes-meta.md`), so Quill writes core's marker anchor and no backref at all — WordPress renders the backref itself.

| Test | What it checks |
|---|---|
| `marker sup gains core's id="<fnId>-link"` | The anchor core's own renderer targets |
| `no backref is written into the list — WordPress renders it from meta` | Writing one would show two arrows on the published page |
| `marker id is idempotent across repeated transforms` | |

### `extractFootnotes` (11 tests)

The split that moves footnote bodies out of the content and into meta on save.

| Test | What it checks |
|---|---|
| `replaces the list with core's self-closing delimiter` | The content keeps `<!-- wp:footnotes /-->` and nothing else |
| `returns each footnote body keyed by its id, in document order` | |
| `keeps inline markup inside a footnote body` | Bold, links and the rest survive the move |
| `strips a legacy backref anchor from the stored body` | Posts written before the move carry an inline backref that must not end up in meta |
| `strips the backref core renders, as on a list copied from a published page` | Core's `<a href="#<id>-link" aria-label="Jump to footnote reference N">↩︎</a>`, pasted in code view, must not reach meta either; WordPress adds its own at render time (run-log issue 13) |
| `keeps a link in the body that points somewhere else on the page` | Only the link back to this note's own marker is removed |
| `content with no footnotes is returned untouched` | |
| `leaves the rest of the block comments intact` | |
| `says whether a list was found` | `found` is what makes a list typed in code view authoritative for the meta |
| `a list beside a delimiter leaves one delimiter` | A delimiter typed along with the list is not doubled |
| `a list the splice cannot find is swapped through the DOM, beside a delimiter or not` | A single-quoted class takes the DOM path: beside a delimiter the list is removed, alone it becomes the delimiter |

### `inlineFootnotes` (16 tests)

The inverse, run on load so the notes are editable in the editor.

| Test | What it checks |
|---|---|
| `materialises the list from meta at the delimiter` | |
| `restores footnotes in meta order` | |
| `round-trips with extractFootnotes, the delimiter separated like any block` | The list becomes `<!-- wp:footnotes /-->` after a blank line, as core separates blocks, and inlines back |
| `a block after the list is separated from the delimiter like any block` | Content after the footnotes (reachable through the gap cursor after the list, and allowed by Gutenberg) gets a blank line after `<!-- wp:footnotes /-->`, as core writes it, not the delimiter glued to its opening comment |
| `extractFootnotes leaves the rest of the saved markup byte for byte` | The list is spliced out of the string; re-serializing the DOM undid the save's self-closed `<hr/>` and `<img/>` |
| `empty meta leaves the delimiter alone for the passthrough card` | A delimiter with no meta and no markers is shown as a non-editable card rather than an empty list |
| `empty meta with markers gives each marker an empty note at the delimiter` | A post whose notes are missing gets one empty, editable note per marker, so the author can write them (run-log issue 12) |
| `empty meta gives one empty note per distinct marker, in document order` | A marker used twice makes one note, and the notes follow the order the markers first appear in |
| `empty meta and markers but no delimiter changes nothing` | Markers alone, with no `<!-- wp:footnotes /-->` to fill, leave the HTML as it was |
| `meta without a delimiter in the content changes nothing` | |
| `only the delimiter is replaced; the markup around it keeps its exact bytes` | The whole output is compared: single-quoted attributes, `<br/>` and `<img/>` around the delimiter are not re-serialized |
| `a delimiter nested inside a block is left alone; the top-level one becomes the list` | The splice picks the top-level comment's own occurrence in the string, not the first match |
| `delimiter text in an attribute cannot stand in for a delimiter the pattern misses` | When the real delimiter is one the string pattern does not match (`/--!>`), a match inside an attribute is not used: `liesOutsideTags` skips matches inside a tag or another comment, so the attribute keeps its text and the list replaces the real comment |
| `a tag-like string inside a script does not hide the delimiter after it` | `liesOutsideTags` skips a raw-text element's contents (`script`, `style`, `textarea`…), so `'<div title="'` in a script cannot open a pretend tag that swallows the real delimiter and drops the save to the re-serializing fallback; the markup around it keeps its exact bytes |
| `delimiter text inside an attribute is not mistaken for the delimiter` | When the string matches outnumber the real comments, the DOM fallback runs: the attribute keeps its text and the list follows the `<div>` |
| `a block after the list keeps a leading non-breaking space` | Only ASCII whitespace before the block after the list is consumed; a leading U+00A0 stays as content after the delimiter's blank line |

### `cleanPastedHTML edges` (3 tests)

The title, caption and footnote paste path passes `keepEdges` so the spaces at a pasted line's ends survive the cleanup (cpoteet/Quill#27).

| Test | What it checks |
|---|---|
| `by default the cleaned HTML is trimmed` | Leading and trailing whitespace go; a trailing U+00A0, serialized as `&nbsp;`, stays |
| `keepEdges leaves the whitespace at both ends` | The same inputs keep their spaces, tabs and newlines |
| `keepEdges changes nothing but the ends` | Trimmed, the `keepEdges` output equals the default output |

### `toWordPressHTML` — gallery (17 tests)

| Test | What it checks |
|---|---|
| `gallery figure gets wp:gallery and wp:image comment wrappers` | `figure.wp-block-gallery` + nested `figure.wp-block-image` gets `<!-- wp:gallery {columns,linkTo} -->` (no `ids`: core does not write them for a gallery of nested images) and per-image `<!-- wp:image {...} -->` comments |
| `gallery wrapping is idempotent` | Running `toWordPressHTML` twice produces byte-identical output — no compounding whitespace between images on repeated saves |
| `gallery image captions survive the save transform` | A `figcaption.wp-element-caption` inside a nested gallery image figure is still present after the transform — the generic figure pass reaches nested gallery figures, so no gallery-specific caption pass is needed |
| `a gallery caption stays the last child of its own nested image figure` | DOM-structural guard (replaces a weaker substring check): the caption is not hoisted onto the `figure.wp-block-gallery` wrapper, sits after its `<img>` as the figure's last element child, and belongs to the right image — the captionless second image gains none |
| `each gallery caption is wrapped inside its own wp:image comment pair` | Splitting the output on `<!-- wp:image ` puts each caption inside its own image's comment block, never in a sibling's — so WordPress attributes the caption to the correct image |
| `a captionless gallery image gains no figcaption` | Exactly one `<figcaption>` is emitted for a two-image gallery where only one image has a caption — no empty placeholders |
| `an unclassed gallery caption gains wp-element-caption` | A `<figcaption>` with no class (classic/hand-written markup) is annotated with `wp-element-caption` |
| `an empty gallery caption is removed` | A `<figcaption>` with empty text is dropped entirely rather than emitted blank |
| `wrapping a captioned gallery is idempotent` | Running `toWordPressHTML` twice over a captioned gallery is byte-identical — captions don't duplicate or drift across repeated saves |
| `outer gallery figure does not gain wp-block-image class` | The generic image-figure transform excludes `.wp-block-gallery`, so the wrapper figure isn't misclassified |
| `gallery with linkTo=media wraps images in anchors and records linkDestination` | Images already wrapped in `<a href>` produce `"linkTo":"media"` / `"linkDestination":"media"` |
| `cropped=false omits is-cropped class and sets imageCrop:false` | Missing `is-cropped` class → explicit `"imageCrop":false` (only emitted at the non-default) |
| `a gallery whose images share a size other than large writes that size on the gallery` | A sheet-inserted gallery at Medium writes `"sizeSlug":"medium"` on `wp:gallery`, as core does; `large` is core's default and is omitted |
| `sizeSlug is read from the image figure class, not hardcoded` | `size-medium` on the image figure produces `"sizeSlug":"medium"`, not a hardcoded `"large"` |
| `an image with no wp-image-N class omits the id key instead of writing null` | Images without a recognized media ID omit `"id"` entirely rather than writing `"id":null` |
| `stripping pre-existing wp:image comments does not consume the images between them` | Regression guard: a loaded gallery's `sourceHTML` can have zero characters between one image's `<!-- /wp:image -->` and the next's `<!-- wp:image -->`; the strip regex must not greedily span past the first comment and delete the images between them |
| `stripping a pre-existing wp:gallery comment works even with a CR before its closing -->` | Regression guard: the non-greedy attrs group is `[\s\S]*?`, not `.*?` — a `\r` before a comment's own `-->` must not defeat the match entirely (JS `.` excludes all line terminators, not just `\n`) |

### `passthroughLabelFromClass` (3 tests)

| Test | What it checks |
|---|---|
| `strips wp-block- prefix and title-cases` | `'wp-block-accordion'` → `'Accordion'` |
| `splits multi-word block names on hyphens` | `'wp-block-latest-posts'` → `'Latest Posts'` |
| `a core block's class reads as WordPress names the block` | `'wp-block-media-text'` → `'Media & Text'` (`coreBlockTitles`) |

### `passthroughLabelFromBlockName` (6 tests)

| Test | What it checks |
|---|---|
| `bare core block name` | `'accordion'` → `'Accordion'` |
| `namespaced core block name drops the namespace` | `'core/accordion'` → `'Accordion'` |
| `namespaced plugin block name with multiple words` | `'my-plugin/foo-bar'` → `'Foo Bar'` |
| `a core block reads as WordPress names it, with or without the namespace` | `core/nextpage` → "Page Break", `core/query` → "Query Loop"; `core/more` stays "More" |
| `a plugin block is never given a core block's name` | `acme/query` → "Query"; `core/constructor` is not read off `Object.prototype` |
| `coreBlockTitles is every core block.json title that is not its slug title-cased` | Read from the installed `@wordpress/block-library` in `Scripts/node_modules`: a package update that renames or adds a core block fails here until the table in `editor-transforms.js` is updated |

### `parsePassthroughBlock` (5 tests)

| Test | What it checks |
|---|---|
| `returns null for an element with no wp-block- class` | Not a passthrough candidate → `null` |
| `class-only element (no adjacent comments)` | `blockLabel` derived from class, `blockName`/`attrsJSON` both `null`, `sourceHTML` is the element only |
| `element with adjacent wp:name comments (no attrs)` | `blockName` recovered from the comment, `attrsJSON` stays `null` |
| `element with adjacent wp:name comments including JSON attrs` | `blockName` and `attrsJSON` both recovered verbatim from the comment |
| `mismatched open/close comment names are not treated as a pair` | Open/close comment names must match to be treated as a real wrapper; otherwise falls back to class-only label with `blockName: null` |

### `isModeledFigure` (8 tests)

`isModeledFigure(el)` answers the one question `gutenbergPassthrough`'s figure-only parse rule asks: is this `wp-block-*` figure one of the four Quill actually models (`QUILL_MODELED_FIGURE_CLASSES` — image, gallery, embed, table)? Everything else must fall through to a passthrough card instead of being shredded by the generic parser.

| Test | What it checks |
|---|---|
| `the modeled-figure set is exactly image, gallery, embed and table` | Drift guard on `QUILL_MODELED_FIGURE_CLASSES` — adding a class without also giving that figure a real parse rule silently sends the block to the generic parser; removing one freezes a working block into a passthrough card |
| `every class in the set is recognised on a figure` | Each modeled class → `true` |
| `figure blocks Quill does not model are not exempted` | `wp-block-audio`/`video`/`pullquote`/`playlist`/`media-text` → `false`, so they reach passthrough |
| `a modeled class alongside WordPress size/align classes still counts` | `wp-block-image size-large alignwide is-resized` → `true` |
| `matching is per-class, not substring` | The parse selector is substring-based (`[class*="wp-block-"]`) while the exemption is exact `classList` membership, so `wp-block-image-slider` and `wp-block-tableau` → `false` (a third-party block must not be handed to the image/table rule) |
| `a non-figure element carrying a modeled class is not exempted` | `div.wp-block-image`, `ul.wp-block-gallery` → `false` (non-figures are filtered separately) |
| `a figure with no wp-block class is not exempted` | Bare `<figure>` and classic `figure.wp-caption` → `false` |
| `null and undefined are handled without throwing` | Both → `false` |

### `toWordPressHTML` — passthrough blocks (8 tests)

| Test | What it checks |
|---|---|
| `an element with data-quill-passthrough-name gets wrapped in matching wp:name comments` | An element carrying the temporary marker attribute gets fresh `<!-- wp:name -->`/`<!-- /wp:name -->` comments, and the marker attribute is removed |
| `data-quill-passthrough-attrs is emitted inside the opening comment` | The temporary attrs-JSON attribute is written into the opening comment's text, verbatim, then removed |
| `an element with no data-quill-passthrough-name attribute is left alone` | Class-only passthrough content (no original comments) gets no comments added |
| `wrapping is idempotent` | Running `toWordPressHTML` twice produces byte-identical output |
| `a nested wp:image comment inside a passthrough block survives the strip (regression)` | The whole-string `wp:image` comment strip can't distinguish Quill's own pre-existing comments from a foreign comment nested inside a passthrough subtree; passthrough elements are stashed out before stripping and spliced back in verbatim so nested `wp:image` comments survive |
| `a nested wp:gallery comment inside a passthrough block survives the strip` | Same stash/splice protection, for a nested `wp:gallery` comment |
| `data-quill-passthrough marker is stripped even with no blockName (class-only passthrough)` | The unconditional shielding marker (set regardless of `blockName`) never leaks into saved HTML |
| `nested content survives byte-for-byte — headings/cite/figcaption inside a passthrough block are not normalized` | Regression guard (found in code review): `toWordPressHTML`'s heading/cite/figure normalization passes ran unconditionally over the whole tree, so a splice-back that happened too early let them reach into and mutate a passthrough block's nested content (adding `wp-block-heading`, deleting an intentionally-empty `<cite>`/`<figcaption>`). Fixed by delaying the splice-back until after every other whole-tree pass has run, so passthrough content is truly untouched, not just shielded from the comment-strip regex |

---

### standalone image block comments (18 tests)

| Test | What it checks |
|---|---|
| a standalone image figure is wrapped in a wp:image comment pair | Output is exactly comment / `figure.wp-block-image` / comment, asserted on nodes rather than substrings |
| the wp:image comment carries the media id | Attrs JSON is `{id:201}`, read off the `wp-image-{id}` class |
| an image with no media id is wrapped with no attributes | Bare `<!-- wp:image -->`, matching what core writes when it has nothing to record |
| a size class is carried into the comment as sizeSlug | `size-large` on the figure becomes `sizeSlug:'large'` |
| a linked image records linkDestination media | An `<a>` parent of the `<img>` becomes `linkDestination:'media'` |
| a link to the full-size file of a sized image records linkDestination media | `p-scaled.jpg` linked from `p-1024x683.jpg` is the same upload, so still `media` |
| a link to another page records linkDestination custom | An href that is not the image's file becomes `linkDestination:'custom'`, as core's paste converter and link control write it |
| a link to a rotated copy with a query string still records linkDestination media | `p-rotated.jpg?ver=2` linked from `p-300x200.jpg` is the same upload, so `media`; the version query does not make it another file |
| figure classes come out in core order: wp-block-image, align, size, is-resized, then className | A figure Quill rendered with `is-style-rounded size-medium` and `aligncenter` on the `<img>` saves as `wp-block-image aligncenter size-medium is-resized is-style-rounded my-class`, the order core's `save()` writes, so a Gutenberg-saved post does not change on every Quill save |
| core-ordered figure classes are left as they are | Guard: markup already in core's order passes through unchanged |
| a link to the full file of an image edited in WordPress records linkDestination media | `p-scaled-e1715028060251.jpg` linked from `p-683x1024.jpg` is the same upload; WordPress names an edited file `-e` plus 13 digits |
| a link from an edited image size to its full file records linkDestination media | `p-e1715028060251.jpg` linked from `p-e1715028060251-1024x683.jpg` is the same upload |
| a link to a different upload records linkDestination custom | A link to `q.jpg` from `p-1024x683.jpg` is a different file, so `custom` |
| an aligned image records its alignment | `alignleft` (moved to the figure by the pass above) becomes `align:'left'` |
| align is written after linkDestination, in core order | A linked, large, left-aligned image writes exactly `{"id":7,"sizeSlug":"large","linkDestination":"media","align":"left"}`, the string as core writes it, not just the same keys |
| gallery images keep exactly one wp:image pair and the gallery is not image-wrapped | Guard: the standalone pass skips anything inside `.wp-block-gallery`, so nested images are wrapped once by the gallery pass and the gallery figure itself gets `wp:gallery`, never `wp:image` |
| wrapping a standalone image is idempotent across repeated saves | `wp(wp(html))` is byte-identical to `wp(html)`, one comment pair — the strip-then-rewrap cycle does not stack |
| data-media-id never reaches the saved output | The attribute is gone and `wp-image-201` is present |


### `block delimiters` (6 tests)

The descriptor-driven delimiter pass added in the Gutenberg block-model work. `toWordPressHTML` used to emit `<!-- wp: -->` comments for only `wp:image`, `wp:gallery` and `wp:embed`; every other block got a `wp-block-*` class and nothing else, which is what Gutenberg reads as classic content.

| Test | What it checks |
|---|---|
| `wraps a paragraph in wp:paragraph` | A bare `<p>` comes out inside a `wp:paragraph` delimiter pair |
| `wraps an h2 with no level, which is core default` | Core omits `level` for `<h2>`, so Quill must too, or every heading diffs |
| `wraps an h3 with its level attribute` | An `<h3>` emits `<!-- wp:heading {"level":3} -->`, with the level read off the tag |
| `wraps a list and each of its items` | Both `wp:list` and the per-item `wp:list-item` delimiters are emitted |
| `does not double-wrap already-delimited content` | Saving already-delimited content twice is byte-identical — the guard against the comment-stacking regression class |
| `leaves gallery delimiters exactly as they are` | The gallery fixture still ends up with exactly one `wp:gallery` opener, so the new pass does not collide with the three blocks that already had delimiters |

### `a key Quill adds lands where core would write it` (2 tests)

Core writes a block's own attributes first and its supports attributes (`align`, `className`, `anchor`, `style`, colours, `metadata`…) after. `overlayCarried` puts a new own key in front of the first carried supports key; a new supports key still goes last.

| Test | What it checks |
|---|---|
| `a block's own key goes before carried supports keys` | A heading's new `level` lands before a carried `className` |
| `a supports key still follows the carried supports keys` | A new `anchor` stays after a carried `align` |

### `delimiter attributes are escaped the way core escapes them` (4 tests)

Every delimiter goes through `serializeAttributes`, which the block serializer suite holds to WordPress's output. A plain `JSON.stringify` passes every string test while writing a comment WordPress would re-escape — or one that terminates early.

| Test | What it checks |
|---|---|
| `an embed URL's query ampersand is escaped` | `&` in a URL comes out as `\u0026`, as core writes it |
| `a double hyphen in a carried class cannot close its own comment` | `--` escaped, so the value cannot end the HTML comment it sits in |
| `angle brackets in a carried value are escaped` | |
| `a block with no attributes still gets no trailing space` | `<!-- wp:paragraph -->`, not `<!-- wp:paragraph  -->` |

### `img and hr self-close, br does not` (8 tests)

Core self-closes the void tags in the two blocks whose markup it owns. Without this, an edited post diffs on every image and separator in its history.

| Test | What it checks |
|---|---|
| `a separator closes itself` | `<hr … />` |
| `an image closes itself` | `<img … />` |
| `a line break is left alone` | `<br>` stays as core writes it |
| `an angle bracket inside an attribute does not truncate the tag` | The pass is a regex over the serialized string. WebKit (macOS 27) and jsdom 31 serialize `>` in an attribute as `&gt;`, as core's `escapeAttribute` does, so the test checks that form; no raw `>` reaches the regex's quoted-value branch any more, which stays as a guard |
| `an already self-closed tag does not gain a second slash` | |
| `an inline image keeps core's open tag and loses its marker` | `<img src alt data-quill-inline-image>` in a paragraph is written without `/>` and without `data-quill-inline-image`, as the block editor writes an inline image |
| `an inline image does not stop a separator or a block image closing themselves` | In one document the inline image stays open while the `<hr>` and the block image still self-close |
| `an inline image in a pullquote leaves the pullquote a pullquote` | The image-figure pass skips `[data-quill-inline-image]`, so the pullquote keeps `wp-block-pullquote` and gets no `wp-block-image` class or `wp:image` delimiter, and the image keeps its `style` |

### `a carried style` (1 test)

| Test | What it checks |
|---|---|
| `replaces the drawn style at the carried style's own position` | A `<mark>` carrying `data-quill-style` is written with the carried value in the drawn style's place, after `class`, and the marker attribute is gone |

### `anchor and className supports` (23 tests)

Core's `anchor` and `customClassName` supports. A block that came from outside Gutenberg carries both only in its markup, so the delimiter has to be derived from the root element — and the derivation has to tell a class core's own `save()` generated from one the author wrote.

| Test | What it checks |
|---|---|
| `an id on a modeled block's root becomes the anchor` | |
| `a class the author wrote becomes className` | |
| `both together are emitted, anchor first` | Core's own key order |
| `a block with neither gets neither key` | |
| 14 generated-class cases | `wp-block-heading`, `has-text-color`, `has-large-font-size`, `is-resized`, `are-vertically-aligned-top`, `items-justified-left`, `wp-elements-*`, `wp-container-*` and the six alignment classes are each checked not to leak into `className`, which would put them in the delimiter twice |
| `is-style- is kept, because that is where a block style lives` | The one `is-` token that is not generated — it is what the style picker reads and writes |
| `only the custom tokens survive a mixed class list` | |
| `a block marked noAnchor keeps its id out of the delimiter` | Four blocks have no anchor support in their `block.json`; writing one makes Gutenberg reject the block. The `id` still rides the markup |
| `what WordPress carried wins over what the markup implies` | |
| `a derived block key goes ahead of a carried supports key, as core writes it` | A new `level` lands before carried `metadata` and the derived `anchor`, matching core's registration order |

### `ordered list start and reversed` (5 tests)

`core/list` stores both on the block as well as on the markup.

| Test | What it checks |
|---|---|
| `a start other than 1 reaches the delimiter` | |
| `a start of 1 does not` | Core omits the default |
| `reversed reaches it as a boolean` | |
| `both together, in core's order` | |
| `an unordered list gets neither` | |

### `a code block language class moves to the pre` (5 tests)

`core/code`'s `save()` draws no class on the inner `<code>`, so a language class Claude wrote there has to move up or the block fails validation.

| Test | What it checks |
|---|---|
| `the class lands on the pre and leaves the code bare` | |
| `and is reported as the block's className` | |
| `a code block with no language is untouched` | |
| `the move is idempotent` | |
| `a preformatted block is left out of it` | `core/preformatted` is a different block and keeps its own markup |

### `trailing paragraph` (8 tests)

The editor keeps an empty paragraph after a block the caret cannot get past, and the save removes it again. The condition is scoped to exactly the shapes that paragraph follows — "drop the last child if it is an empty paragraph" also deletes an empty `core/paragraph` an author wrote at the end of a post, and the block tripwire cannot see the difference.

| Test | What it checks |
|---|---|
| `drops the empty paragraph the editor keeps after a table` | |
| `drops it after an image figure too` | |
| `keeps an empty paragraph that is not last` | |
| `keeps a trailing paragraph that has text` | |
| `never empties a document that is only an empty paragraph` | |
| `keeps an empty paragraph with an anchor after a table (#35)` | Only a bare `<p></p>` is generated; one with any attribute was authored |
| `keeps an empty paragraph with only a class after a table, as the last block` | A class alone marks it as authored |
| `drops a bare empty paragraph after a table but keeps one with any attribute before the footnotes list` | The same rule ahead of the footnotes list |

### `unsupported block unwrapping` (7 tests)

The save side of unsupported-block preservation. Each wrapper element is replaced by a sentinel text node before `innerHTML` is taken, then the sentinel is substituted for the stored source, so markup is restored byte for byte instead of being escaped as text.

| Test | What it checks |
|---|---|
| `restores a shortcode block exactly` | The stored source comes back, delimiters and all |
| `restores markup with quotes and entities exactly` | `&amp;` and `&lt;` survive the attribute round-trip unchanged |
| `leaves no marker attributes behind` | No `data-quill-unsupported`, `wp-block-quill-unsupported` or `data-quill-passthrough` in the output |
| `is idempotent` | Saving twice produces the same bytes |
| `restores two wrappers in document order` | Sentinels are substituted in order, not swapped |
| `restores a source containing a dollar sequence` | A shortcode holding `$&` is not mangled by `String.replace`'s substitution syntax, which is why the replacement is a function |
| `a post with no wrappers is unchanged by the pass` | The selector misses and the pass is a no-op |

## JS bridge tests (55 tests)

File: `Scripts/test-editor-bridge.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Loads the real `editor.html` in jsdom and checks `window.flushContent`, which Swift calls before it saves, previews, switches posts or quits, so typing inside the 500ms `contentChanged` debounce is not lost, the library caption `window.insertImage` copies into a picked image, and what the Edit and View menus call: `findNext`/`findPrevious`, `toggleCodeView` with its `codeViewChanged` message, and the `historyChanged` pair a load posts.

| Test | Asserts |
|---|---|
| `returns typing the debounce has not posted yet` | The snapshot holds the typed text and the footnotes JSON |
| `cancels the pending post instead of sending it again` | No `contentChanged` follows a flush |
| `returns null when nothing is waiting to be posted` | Swift's copy is already current, so there is nothing to return |
| `returns null once setContent has replaced the document` | A replaced document's pending post is dropped |
| `returns null once syncContentToSwift has posted the typing` | `syncContentToSwift` cancels the pending post |
| `the snapshot is exactly what the debounce would have posted` | The flushed HTML equals what `syncContentToSwift` posts for the same document |
| `the snapshot splits footnotes out: the delimiter in the HTML, the bodies in the meta` | The HTML starts with the edited paragraph and ends with `<!-- wp:footnotes /-->`, holds no list, and the footnotes JSON equals the meta |
| `returns a code-view edit the debounce has not posted yet` | The code-view textarea's pending edit is returned, here identical to what was typed because it is already in Quill's shape |
| `a save with code view open gets the class into the comment, without the blank lines` | A flush in code view parses the textarea and returns `toWordPressHTML`'s output: a class added to a `<p>` lands in its comment, and code view's blank lines are gone |
| `a save with code view open still flushes once the debounce has posted` | The flush parses a code-view edit even when no post is pending, because the debounce posted the raw textarea |
| `the toolbar stays disabled through a save with code view open` | The parse a flush runs does not re-enable the toolbar under code view (`updateToolbar` returns while `codeViewActive`) |
| `leaving code view after an edit posts what Quill writes` | Exit posts, and `getContent` returns, the serialized document rather than the textarea |
| `a footnote marker deleted and restored in code view keeps its body across saves` | Every parse in one code-view session reads footnote bodies from the snapshot taken on entry (`_codeViewFootnotes`), because a save rewrites `_footnotes` without the deleted footnote |
| `code view opened and closed with no edit keeps the post byte for byte` | No edit means no parse: `getContent` still returns the loaded HTML and a flush returns null |
| `links and bold in the caption are kept` | The saved `figcaption` holds the caption's link and `<strong>` as WordPress wrote them |
| `the caret ends in a paragraph after the image, not in the caption` | The caption insert does not leave the caret in the figcaption |
| `block markup in a caption stays inside one image` | `<p>One</p><p>Two</p>` becomes inline caption text; the image is not split |
| `a script handler in the caption is not carried` | An `onclick` on a caption link is dropped by the load-time parse rules |
| `inserted partway through a paragraph, the caption goes in the image, not the text after it` | The image is built with its caption, so a split paragraph keeps its own text |
| `no caption leaves no figcaption` | `null` and `""` insert the image as before |
| `the image keeps its source, media id and alt, and the caret paragraph follows it` | The captioned image carries `src`, `mediaId` and `alt`; the document is the image then an empty paragraph |
| `two block paragraphs flatten into the one image caption` | `<p>One</p><p>Two</p>` gives one image whose text is `OneTwo`, then the caret paragraph |
| `a caption that parses to nothing inserts a plain image` | `<p></p>`, whitespace and a lone `<script>` fall back to a plain image with an empty caption |
| `in a table cell the caption is dropped and an inline image goes in` | A table-cell insert makes an `inlineImage` in the cell's paragraph, no image block, no caption text |
| `a freshly loaded post has nothing to undo` | After `window.setContent`, `can().undo()` is false and the toolbar's Undo button is disabled |
| `loading another post drops the previous post's undo history` | Edits to post A leave no undo available once post B is loaded |
| `keepHistory lets a replacement inside the open post be undone` | `setContent(html, footnotes, true)` (the AI-generate path) leaves one undo step that restores the previous body |


### `an unclosed inline tag stays inside its own block` (7 tests)

| Test | What it checks |
|---|---|
| `an edit elsewhere saves the later blocks without the link` | A paragraph that leaves `<a>` open: after an edit, only that paragraph gains `</a>`; the heading, paragraph and list item after it carry no link (regression row 333) |
| `an unedited post still saves byte for byte` | `closeLeakingTags` runs on load only; `_rawHTML` keeps the original bytes |
| `an unclosed bold typed in code view stays in its block` | The code-view parse gets the same repair |
| `a preserved block keeps its own unclosed tag, and the block after it is not touched` | A top-level block Quill preserves is never descended into and keeps its bytes |
| `an unclosed comment after the tag does not stop the post loading` | The repair appends closers (`leakingTagClosers`); a DOM probe an unclosed comment swallowed threw and aborted `setContent` (Codex review) |
| `a block Quill preserves inside a container keeps its inner markup untouched` | An unmodeled block nested in a Columns block is never descended into: its bytes, inner paragraphs included, are unchanged, and the `<b>` it leaves open is closed just after its closing delimiter (Codex review; wrap-up review) |
| `an unclosed tag inside a Group stays inside its paragraph` | Leaf blocks inside containers are repaired too |

### `leakingTagClosers and closeLeakingTags, exactly` (12 tests)

The two functions `closeLeakingTags` is built from, checked on exact strings: which tags count as left open, the order their closers come in, and where in the block they are written.

| Test | What it checks |
|---|---|
| `closers come innermost first, and only for tags still open` | `leakingTagClosers` returns `</a></em></b>` for three open tags, nothing for balanced ones, and only `</i>` when `</b>` closed the outer one |
| `a stray closer closes nothing, and tag names are matched in any case` | A `</b>` with no opener is ignored; `<B>` is closed as `</b>` |
| `tags that only start like a leaking one are not counted` | `<br>`, `<abbr>`, `<span>`, `<sup>`, `<sub>`, `<img>`, `<ul>` and `<embed>` are not mistaken for `<b>`, `<a>`, `<s>`, `<u>` or `<em>`, and a closed `<strong>` counts for nothing; an open `<strong>` and `<u>` are closed |
| `the closers are written after the block’s last element, before its trailing newline` | Exact output: the closers follow `</p>`, ahead of the newline before `<!-- /wp:paragraph -->`; the next block is unchanged |
| `every leaking block is closed in place, at the top level and inside a Group, and nothing else moves` | Exact output for two top-level paragraphs, a separator and a Group's paragraph |
| `a tag left open in a quote citation is closed after the quote` | A container's own markup: the `</a>` goes after `</blockquote>`, before `<!-- /wp:quote -->` (regression row 344) |
| `a tag left open in a Details summary is closed after the Details, inner blocks untouched` | The `</b>` goes after `</details>`; the body paragraph is unchanged |
| `a list item and the list nested in it are each closed at their own end` | The nested item's `<i>` is closed inside it; the outer item's own `<b>` (its text, not the nested list) after the nested list |
| `a preserved block nested in a container is closed after its delimiter, its bytes unchanged` | An unmodeled block in a column: `</b>` lands right after `<!-- /wp:acme/widget -->` |
| `each leak saves closed off once edited: the paragraph after a quote, a Details or a column stays plain` | For each of the three, an edit to the paragraph after saves it without the link or bold |
| `a post with nothing left open comes back as the same string` | No change when nothing leaks |
| `an edit saves the leaking block closed off and every other block byte for byte` | The whole saved post: only the leaking paragraph gains `</a>` |

### `findNext and findPrevious from the Edit menu` (4 tests)

| Test | What it checks |
|---|---|
| `findNext with the bar closed opens it on the first match without stepping` | Edit → Find → Find Next (⌘G) opens the bar as ⌘F does, on the first match |
| `findPrevious with the bar closed opens it on the first match too` | ⇧⌘G the same |
| `with the bar open they step through the matches in order and wrap both ways` | |
| `in code view they do nothing and the bar stays closed` | |

### `toggleCodeView and codeViewChanged` (3 tests)

| Test | What it checks |
|---|---|
| `toggleCodeView enters and leaves code view, posting true then false` | View → Show / Hide Code View's title follows `codeViewChanged` |
| `the toolbar button posts the same pair` | `</>` updates the menu title the same way |
| `loading a post with code view open leaves it and posts false` | The next post opens in the visual editor and the item reads Show Code View |

### `historyChanged on load` (2 tests)

| Test | What it checks |
|---|---|
| `a load posts the pair, ending on nothing to undo or redo` | Edit → Undo / Redo (and the Outline's) are disabled after a load |
| `a keepHistory load posts the pair even when it has not changed` | |

## JS keyboard tests (186 tests)

File: `Scripts/test-editor-keyboard.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Tests load the real `editor.html` in jsdom, instantiate the live Tiptap editor via `window._tiptapEditor`, dispatch real `keydown` events, and assert on the resulting ProseMirror document. This is the only automated coverage of the Enter/Backspace/Shift-Enter handlers — the code paths that caused the June 2026 regression chain.

**jsdom caveat:** ProseMirror only keymap-binds Backspace at node boundaries (joinBackward/lift); mid-text character deletion is browser `beforeinput`, which jsdom does not emit — so only boundary Backspace is asserted.

### `plain paragraphs` (4 tests)

| Test | What it checks |
|---|---|
| `Enter at end of paragraph creates an empty paragraph below` | Basic paragraph splitting |
| `Enter mid-word splits the paragraph cleanly` | Mid-text split |
| `Backspace at start of 2nd paragraph merges into the first (joinBackward)` | Boundary backspace merges paragraphs |
| `Shift+Enter inserts a hard break, not a new paragraph` | Hard break insertion |

### `⌘← / ⌘→ beside a card` (3 tests)

| Test | What it checks |
|---|---|
| `⌘→ at the end of a paragraph before a card keeps the caret in the paragraph` | ProseMirror node-selects the next atom on any → at a textblock's end, ⌘ included, so the next keystroke replaced the card (run-log issue 2) |
| `⌘← at the start of a paragraph after a card keeps the caret in the paragraph` | The same, leftwards |
| `a plain → at the end of the paragraph still selects the card` | Arrowing onto a card without ⌘ is unchanged |

### `headings` (1 test)

| Test | What it checks |
|---|---|
| `Enter at end of a heading drops to a paragraph (not another heading)` | Heading exit behavior |

### `lists` (3 tests)

| Test | What it checks |
|---|---|
| `Enter at end of a list item creates a new item` | Normal list item creation |
| `Enter in an empty trailing item exits the list` | Empty item → lift out to paragraph |
| `Backspace at start of the sole list item lifts it to a paragraph` | Boundary backspace in lists |

### `Tab outside lists and tables` (6 tests)

An unhandled Tab runs WebKit's focus navigation inside the post, which lands on the next image caption (each is its own editing host under the read-only image wrapper), a Details `<summary>` or a button. `TabKey` runs at priority 1, after the list and table keymaps.

| Test | What it checks |
|---|---|
| `Tab in a paragraph is kept from moving focus and changes nothing` | The keydown is default-prevented and the document is unchanged |
| `Shift-Tab in a paragraph is kept from moving focus and changes nothing` | Same for Shift-Tab |
| `Tab in a code block inserts a tab character` | `\t` lands at the caret |
| `Tab in a preformatted block inserts a tab character` | Same in Preformatted |
| `Tab in a second list item still nests it` | Guard: the list keymap still runs first |
| `Tab in a table cell still moves to the next cell` | Guard: the table keymap still runs first |

### `blockquotes & cite` (11 tests)

| Test | What it checks |
|---|---|
| `Enter in a blockquote creates a paragraph inside the quote` | Normal blockquote paragraph splitting |
| `Enter on an empty paragraph inside a blockquote lifts out` | Empty paragraph → exit blockquote |
| `Enter with a selection deletes it before splitting (regression: 8a4f00f)` | Selection deleted before `tr.split`; re-derives depth after delete |
| `Enter inside a cite exits the blockquote to a new paragraph` | Cite Enter → new paragraph below blockquote |
| `Enter on an empty paragraph just before the cite leaves the quote below the cite` | The empty line is removed and the caret lands in a new paragraph after the quote and its cite (was: the quote split in two) |
| `Enter on the only, empty paragraph of a quote with a cite leaves the quote and keeps its line` | The quote keeps its one (empty) line, since it needs a body, and the caret leaves to a new paragraph below |
| `Enter on an empty paragraph just before a pullquote cite leaves the pullquote below the cite` | The same rule for a pullquote, which `_containerEnter` handles (was: each Enter added another empty line) |
| `Enter on the only, empty paragraph of a pullquote with a cite leaves it and keeps its line` | The pullquote keeps its one (empty) line and the caret leaves to a new paragraph below |
| `Backspace in an empty cite removes it and leaves the caret at the end of the quote` | Quote and pullquote: typing after the Backspace lands at the end of the quote's last line, not in the block after (cpoteet/Quill#24, bug 6) |
| `Backspace right after "# " below a quote with a cite undoes the rule` | Backspace's undo of a Markdown rule comes before the join into the quote |
| `a citation keeps its text at either edge` | Backspace at the cite's start, Delete at its end, and Delete at the end of the quote line before it change nothing and are consumed (they merged the cite into the quote text or pulled the next paragraph in) |

### `footnotes` (2 tests)

| Test | What it checks |
|---|---|
| `Enter in a footnote entry inserts a soft break and keeps text (regression: cbf3e8d)` | Footnote Enter → hardBreak, not swallowed |
| `Backspace at the start of a footnote entry does not corrupt the doc (regression: daee820)` | Boundary backspace in footnotes |

### `image captions` (4 tests)

| Test | What it checks |
|---|---|
| `a caret WebKit leaves beside the image frame is moved into the caption` | A collapsed DOM selection directly in `.image-wrapper` (before the frame, between frame and caption, after the caption) is moved to the caption's start or end on `selectionchange`. Without it, text typed after → or ↓ into an uncaptioned image was drawn beside the frame and never saved. Verified in WebKit 2026-11-13 |
| `a caption is part of the editor, not an editing host of its own` | No `-webkit-user-modify` rule in `editor.html`, and the image frame is still `contenteditable=false`. A read-write caption in a read-only wrapper was its own editing host: a click focused the figcaption, ProseMirror's `hasFocus()` went false and it ignored ⌘← and →, so Backspace ran natively and dropped the caret (cpoteet/Quill#24, bugs 8 and 9). Rule check only; jsdom has no editing hosts. Verified in WebKit 2026-11-13 |
| `Enter in an image caption exits to a new paragraph below (regression: 91679d2)` | Caption Enter → paragraph after image |
| `Enter in an image caption inside a blockquote stays well-formed (no image duplication)` | Nested caption Enter doesn't duplicate image |

### `image link-to-full-size` (7 tests)

| Test | What it checks |
|---|---|
| `image wrapped in <a> parses to linkTo media with linkHref, and round-trips` | Loading a figure whose `<img>` is wrapped in `<a href>` recovers `linkTo: 'media'`/`linkHref`, and re-serializes the same `<a>` wrapper |
| `image without a link wrapper defaults to linkTo none and omits <a> from output` | Unwrapped `<img>` defaults to `linkTo: 'none'`, `linkHref: null`, no `<a>` in output |
| `linked image preserves alignment, custom class, and mediaId alongside the link` | `linkTo`/`linkHref` coexist with alignment, custom figure class, and `mediaId` through the round-trip |
| `toggling linkTo to media via setNodeMarkup produces the <a> wrapper on save` | Toolbar toggle path (`setNodeMarkup`) produces the `<a>` wrapper on save, not just the load path |
| `toggling linkTo back to none via setNodeMarkup clears linkHref too` | Regression: turning the link off also clears the stale `linkHref`, not just `linkTo` |
| `classic (non-figure) linked image is detected via the bare img[src] parse rule` | Regression: pre-Gutenberg `<a href><img></a>` markup with no `figure.wp-block-image` wrapper still parses `linkTo`/`linkHref` (previously silently dropped the link on save) |
| `an <a> wrapper with an empty href is not treated as a full-image link` | Regression: `<a href="">` around an image does not set `linkTo: 'media'` (previously showed the toggle as "on" for a link that wouldn't actually save) |

### `class preservation through schema round-trip` (15 tests)

Every block extension is wrapped by `withClassAttr()` so author-authored `class`/`id` attributes survive `setContent` → `getHTML()`. These tests assert that per node type, plus the filters that stop Quill's own managed classes from being duplicated into the preserved attribute.

| Test | What it checks |
|---|---|
| `custom class on paragraph survives setContent/getHTML round-trip` | `<p class="...">` preserved |
| `custom class on heading survives round-trip` | Heading class preserved |
| `custom class on image figure survives round-trip` | `figure` class preserved |
| `custom id on image figure survives round-trip` | `figure` `id` preserved |
| `custom class on code block survives round-trip` | `<pre>`/`<code>` class preserved |
| `custom class on list survives round-trip` | List class preserved |
| `custom class on blockquote survives round-trip` | Blockquote class preserved |
| `custom class on table element survives round-trip` | Table class preserved |
| `wp-block-image class on figure is filtered from figureClass (not duplicated)` | Quill's own managed class is not re-added by the preservation attribute |
| `custom class on img element survives round-trip` | `<img>` class preserved separately from the figure's |
| `managed img classes (alignment, wp-image) are not duplicated in imgClass` | `alignleft`/`wp-image-N` are re-derived on save, not stored twice |
| `custom class on cite survives round-trip` | `<cite>` class preserved |
| `custom class on link survives round-trip` | `<a>` class preserved |
| `custom class is not copied to new node on Enter (keepOnSplit)` | Splitting a block does not clone the author's class onto the new block |
| `applyLink preserves existing link classes` | The link picker's `applyLink` keeps classes already on the anchor |

### `image marked as decorative (WP 7.1)` (7 tests)

WordPress 7.1's "Mark as decorative" image toggle writes `role="none"` on the `<img>`. The `imgRole` attribute on `ResizableImage` parses it and round-trips it through `toWordPressHTML`, under both the `figure.wp-block-image` parse rule and the bare `img[src]` fallback.

| Test | What it checks |
|---|---|
| `role="none" on the <img> parses into imgRole and round-trips` | `role` is read into the `imgRole` attr on load and re-emitted on the `<img>` |
| `role survives the toWordPressHTML save transform` | The save transform does not strip the attribute while annotating the figure |
| `an image with no role attribute emits no role on save` | No `role` is invented for images that never had one |
| `role is preserved on a classic linked image with no figure wrapper` | The bare `img[src]` fallback rule also carries `role` through |
| `a classic bare img keeps its role through the save transform` | Classic (non-Gutenberg) `<img>` markup keeps `role` on save |
| `role stays on the img when the image also links to its full size` | With `linkTo: 'media'`, `role` lands on the `<img>` nested in the `<a>`, not on the anchor |
| `an empty role attribute is dropped rather than emitted as role=""` | `role=""` is treated as absent, not serialized as an empty attribute |

### `image dimensions round-trip` (17 tests)

Quill saves an image's width the way core does: a width with `height:auto`, and a pixel height only when the height was set independently (a drag off the natural ratio, or a typed H). The image toolbar's W and H fields are checked against natural sizes set on the `<img>`, since jsdom loads no images.

| Test | What it checks |
|---|---|
| `a style width on the img parses into the width attr` | `style="width:640px"` loads as `width: 640` |
| `height:auto parses as no height` | `height:auto` does not become a pixel height |
| `a resized image saves back with its style and is-resized intact` | Saves `width:640px;height:auto` and keeps `is-resized` on the figure |
| `a resized image saves its dimensions into the comment attributes` | The comment carries `width: "640px"` |
| `the saved img carries no width or height attribute` | Only the `style` carries the size |
| `is-resized is dropped when the image loses its dimensions` | No dimensions, no class |
| `is-resized is not carried as a stale figure class` | The class is derived on save, not stored |
| `a resized image round-trips idempotently` | Saving twice gives the same markup |
| `legacy width/height attributes are converted to a style on save` | A classic `<img width="640" height="480">` becomes `style="width:640px;height:480px"` |
| `an image inserted by Quill saves no dimensions, as core does` | `window.insertImage` takes no dimensions |
| `a proportional drag saves the width with height:auto, as core does` | A drag on the natural ratio writes a width only |
| `picking a size swaps the URL and size class and keeps the width, as core does` | A size button changes `src` and `size-*`, not the width |
| `Reset restores the full-size URL and clears the dimensions` | Reset removes both dimensions |
| `pressing Reset twice leaves the natural size in the W and H fields` | A second Reset, which changes no attribute and loads no new image, does not blank W and H |
| `a drag that stretches the image off its natural ratio keeps an explicit height` | An off-ratio drag still saves a height |
| `the height field shows the height a width-only image implies` | A 640-wide image on a 1280×800 file shows H `400`, not a blank field |
| `typing a height on a width-only image keeps its ratio` | H `200` on that image saves width `320` and height `200`, and the W field follows |
| `typing a height on an unresized image scales from its natural size` | H `400` on a 1200×800 image with no dimensions saves 600×400 |

### `image toolbar visibility` (8 tests)

Every image-toolbar edit and the row-2 alignment buttons go through `_setImageAttrs`, which reselects the image after `setNodeMarkup`. Without that, ProseMirror maps the NodeSelection as deleted, `deselectNode` runs while focus is still in the toolbar, and the toolbar is never hidden afterwards.

| Test | What it checks |
|---|---|
| `committing alt text keeps the image selected` | Blurring the Alt field commits the text and leaves a NodeSelection on the image |
| `moving the caret out after editing alt text hides the toolbar` | After an alt edit, moving the caret into the next paragraph hides the toolbar |
| `the Link to Full Image toggle keeps the image selected` | A toolbar button commit leaves the image selected |
| `the toolbar follows the image when its attributes change` | `ImageNodeView.update` repositions the fixed toolbar, so a size or alignment change does not leave it floating over other content |
| `the toolbar follows the image when a new size finishes loading` | The `<img>` `load` event repositions it too, since a size button's new file changes the height only once it loads |
| `W and H keep showing the natural size after a size change on an image with no stored width` | `update()` fills the fields through `_fillImageDims`, the same fallback to the natural size the toolbar uses when it opens, instead of blanking them |
| `W and H update when the new size finishes loading` | The `<img>` `load` event refills them, since the new file's natural size is known only once it loads |
| `an alignment button keeps the image selected and the toolbar open` | Alignment keeps the NodeSelection, so row 2's alignment group and the image toolbar stay up; also covers `deselectNode`'s timer skipping an image reselected within 80 ms |

### `window.insertImage cursor placement` (14 tests)

`window.insertImage` used to leave the cursor inside the new figure's empty `<figcaption>`, so typing straight after an insert wrote caption text. It now inserts an empty paragraph after the image and puts the cursor there; the caption is left untouched and still clickable, so captioning is opt-in. All three insert paths share this function (toolbar insert, post-upload insert, Finder drop). Intended consequence: the saved WordPress HTML gains an empty `<p></p>` after the image block.

| Test | What it checks |
|---|---|
| `inserting into an empty document leaves the cursor in a paragraph below` | Baseline: cursor lands in a paragraph, not the caption |
| `inserting after existing text appends the paragraph after the image` | Existing content is preserved; the new paragraph follows the figure |
| `the caption is left empty and still holds the image attrs` | `figcaption` stays empty while `src`/`mediaId`/`alt` land on the image node |
| `three consecutive inserts stack in order with one trailing paragraph` | Consecutive inserts reuse the previous paragraph rather than stacking blank ones |
| `a multi-image drop saves one wp:image pair per image, in drop order` | Ids in drop order, two closing comments, no blank paragraph wedged between figures, save transform idempotent |
| `the saved figure carries no caption and no empty paragraph` | The new paragraph is a sibling *after* `<!-- /wp:image -->`, never inside the figure |
| `the paragraph below the image accepts typing` | Typed text lands in the paragraph, not the caption |
| `inserting with the cursor in an existing caption appends below, leaving the caption intact` | Inserting from inside a caption doesn't clobber that caption |
| `inserting while an image node is selected replaces it and still lands below` | Node-selection replace path also ends below the new image |
| `from a list item the image and its paragraph go after the list` | core/list-item holds only its text and a nested list, so the image and the caret's paragraph go after the whole list, as the block editor's inserter puts them |
| `inside a blockquote the image and its paragraph stay in the quote` | Insert stays scoped to the blockquote |
| `inside a table cell the image goes inline in that cell, as core cells hold text` | A cell gets an inline image in its paragraph, not an image block (run-log issue 10) |
| `from a code block the image lands after the block, leaving the code untouched` | Code block content is not mutated by the insert |
| `inside a footnote the insert is refused and the document is unchanged` | Footnote entries reject image insertion outright |

### `trailing paragraph after a block that holds no text` (9 tests)

`TrailingParagraph` keeps an empty paragraph after a body that ends in a block with nowhere to type past it, and `toWordPressHTML` strips it on save. The footnotes list is not body content, so both halves look at the last block before it.

| Test | What it checks |
|---|---|
| `a document ending in a table gains one` | An empty paragraph follows the table |
| `typing in it reaches the document, not the table` | Text typed at the end lands in that paragraph |
| `an image figure gains none — its caption is a text position already` | Images are not in `TRAILING_PARAGRAPH_AFTER` |
| `a document already ending in a paragraph gains nothing` | No second paragraph |
| `the added paragraph is stripped again on save` | No empty `<p>` or `wp:paragraph` in the save |
| `a loaded table followed only by the footnotes list gains one before the list` | The paragraph goes between the table and the footnotes list, so ↓ out of the last cell no longer lands in a footnote |
| `the paragraph added before the footnotes list is stripped again on save` | The strip skips a trailing `ol.wp-block-footnotes`, so no empty paragraph block is saved before the footnotes |
| `an empty paragraph the author wrote before the footnotes list is kept on save` | The strip removes only the paragraph the editor added after a table or image; an author's own empty `wp:paragraph` before the footnotes list stays |
| `a footnotes list stays last` | Guard: inserting a footnote still appends the list at the end |

### `inline images` (14 tests)

The block editor's inline image (its `core/image` rich-text format, `<img class="wp-image-N" style="width: Npx;" src alt>`), the `inlineImage` node (run-log issue 10). Gutenberg deletes an image block from a table cell on its next save, so a cell only ever holds this.

| Test | What it checks |
|---|---|
| `one in a table cell is kept byte for byte when another block is edited` | Attributes in source order, `style` untouched, no `/>` |
| `one in a paragraph of text stays in the paragraph` | The paragraph is no longer split around an image block |
| `an image alone in a paragraph still becomes an image block` | Classic `<p><img></p>` content is unchanged |
| `a script handler on one is not carried into the editor or the save` | The carrier's `on*` filter applies |
| `insertImage in a table cell inserts one as the block editor does, no wider than 150px` | `class`, `style`, `src`, `alt`, in Gutenberg's order and with its 150 px cap |
| `insertImage in a table cell keeps a narrower image at its own width` | |
| `one copied on its own, with no line around it, pastes into a cell as one` | ProseMirror serializes a lone inline image as a bare `<img data-quill-inline-image>`; the marker is enough to parse it back inline |
| `insertImage outside a table cell still inserts an image block` | |
| `insertImage in a table cell without a media id or width writes a 150px image and no wp-image class` | `<img style="width: 150px;" src alt="">`, with no `class` to point at a media item |
| `insertImage in a header cell inserts one there too` | A `tableHeader` cell takes the inline image the way a body cell does |
| `a linked one in a paragraph of text keeps its link` | `<a href><img></a>` inside text stays inline and comes back byte for byte after an edit |
| `a linked image alone in a paragraph still becomes an image block` | A paragraph holding only a linked image is still an image block, with no inline image left in a paragraph |
| `one in a list item of text and one in a heading stay inline` | The image sits in a paragraph inside the `<li>` and in the `<h3>` |
| `a javascript: source is dropped with the script handlers` | Neither `javascript:` nor `onerror` reaches the saved markup |

### `the inline image popover` (16 tests)

Clicking an inline image opens Width and Alternative text with Apply, as the block editor's inline image popover does. The Apply tests that name the block editor compare Quill's saved paragraph with core's own Apply, run by `Scripts/core-formats.js` through `@wordpress/rich-text` with `@wordpress/format-library` registered.

| Test | What it checks |
|---|---|
| `selecting one opens it with the width and alt text the image has` | The width is the `width:` declaration of `style`, as core reads it |
| `a style with more than a width shows only the width and keeps the rest on Apply` | `style="width:150px;height:100px"` shows 150, not 150100; Apply writes `width: 150px; height:100px;` and keeps the `height` declaration |
| `Apply stays off until a value changes` | Changing a value back turns it off again |
| `Apply writes what the block editor writes for a new width and alt text` | Existing `style` and `alt` replaced in place |
| `Apply writes what the block editor writes for a width on an image that had none` | `style` appended after the existing attributes |
| `Apply writes what the block editor writes for a cleared width` | `style=""`, as core writes it |
| `Apply writes what the block editor writes for cleared alt text` | `alt=""` |
| `the image stays selected after Apply` | The popover stays open on the updated image |
| `Escape closes it` | |
| `moving the caret off the image closes it` | |
| `Escape in the editor closes it and leaves the table the image is in` | Escape on a selected inline image in a table cell closes the popover; the image stays selected and the caret stays in the cell instead of leaving the table |
| `deleting the image closes it` | |
| `opening code view closes it` | |
| `the help link opens through Swift and does not navigate` | A click posts the W3C decision-tree URL to `openLink` and is `preventDefault`ed |
| `alt text with quotes and an ampersand is written as core writes it` | Matches `applyInlineImage` from `Scripts/core-formats.js` |
| `after Apply the popover shows the applied values and Apply is off again` | The fields keep the applied width and alt text; Apply is disabled |

### `find shortcut` (2 tests)

| Test | What it checks |
|---|---|
| `⌘F opens the find bar` | A `keydown` with `metaKey` opens it; Escape closes it |
| `⌃⌘F is left to the system and does not open it` | The handler ignores a press with `ctrlKey`, so the system's full-screen shortcut is not swallowed |

### `a press in the page gutter` (7 tests)

| Test | What it checks |
|---|---|
| `seats the caret at the nearest line instead of dropping focus` | A `mousedown` on `#editor-wrap` is prevented and the selection moves to the position `posAtCoords` reports for the click's y, with x clamped to the column |
| `a press on the editor container beside the column seats too` | The same for `#editor`, which is what a press beside the column hits |
| `aims at the text block on the clicked line, not the column edge` | In an indented block (a list item, a quote) x is clamped into the text block under the click, so `posAtCoords` returns that line instead of a container boundary |
| `Shift extends the selection from its anchor` | A Shift press keeps the anchor and moves the head |
| `a block whose anchor is "editor" is not mistaken for the container` | The container is matched by element, not by id |
| `a press on the editor itself is left alone` | A press inside `.ProseMirror` is not intercepted |
| `a secondary button is left alone` | Right-click in the gutter keeps its default |

### `the heading menu button` (4 tests)

| Test | What it checks |
|---|---|
| `a press opens the menu and a second press closes it` | `mousedown` on `#heading-button` toggles `#heading-menu` and `aria-expanded` |
| `the click that ends a mouse press does not toggle it back` | A `click` with `detail` 1 after the `mousedown` is ignored, so the menu does not open and close in one press |
| `a click with no mouse detail, as a keyboard activation sends, toggles it` | Space or Return on the focused button sends `click` with `detail` 0, which toggles the menu |
| `the press is cancelled so the editor keeps focus` | The `mousedown` is `preventDefault`ed |

### `Tiptap 3 migration: keys and clicks` (18 tests)

Characterization tests for the Tiptap 2 → 3 migration. The `doc()` values were read off Tiptap 2.27.3.

| Test | What it checks |
|---|---|
| `Delete at the end of a list item that has a nested list` | Same document as v2 (Tiptap 3's `ListKeymap` would change it; it stays off) |
| `Backspace at the start of a list item that follows a nested list` | Same document as v2 |
| `Delete at the end of a footnote entry leaves the list intact` | Same document as v2 |
| `⌘-click on a link posts openLink once and a plain click posts nothing` | Dispatches DOM `click` events: one `openLink` message with the click's default prevented, nothing for a plain click or a ⌘-click on a `#` link, no `window.open`, selection unchanged; `handleClick` with ⌘ (a press inside a selection) does not post a second time |
| `a typed URL followed by a space becomes a link` | Autolink fires as on v2 |
| `a URL pasted over selected text links that text` | Link-on-paste as on v2 |
| `Enter then Backspace in a footnote entry` | The footnote keyboard guard, nested once per `.extend()` layer on Tiptap 3, gives v2's two documents |
| `markdown input rules give the same document in every context` | `---` in a footnote now stays text (it split the footnotes list around a rule on v2 too; changed on purpose, cpoteet/Quill#24 bug 11). Eight input rules (`# `, `> `, `- `, `1. `, three backticks, `---`, `**b**`, backtick code) plus Backspace-undo of `- `, in a paragraph, list item, footnote entry and table cell, typed through `handleTextInput` |
| `Backspace at the start of a paragraph after a quote, then typing` | Joins into the quote as v2 did; Tiptap 3's Blockquote Backspace (which merged the text and put the caret after it) is off |
| `Backspace at the start of the second paragraph in a quote, then typing` | Joins the two paragraphs as v2 did, instead of splitting the quote |
| `Backspace at the start of a paragraph after a quote with a citation, then typing` | The paragraph joins the quote as a line before the citation, as it does with no citation. v2 joined it into the `cite`; this value was changed on purpose (cpoteet/Quill#24, bug 10) |
| `block Markdown rules never fire in a title, button, caption or citation` | `---`, `# `, `> `, `- `, `1. `, three backticks and `![a](b.png)` typed in a tab title, button, image caption, cite, accordion heading or details summary give the same document as typing the text plainly (`_noBlockRulesInLines`). They split the container or, in a caption, replaced the image with a heading or code block |
| `⌘⌥0 to ⌘⌥6 in a footnote leave the note alone` | Paragraph and Heading shortcuts get the footnote guard (`_noBlockKeysInFootnotes`); they emptied the note (cpoteet/Quill#24, bug 1). jsdom is not a Mac, so the test sends Ctrl as ProseMirror's Mod |
| `typing the next number below a lettered list continues that list` | `3. ` below `<ol type="a">` with two items joins it, as on v2 (Tiptap 3's rule joins only untyped lists); `4. ` there and `3. ` below a plain list behave as before |
| `Delete at the end of a list item whose nested item holds two paragraphs` | v2's document; Tiptap 3's `listItemBranchingDeleteKeymap` (which outdented the branch) is off |
| `Delete at the end of a list item whose nested item holds its own list` | v2's document and node selection |
| `Backspace at the start of a paragraph after a pullquote with a citation, then typing` | The line joins the pullquote before its citation, as in a quote, and saves as `<p>Q</p><p>XF</p><cite>Who</cite>` |
| `Backspace at the start of a heading, preformatted or code block after a pullquote with a citation` | Exact document and saved pullquote for each: the line joins the pullquote as a paragraph before the citation (`<p>XF</p>`, `<p>XP</p>`, `<p>XC</p>`, and a two-line code block's newline becomes `<br>`: `<p>XC<br>D</p>`), instead of splitting the pullquote in two around it. A pullquote is `paragraph+ cite?`, so `_intoQuoteBeforeCite` converts any line `canReplaceWith` refuses (`_asParagraph`) |

---


### `Backspace and Delete beside a block with no text select it first` (11 tests)

| Test | What it checks |
|---|---|
| `Backspace after a separator selects it, and a second Backspace deletes it` | `_selectTextlessBlock` (regression row 335) |
| `a first list item or quote line after a separator still lifts out on Backspace` | The depth guard, in `_edgeBackspace` only: on Backspace only a line directly beside the block selects it (Delete has no such guard, regression row 351) |
| `Delete before a separator selects it, and a second Delete deletes it without joining the lines` | The forward direction: the second Delete leaves `hello` and `after` as two paragraphs |
| `Delete at the end of a quote or list item before a separator selects it, and the second deletes it, outside` | From the last line of a one-line quote, a list item and a two-line quote, Delete selects the separator and the container is unchanged; the second Delete removes it outside the container (regression row 351) |
| `Delete at the end of a quote line that is not its last still joins the next line` | `one` + Delete in a two-line quote gives `onetwo`; the separator after the quote stays |
| `Delete at the end of a Group’s last line leaves the separator after it alone` | A Group is isolating, so `_cutAfter` stops at its edge: two Deletes at the end of its last line leave the Group and the separator after it exactly as loaded (regression row 351) |
| `Backspace or Delete on an empty line beside a separator removes the line and selects the separator` | From an empty line ProseMirror's own behaviour is kept: the line goes and the separator is selected, so no empty line is left behind (regression row 345) |
| `Backspace after a preserved block selects it` | A `gutenbergPassthrough` card is selected, not deleted |
| `Delete before a preserved block selects it` | The forward direction for a card |
| `typing over a selected preserved block starts a paragraph after it instead of replacing it` | `handleTextInput`: the card stays, the caret ends after the typed character in the new paragraph, and a second character goes on the same line (`xy`) |
| `typing over a selected separator still replaces it, as before` | Only a preserved block is protected; a selected separator is replaced by the typed text (regression row 345) |

Also new, in the one-line block-rules group: `block Markdown rules never fire in a table cell, and inline ones still do` (regression row 341); the `tableCell` rows of `markdown input rules give the same document in every context` now expect text.

## JS gallery tests (73 tests)

File: `Scripts/test-editor-gallery.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Tests load the real `editor.html` in jsdom and instantiate the live Tiptap editor via `window._tiptapEditor` — the same approach as the JS keyboard tests — because `galleryBlock`'s `parseHTML`/`renderHTML` can't be exercised through the pure `editor-transforms.js` helpers alone.

### `galleryBlock` — insert and render (6 tests)

| Test | What it checks |
|---|---|
| `inserting a galleryBlock renders wp-block-gallery figure with nested image figures` | Sheet-style insert (`images`/`columns`/`cropped`/`linkTo` attrs) reconstructs the correct DOM shape |
| `non-default sizeSlug is honored by the reconstruction render path` | Inserting with `sizeSlug: 'medium'` renders `class="wp-block-image size-medium"` on each nested image figure, not the `large` default |
| `linkTo media wraps each image in an anchor to its own url` | `linkTo: 'media'` wraps each `<img>` in `<a href>` pointing at its own URL |
| `linkTo media links to fullUrl (true original), not the display-size url` | Regression: when Size is a non-full display size, `linkTo: 'media'`'s anchor must link to `image.fullUrl` (the true original), not `image.url` (the smaller displayed image) |
| `linkTo media falls back to url when fullUrl is absent` | An `images[]` entry with no `fullUrl` field still produces a working anchor, linking to `url` |
| `cropped false omits is-cropped class` | `cropped: false` omits the `is-cropped` class from the rendered figure |

### `galleryBlock` — load (parseHTML) (4 tests)

| Test | What it checks |
|---|---|
| `loading real gallery HTML recovers images, columns, cropped, linkTo` | Parsing a real `figure.wp-block-gallery` recovers all structured attrs correctly, including `sizeSlug: 'large'` |
| `loading a gallery with a non-large size class recovers that sizeSlug` | A loaded gallery whose image figures have `size-medium` recovers `attrs.sizeSlug === 'medium'`, not the hardcoded default |
| `loading a gallery with images linked to media recovers linkTo=media` | Images already wrapped in `<a>` are recognized as `linkTo: 'media'` on load |
| `captures sourceHTML verbatim, including content the structured attrs do not model` | `sourceHTML` captures the original figure's `outerHTML` (e.g. a caption) that the structured attrs don't represent |

### `galleryBlock` — verbatim re-render (sourceHTML) (2 tests)

| Test | What it checks |
|---|---|
| `a loaded gallery with a caption re-renders with the caption intact` | `sourceHTML` is re-emitted unchanged, preserving captions and other unmodeled content |
| `sheet-inserted galleries (sourceHTML null) still use the reconstruction path` | Sheet-inserted galleries (`sourceHTML: null`) always reconstruct from structured attrs, never accidentally reuse a stale `sourceHTML` |

### `galleryBlock` — code-view round-trip (2 tests)

| Test | What it checks |
|---|---|
| `serialize via toWordPressHTML then re-parse preserves a sheet-inserted gallery` | Save → reload round-trip preserves images/columns/cropped/linkTo for a sheet-inserted gallery |
| `serialize then re-parse preserves a loaded, captioned gallery verbatim` | Save → reload round-trip preserves a caption on a loaded gallery via `sourceHTML` |

### `window.insertGallery` bridge function (4 tests)

| Test | What it checks |
|---|---|
| `inserts a galleryBlock from a JSON payload` | The Swift→JS bridge function parses a JSON payload and inserts a `galleryBlock` |
| `sizeSlug from the JSON payload propagates to node attrs, defaulting to large` | A `sizeSlug` key in the JSON payload reaches `node.attrs.sizeSlug`; an omitted key defaults to `'large'` |
| `ignores an empty images array` | An empty `images` array is a no-op — never inserts a gallery with zero images |
| `inserting at the end of the doc does not synthesize a trailing paragraph` | Confirms the caret-after-an-atom problem is solved purely via gap-cursor CSS, not doc-model surgery — the gallery stays the doc's last node and no phantom `<p></p>` leaks into saved HTML |

### Gap-cursor styling (1 test)

| Test | What it checks |
|---|---|
| `editor.html overrides the default gap-cursor widget to match the app caret` | Guards the CSS override (`.ProseMirror-gapcursor:after { border-left: 1.5px solid #007aff }`) that restyles Tiptap's built-in gap-cursor widget from its default black horizontal bar to the app's blue vertical caret |

### `galleryBlock` — per-image captions (8 tests)

Covers the per-image Alt text and Caption values the gallery sheet collects, as `renderHTML`'s reconstruction path emits them.

| Test | What it checks |
|---|---|
| `a non-empty caption renders as a wp-element-caption figcaption` | A `caption` on an `images[]` entry renders as `<figcaption class="wp-element-caption">` |
| `each caption lands inside its own image figure` | Two images, one captioned → the caption is inside the first image's figure and the second has no `<figcaption>` |
| `an omitted caption emits no figcaption at all` | An entry with no `caption` key emits no `<figcaption>`, not an empty one |
| `caption text containing markup is escaped, not injected` | Caption is written via `textContent`, never `innerHTML` — `<script>`/`<b>` in the caption is escaped, not parsed as markup |
| `the caption follows the anchor when linkTo is media` | With `linkTo: 'media'`, the figure's children are `<a>` then `<figcaption>`, matching Gutenberg's ordering |
| `each per-image alt lands on its own img, in order` | DOM-structural guard (replaces a weaker single-image check): three images with alts `['First alt', '', 'Third alt']` produce `<img>` alt attributes in that exact order, so alts can't be shifted onto the wrong image |
| `an omitted alt still emits an empty alt attribute` | An entry with no `alt` key still renders `alt=""` — WordPress markup always carries it, and a missing attribute is an accessibility regression |
| `alt text containing quotes and markup is escaped, not injected` | Alt comes straight from a `TextField`; `Bob & "Al" <b>bold</b>` round-trips as the literal attribute value with no element escaping out of the quoted value and nothing extra injected into the figure |

### `galleryBlock` — alt and caption round-trip (insert → save → re-parse) (4 tests)

Exercises the exact JSON payload `PostEditorView` builds from `GallerySelection` (one dict per image with `id`/`url`/`fullUrl`/`alt`/`caption`) through `window.insertGallery`, then out through `toWordPressHTML` and back in.

| Test | What it checks |
|---|---|
| `alt and caption from the JSON bridge payload reach the node attrs` | The Swift→JS bridge carries per-image `alt`/`caption` into `node.attrs.images`, including empty values and values containing quotes/markup |
| `alt and caption survive save and re-parse, per image and in order` | Save → reload preserves ids, alts and captions per image and in order — nothing is dropped, reordered, or double-escaped |
| `each caption is saved inside its own wp:image comment pair` | Each saved caption sits inside its own `<!-- wp:image -->`…`<!-- /wp:image -->` block; the captionless middle image's block contains no `<figcaption>` |
| `saving a captioned gallery is idempotent` | `toWordPressHTML` over its own output is byte-identical for a captioned gallery |

### `galleryBlock` — parsing captions from loaded galleries (3 tests)

| Test | What it checks |
|---|---|
| `a caption on a loaded image figure is extracted into node attrs` | `parseHTML` reads a loaded figure's `figcaption` back into `images[i].caption` via `textContent` |
| `an image with no figcaption parses to an empty caption` | A sibling image with no caption parses to `''`, not `undefined`/`null` |
| `a loaded gallery still re-renders verbatim from sourceHTML` | Extracting captions into attrs doesn't disturb the `sourceHTML` verbatim re-render path |

### `galleryBlock` — captions survive load → edit → save (2 tests)

Regression suite for the greedy-comment-strip class of bug (matrix row 91), re-run with captions present: every debounced save runs `toWordPressHTML(editor.getHTML())` over a loaded gallery's verbatim `sourceHTML`, and a `<figcaption>` adds another element between two adjacent `wp:image` comments.

| Test | What it checks |
|---|---|
| `both images and both captions are still there after an edit and save` | A two-image, fully-captioned loaded gallery plus a real intervening edit elsewhere in the doc → both image figures, both captions and both alts survive the save; the edit is asserted to have actually happened |
| `the edited save is idempotent — captions do not duplicate or drift` | Re-saving the edited output is byte-identical, with exactly two `<figcaption>`s and two `<!-- wp:image ` comments — no compounding on repeated saves |

---

### `galleryBlock` — default columns (1 test)

| Test | What it checks |
|---|---|
| `saving a columns-default gallery after an unrelated edit writes no column count` | Core's `columns-default` markup gets no `"columns":3` in its comment (a validator mismatch before) |

### `galleryBlock` — rebuilding a loaded gallery (11 tests)

Clearing `sourceHTML` (what an edit does) and saving must lose nothing the node was loaded with, script handlers included. jsdom never loads images, so whether a handler *runs* is proved only by the WebKit fixture check's script probes.

| Test | What it checks |
|---|---|
| `settings-gallery.html rebuilt from the node comes back byte for byte` | Per-image size, attachment and custom links, block-style class, formatted image caption, gallery caption, `alignwide` and `className` all rebuilt from node attrs |
| `gallery-block.html rebuilt from the node keeps every comment attribute` | An older Quill-written gallery: same `commentAttributes`, no validator problems |
| `a theme class on an image figure survives a rebuild` | `image-plain` rides on `extraClasses` |
| `an image with no media id keeps its url through a rebuild` | A hotlinked image |
| `attributes the node does not model survive a rebuild` | Core output with `linkTarget` (`target`/`rel`), a background colour, padding, an anchor and an image aspect ratio comes back byte for byte and validator-clean |
| `an unedited gallery keeps unmodelled attributes through an unrelated edit and save` | The `sourceHTML` path keeps an image `style` (moved to `data-quill-style` so the save pass splices it back) |
| `a script handler on a carried attribute is saved as WordPress wrote it` | `extraAttrs` round-trip byte for byte, handlers included |
| `a columns-default gallery keeps its default columns through a rebuild` | `columns: null` renders `columns-default` |
| `a loaded gallery keeps a script handler in its caption through a save` | The `sourceHTML` path, parsed through `inertGalleryMarkup`, is byte for byte |
| `the copy marker on a gallery copied inside Quill is not saved` | `data-pm-slice` is never carried as an extra attribute |
| `a rebuilt gallery keeps a script handler in its caption` | Caption markup is byte for byte |

### `galleryBlock` — editing (23 tests)

`window.editGallery` and the `replace` path of `window.insertGallery`, with `webkit.messageHandlers.insertGallery` stubbed.

| Test | What it checks |
|---|---|
| `editGallery posts the node attrs under edit` | Body is `{ edit }`, `linkTo` read from the carried comment (`attachment`) |
| `editGallery resolves each image link and size for a gallery inserted from the sheet` | A gallery inserted this session (no per-image `href`/`sizeSlug`) is sent with them resolved, so Keep Current Links cannot unlink it |
| `replace swaps the gallery in one undo step and clears sourceHTML` | One `setNodeMarkup`; one Cmd+Z restores the loaded gallery |
| `replace does nothing when the post changed while the sheet was open` | The document was reloaded: no insert, no replace |
| `a dropped replace reports gallery-gone so Swift can tell the user` | `insertGallery` returns `'gallery-gone'`; `EditorCoordinator` turns it into a toast |
| `an applied replace does not report gallery-gone` | A replace that lands reports no drop, so no toast |
| `replace still applies when the gallery only moved while the sheet was open` | The edited node is found by identity, not by its old position |
| `a columns-default gallery is sent with no column count and keeps it when none comes back` | `columns: null` round-trips byte for byte |
| `the toolbar Gallery button after a cancelled edit inserts instead of replacing` | The toolbar clears the remembered edit and posts `{}` |
| `inserting while a gallery card is selected adds a gallery after it instead of replacing it` | Insert goes after a node selection |
| `a replace payload without a remembered edit inserts nothing` | |
| `the replaced gallery keeps linkTo under Keep Current Links and its shared size` | `ids` dropped, `sizeSlug` kept in place |
| `a gallery sizeSlug added by an edit lands before align and className` | The example from cpoteet/Quill#8: a new key goes ahead of carried supports keys, as core writes it |
| `a carried gallery sizeSlug is dropped once the sizes are mixed` | |
| `an Update with nothing changed saves the gallery byte for byte` | Replace + save reproduces `settings-gallery.html` |
| `switching to Full Image keeps the comment keys in core order` | `linkTo`/`linkDestination` rewritten in place |
| `switching to Full Image drops carried link destinations` | No `attachment` survives |
| `the edited gallery saves byte-identically on a second save` | |
| `double-click on the card calls editGallery` | |
| `Return on a selected card calls editGallery` | And does not split or delete the card |
| `the card Edit link calls editGallery` | The `Edit` button in `.gallery-card-hint` |
| `double-clicking the card Edit link asks for the sheet once` | The second click and the dblclick on the link are ignored |
| `a new image sent with an attachment destination saves as an attachment link` | The `blockAttrs` Swift sends for it produce `"linkDestination":"attachment"`, not `custom` |

## JS container tests (758 tests)

File: `Scripts/test-editor-containers.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Tests load the real `editor.html` in jsdom and drive the live Tiptap editor through `window._tiptapEditor` — the same approach as the gallery, keyboard and passthrough suites. A container node's `parseHTML`/`renderHTML`, its priority against `gutenbergPassthrough`, and the toolbar controls that add and remove children can't be exercised through the pure `editor-transforms.js` helpers.

Five container blocks are covered end to end — **Columns**, **Details**, **Buttons**, **Accordion**, **Tabs** — plus **Pullquote** and **Preformatted**. Each block is checked on four concerns: insert, type into, parse from real WordPress markup, and save with correct `wp:` delimiters that do not stack across repeated saves. Beyond that, three cross-cutting groups: block-attribute carrying and ownership (Phase 5/6), editor-only chrome staying out of saved markup, and the click affordances on container rows.

**jsdom caveat:** every element reports a zeroed `getBoundingClientRect` and Ranges have no client rects, so the *geometry* half of the click-target work — hit-box size as rendered, which character a pointer lands on — is verified in a real browser, not here. What this suite asserts instead is the CSS rule text and the dispatched-event behavior.

### `columns block` (8 tests)

| Test | What it checks |
|---|---|
| `inserts the requested number of columns` | `window.insertColumns(3)` produces one `columnsBlock` with three children |
| `typing lands in the targeted column only` | Text goes into the first column; the second stays empty |
| `parses a real columns block from WordPress markup` | Comment-delimited `wp:columns`/`wp:column` markup parses to `columnsBlock` with two children |
| `saves with wp:columns and wp:column delimiters` | One `wp:columns` opener and one `wp:column` per column |
| `does not stack delimiters across repeated saves` | save → reload → save leaves exactly one `wp:columns` |
| `+Col adds a column to the block the cursor is in` | Pressing the real `[data-cmd="addColumnBlock"]` control takes two columns to three |
| `-Col removes the current column but never the last one` | `deleteColumnBlock` goes 2 → 1, then refuses to go lower |
| `passthrough does not claim a columns block` | Class-only `div.wp-block-columns` still parses as `columnsBlock`, not `gutenbergPassthrough` |

### `group boundaries` (3 tests)

`groupBlock` is `isolating`, for the same reason as the column nodes.

| Test | What it checks |
|---|---|
| `Backspace and Delete at a Group edge leave the Group whole` | Backspace at a Group's start and Delete at the end of the paragraph before it no longer unwrap the Group (losing its layout); Backspace in the paragraph after it and Delete at its end no longer pull that paragraph in; Backspace at a second Group's start no longer merges the two; a nested Group is no longer unwrapped |
| `Backspace between two paragraphs inside a Group still joins them` | Joins inside a Group are unchanged |
| `a list pasted into a Group holding only an empty paragraph stays in the Group, which keeps its layout` | An HTML list lands inside the Group, and the save still opens with the Group's `layout` |

### `column boundaries` (3 tests)

`columnBlock` and `columnsBlock` are `isolating`, so a replace never widens past them and joins never cross them.

| Test | What it checks |
|---|---|
| `a list pasted at the start of the first column stays in that column` | An HTML list pasted with the caret at the start of column 1 goes inside column 1; before, it replaced the column and landed above the columns block |
| `the same paste into a saved columns block keeps both columns and their widths` | `settings-columns.html`: one top-level block, two columns, and the save keeps both `width`s around the new list |
| `Backspace and Delete at a column edge leave both columns` | Backspace at column 2's start and Delete at column 1's end no longer merge the columns, Backspace at column 1's start after a paragraph no longer lifts its text out, and Backspace in the paragraph after the block no longer turns it into a third column |

### `details block` (6 tests)

| Test | What it checks |
|---|---|
| `inserts a summary and a body` | `insertDetails()` produces a `detailsBlock` whose first child is a `detailsSummary` |
| `parses WordPress details markup` | `wp:details`-delimited `<details class="wp-block-details">` parses to `detailsBlock` |
| `saves with wp:details delimiters` | The delimiter pair is emitted on save |
| `the caret lands in the empty summary` | `insertDetails()` from an empty paragraph leaves the selection in the `detailsSummary`, not the body |
| `inserting Details from a summary adds a sibling block and seats the caret in its summary` | A second `insertDetails()` with the caret in the first summary makes a second top-level `detailsBlock` after the first, not one nested in it |
| `summary text stays in the summary on save` | `<summary>Mine</summary>` survives as a summary rather than being hoisted into the body |

### `buttons block` (22 tests)

The Link mark also matches `a[href]`, so without a `contentElement` it claimed the button's own anchor: the label saved twice over, and a button with no href lost its label out of the block entirely. Most of this group exists to pin that fix and the link-picker behavior built on it.

| Test | What it checks |
|---|---|
| `inserts one button by default` | `insertButtons()` produces a `buttonsBlock` with one child |
| `parses WordPress buttons markup` | Real `wp-block-buttons`/`wp-block-button` markup parses to `buttonsBlock` |
| `preserves the button href on save` | A loaded button's `href` survives the save transform |
| `a button link with a script URL loses the URL but keeps its label` | A `java\tscript:` href on a button is dropped on load (the `isCarryableAttr` check), so it reaches neither the live editor nor the save; the label stays |
| `saves with wp:buttons and wp:button delimiters` | Both delimiter types are emitted |
| `a button emits exactly one anchor` | Regression: exactly one `<a>` in the output, with the full core class list and href intact |
| `a button with no href keeps its label inside the block` | Regression: the label stays inside `div.wp-block-button` and nothing leaks past the closing `wp:buttons` delimiter |
| `two buttons keep their own labels and order` | Two anchors, Alpha before Beta, each with its own href |
| `a typed button label survives a save and reload` | A typed label round-trips, and the second save is byte-identical to the first |
| `applyLink inside a button sets the node href, not a mark` | The link picker writes the node's `href` attribute; the label text carries no marks |
| `a linked button still emits exactly one anchor` | Linking via `applyLink` does not add a second bare anchor |
| `removeLink inside a button clears the href` | `href` becomes `null` and no `href=` appears in the save |
| `a button link survives a save and reload` | Output is stable and the node attribute is recovered on reload |
| `applyLink outside a button still applies a link mark` | Ordinary prose still gets a normal `<a href>` link mark |
| `the Buttons group Link control opens the link picker` | Pressing the real `[data-cmd="buttonLink"]` posts once to `showLinkPicker` with an empty href |
| `the Buttons group Link control seeds the picker with the current href` | An already-linked button opens the picker pre-filled |
| `the main toolbar link control opens the picker from inside a button` | The row-1 link control works inside a button too |
| `a linked button lights up both link controls` | Main and group controls both carry `.active` |
| `an unlinked button lights up neither` | Neither control is active |
| `the controls follow applyLink and removeLink` | Both light up on link and go dark on unlink |
| `the group control goes dark outside a button` | Linked prose lights the main control only |
| `the button label is plain text, not a link mark` | The label has no marks; the href lives on the node |

### `buttons toolbar controls` (1 test)

| Test | What it checks |
|---|---|
| `+Button adds a button and -Button never removes the last` | 1 → 2 → 1, then a further press is refused |

### `block inserts from a container title` (194 tests)

| Test | What it checks |
|---|---|
| `<insert> from an empty/a filled <title> goes after the whole container` (208 tests) | Each of the thirteen block inserts (Table, Image, Gallery, Tabs, Accordion, Buttons, Details, Separator, Preformatted, Pullquote, Columns, Markdown, Embed), from an empty and a filled accordion heading, tab title, button, details summary, quote citation, pullquote citation, pullquote text and image caption, leaves the container and its text unchanged and puts the new block straight after it. For a citation the container is the quote or pullquote, for a pullquote's text the pullquote (core/pullquote holds no inner blocks), for a caption the image (cpoteet/Quill#27) |
| `the caret lands in the new block, not the container it came from` | Tabs, Accordion and Columns inserted from a tab title put the caret in the new block's first panel, heading or column |
| `one-line Markdown from a title also goes after the container` | A single pasted Markdown paragraph lands after the container too, rather than splitting it |
| `Markdown from the middle of a citation goes after the quote and leaves the citation whole` | The issue's case: `## Heading` plus a paragraph from inside `Who` split the quote in two, a second quote holding `ho` (cpoteet/Quill#27) |
| `Markdown from the middle of an image caption keeps the image and its caption whole` | From inside a caption, Paste as Markdown split the image in two, or from an empty caption replaced it (cpoteet/Quill#27) |
| `<Tabs/Accordion/Columns> inserted mid-paragraph takes the caret into the new block` (3 tests) | Inserting in the middle of `abc` puts the caret in the new block, not in the split-off `bc` |
| `<Tabs/Accordion/Columns> inserted inside another … takes the caret into the inner one` (3 tests) | A container inserted inside one of its own kind gets the caret, not the outer one's first child |
| `one undo removes the insert and its landing paragraph` | The paragraph `_blockInsertChain` adds and the insert are one undo step |

### `block inserts from the middle of text` (52 tests)

| Test | What it checks |
|---|---|
| `<insert> from <host> goes after it and leaves its text whole` (48 tests) | Each block insert except Markdown, from the middle of a paragraph, the start of a paragraph, the middle of an H2 and the middle of a preformatted block, puts the new block straight after that block and leaves its text in one piece. ProseMirror split it at the caret, or put the block before it from the start of the line; the block editor's inserter adds after the selected block |
| `a block inserted with text selected keeps the text` | A selection inside the paragraph is not replaced by the insert |
| `the caret lands in the new block` | Text typed after Preformatted from mid-heading goes into the new block |
| `one undo restores the text as it was` | The insert and its landing paragraph are one undo step |
| `Paste as Markdown still goes in at the caret` | Paste as Markdown is a paste, so it still splits the paragraph at the caret |

### `block inserts from a table cell` (25 tests)

| Test | What it checks |
|---|---|
| `<insert> from a tableHeader/tableCell goes after the table` (22 tests) | Each block insert except Image and Markdown (Table, Gallery, Tabs, Accordion, Buttons, Details, Separator, Preformatted, Pullquote, Columns, Embed), from a header cell and a body cell, leaves the table and its text unchanged and puts the new block straight after it, as the block editor's inserter does; a gallery or embed in a cell is deleted by core's next save |
| `the caret lands in the new block, not the cell it came from` | Tabs, Accordion and Columns inserted from a cell put the caret in the new block's first panel, heading or column |
| `a gallery inserted with an inline image selected in a cell goes after the table` | A node-selected inline image in a cell does not take the gallery into the cell |
| `Paste as Markdown stays in the cell` | Markdown pasted in a cell is still inserted at the caret |

### `block inserts from a list item` (76 tests)

core/list-item holds its own text and a nested core/list, never another block, so the block editor's inserter adds a block after the whole list. WordPress's validator accepts other blocks inside a list item, but anything but an image becomes part of the item's rich text, which the block editor flattens when it is edited.

| Test | What it checks |
|---|---|
| `<insert> from <a list item> goes after the whole list` (72 tests) | Each block insert except Markdown, from an empty and a filled bullet, a numbered item, the first of two items and an empty and a filled nested item, leaves the outermost list and its text unchanged and puts the new block straight after it |
| `Paste as Markdown of a list from a list item nests the list, which a list item may hold` | Markdown that is only lists stays in the item as a nested list |
| `Paste as Markdown of anything else from a list item goes after the list` | A heading and a paragraph pasted from a nested item go after the outermost list |
| `the caret lands in the new block` | Typing after a Preformatted insert from a list item goes into the new block, not the item |
| `from a list inside a quote or a column the block goes after that list and stays in the container` | `_outerListDepth` stops at the quote or column: the new block follows the outermost list inside it, nested lists included, and the text after it stays put |

### `the embed card names its provider` (6 tests)

Inserting a URL from the embed field gives a card whose `.embed-card-provider` label names the provider.

| Test | What it checks |
|---|---|
| `https://www.youtube.com/watch?v=abc reads YouTube embed` | |
| `https://vimeo.com/123 reads Vimeo embed` | |
| `https://x.com/user/status/1 reads Twitter embed` | |
| `https://soundcloud.com/a/b reads SoundCloud embed` | |
| `https://www.tiktok.com/@a/video/1 reads TikTok embed` | |
| `a site Quill has no provider for reads Embed` | `https://example.com/post` gets the plain label `Embed` |

### `accordion block` (7 tests)

| Test | What it checks |
|---|---|
| `inserts one item with a heading and a panel` | `accordionBlock > accordionItem > accordionHeading + accordionPanel` |
| `typing right after insert goes into the heading` | `insertAccordion` leaves the caret in the empty heading, not the panel |
| `inserting from an existing empty heading leaves that accordion untouched` | With the caret in an accordion's heading, the new accordion goes after it rather than splitting it, and the caret moves to the new heading |
| `parses the real accordion fixture` | `fixtures/accordion-block.html` becomes one `accordionBlock` with two items |
| `heading text round-trips` | The fixture's heading text survives a save |
| `saves with all four delimiter types` | `wp:accordion`, `wp:accordion-item`, `wp:accordion-heading`, `wp:accordion-panel` |
| `does not stack delimiters across repeated saves` | The second save is byte-identical, with exactly one `wp:accordion` opener despite its `{"autoclose":true}` attributes |

### `accordion toolbar controls` (1 test)

| Test | What it checks |
|---|---|
| `+Item adds a section and -Item never removes the last` | 1 → 2 → 1, then a further press is refused |

### `adding an item moves the caret into it` (5 tests)

| Test | What it checks |
|---|---|
| `+Col puts the caret in the new column` | The caret lands in the third column |
| `+Item puts the caret in the new section title` | The caret lands in the second item's accordion heading |
| `+Button puts the caret in the new button` | The caret lands in the second button |
| `+Tab puts the caret in the new tab panel` | The caret lands in the third panel, which also makes that tab the visible one |
| `+Tab puts the caret in the new tab panel when a paragraph follows the tabs` | The panel's insert position is mapped with left association; mapped rightward it lands past the new panel and the caret jumps to the paragraph below |

### `tabs block` (7 tests)

Real WP 7.1 structure is `tabs > tab-list` (a button per tab) `+ tab-panels > tab-panel`. The label is stored twice — as the button's text and as each panel's `label` attribute — so the save transform reads it back off the button to keep the two in sync.

| Test | What it checks |
|---|---|
| `inserts the requested number of tabs` | `tabsBlock > tabList + tabPanels`, each with the requested child count |
| `parses the real fixture into editable nodes` | Tab button text and panel body text land in the right nodes |
| `round-trips the fixture through the save transform` | `wp:tabs`, `wp:tab-list`, `wp:tab-panels`, one `wp:tab-panel` per panel, and the `<button type="button" role="tab">` shape |
| `a panel label follows its tab button text` | Each `wp:tab-panel` delimiter carries the `label` read off its own button |
| `does not stack delimiters across repeated saves` | One `wp:tabs`, two `wp:tab-panel` after a reload-and-resave |
| `passthrough does not claim a tabs block` | The fixture parses as `tabsBlock` |

### `tabs toolbar controls` (2 tests)

| Test | What it checks |
|---|---|
| `+Tab adds a button and a panel together` | Both the tab list and the panel list grow to three — they can never drift out of step |
| `-Tab removes the pair and never the last tab` | Both drop to one, then a further press is refused |

### `insert menu` (15 tests)

| Test | What it checks |
|---|---|
| `the toolbar exposes an insert button` | `#insert-button` exists |
| `the menu lists every container block` | columns, accordion, tabs, details and buttons all present as `[data-insert]` items |
| `clicking a menu item inserts that block` | Clicking the Details item produces a `detailsBlock` |
| `clicking a menu item label inserts that block` | The label lives in a span, so a real pointer lands on the span rather than the button the previous test clicks |
| `every menu item uses the heading menu label typography` | All nine items carry a `.heading-menu-label` span |
| `the insert button is a labelled pill like the heading dropdown` | A text label plus exactly one chevron SVG — no icon glyph |
| `<preformatted/pullquote> from the menu goes after a heading and leaves it a heading` (2 tests) | With the caret at the end of an H2, the menu item adds an empty block after it and puts the caret inside; the H2 keeps its level and text. They used to convert the block under the caret (`setNode` / `wrapIn`) |
| `<preformatted/pullquote> from the menu replaces an empty paragraph` (2 tests) | From an empty paragraph the new block takes its place, as the block editor's inserter does |
| `<preformatted/pullquote> is refused inside a footnote` (2 tests) | `insertPreformatted` / `insertPullquote` return false in a footnote body and insert nothing |
| `the menu closes after an insertion` | The `visible` class is dropped once a block is inserted |

### `contextual toolbar row` (13 tests)

| Test | What it checks |
|---|---|
| `every contextual group lives in row 2, not the main toolbar` | All eight groups (blockquote, table, columns, buttons, accordion, details, tabs, image-align) are children of `#toolbar-row2` |
| `the row is hidden in ordinary prose` | Not visible, and no group is shown |
| `the row appears for a container and names only that group` | An accordion shows `accordion-controls` and nothing else |
| `the row disappears again when the cursor leaves` | Moving to a paragraph hides the row |
| `a load leaves the heading indicator neutral even when the post opens on a heading` | `_clearToolbarContext` resets the heading indicator to `P` on load — the one part of the reset row 2 cannot see |
| `placing the caret in that heading restores the indicator` | The same indicator reads `H2` and lights up once the caret is inside the heading |
| `nested containers show both groups at once` | A button inside a column reveals both `buttons-controls` and `columns-controls` |
| `the main toolbar keeps the groups that are not cursor-contextual` | The AI group and the insert menu stay in row 1 |

### `pullquote and preformatted` (7 tests)

| Test | What it checks |
|---|---|
| `setPullquote produces a pullquote node` | The command creates a real node, not a styled blockquote |
| `a pullquote saves with wp:pullquote delimiters` | The delimiter pair is emitted |
| `setPreformatted produces a preformatted node` | The command creates a `preformatted` node |
| `preformatted saves with wp:preformatted delimiters` | The delimiter pair is emitted |
| `a pullquote holds only paragraphs and an optional cite` | The schema is `paragraph+ cite?`, so paste and drop cannot put a Preformatted, heading or quote inside one either |
| `a pullquote an older Quill saved with a block inside keeps its bytes through an edit` | A pullquote holding a Preformatted and a citation loads as a card and saves byte for byte after an edit elsewhere |
| `a pullquote is not claimed by passthrough` | `figure.wp-block-pullquote` reaches its own node |

### `pullquote and preformatted round-trips` (5 tests)

| Test | What it checks |
|---|---|
| `a pullquote wraps its content in exactly one blockquote` | `figure > blockquote > p`/`cite` with no doubled blockquote |
| `a pullquote is not stamped with wp-block-quote` | Regression: pullquotes used to be silently rewritten as quotes |
| `repeated save cycles do not grow the pullquote` | Three further load/save cycles stay byte-identical |
| `preformatted is not stamped with wp-block-code` | The two blocks stay distinct |
| `preformatted keeps its whitespace through a save cycle` | Leading indentation survives and the second save matches the first |

### `the Quote button transforms the way WordPress does` (25 tests)

WordPress is the oracle: `wp-validator.js`'s `transformed(html, 'core/quote')` runs the block editor's own Transform to Quote (`switchToBlockType`) and serializes the result.

| Test | What it checks |
|---|---|
| `every pullquote fixture is one WordPress accepts` | The ten pullquote sources below pass core's validator, so a mismatch is Quill's, not the fixture's |
| `Quote from a <name> pullquote's <paragraph/cite> saves what WordPress's transform saves` (12 tests) | Plain, cited, a line break, `align` + `fontSize`, an `id`, padding, preset colour + custom class (both dropped, as core drops them), custom text/background/link colours, a gradient and a border, with the caret in the text and in the citation: the pullquote becomes a quote holding its paragraphs and citation, saved byte for byte as core's `from: core/pullquote` transform saves it |
| `the caret stays in the text it was in` | The conversion keeps the selection |
| `Quote from a pullquote inside a quote converts the pullquote and keeps the outer quote` | The nearest quote decides; the outer quote is not lifted |
| `a pullquote inserted in a quote stays in it and saves as WordPress accepts` | core/quote takes any inner block, so Insert ▸ Pullquote nests; the save validates and reloads byte for byte |
| `Quote from a <flat/nested/ordered> list wraps the whole list, as WordPress's transform does` (3 tests) | From any item, nested ones included, the outermost list goes inside a new quote, saved as core's wildcard transform saves it |
| `Quote in a quote with a citation lifts every block out and drops the citation` | Toggling off lifts the whole quote, not just the caret's block |
| `Quote twice on a list gives the list back` | Wrapping and unwrapping a nested list round-trips byte for byte |
| `Quote from a list inside a quote still lifts it out of the quote` | A list's items cannot leave their list, so the quote's content is lifted as a whole |
| `a selection from a <list item/pullquote> into the next paragraph wraps both in one quote` (2 tests) | A selection running past the pullquote or list is core's multi-block wrap, so `toggleBlockquote` still takes it |
| `⌘⇧B is the Quote button` | The shortcut converts a pullquote too; Tiptap's own binding was a bare `toggleBlockquote()` |

### `block attributes survive an edit` (3 tests)

| Test | What it checks |
|---|---|
| `accordion autoclose survives an edit` | `{"autoclose":true}` is still in the delimiter after typing |
| `a column width survives an edit` | `{"width":"33.33%"}` survives, though Quill has no width UI at all |
| `an attribute Quill does not model is still preserved` | `{"metadata":{"name":"FAQ"}}` comes back untouched |

### `the attribute carrier never reaches saved HTML` (8 tests)

Two tests per fixture, over `accordion-block.html`, `tabs-block.html`, `gallery-block.html` and `post-17780.html`.

| Test | What it checks |
|---|---|
| `<fixture> round-trips byte-identically with no edit` | `window.setContent` → `window.getContent` returns the file unchanged — the full editor path, not just the transform |
| `<fixture> leaks no carrier attribute after an edit` | `data-quill-block-attrs`, the internal carrier for delimiter attributes, never appears in saved output |

### `accordion autoclose is a real attribute` (5 tests)

WordPress writes `autoclose` only into the block comment — verified against core's `accordion/save.jsx`, which emits no DOM attribute for it — so the carrier is the only copy on load and `data-autoclose` is Quill-internal.

| Test | What it checks |
|---|---|
| `autoclose is parsed from the block comment, not data-autoclose` | The node attribute is `true` after loading comment-only markup |
| `autoclose renders into the editor DOM so attrsFrom can read it` | `data-autoclose` appears in the editor's own HTML |
| `toggling autoclose off clears the node attribute` | The toggle command sets it `false` |
| `toggling autoclose on sets the node attribute` | A freshly inserted accordion starts `false` and toggles to `true` |
| `data-autoclose never reaches saved HTML` | The internal attribute is stripped while the delimiter keeps `{"autoclose":true}` |

### `details showContent is a real attribute` (7 tests)

The opposite case to autoclose: core's `details/save.jsx` renders `open={showContent}`, so `open` is real saved markup and must survive.

| Test | What it checks |
|---|---|
| `showContent is parsed from the block comment` | Comment-only markup sets the node attribute |
| `showContent is parsed from the open attribute WordPress saves` | Markup as WordPress actually writes it also sets it |
| `showContent renders open into the editor DOM so attrsFrom can read it` | `<details open>` in the editor's HTML |
| `toggling showContent off clears the node attribute` | The toggle command sets it `false` |
| `toggling showContent on sets the node attribute` | A freshly inserted details block starts `false` and toggles to `true` |
| `open stays in saved HTML when showContent is true` | Both the `open` attribute and the delimiter attribute are written |
| `no open attribute is saved once showContent is turned off` | Turning it off removes `open` from the markup |

### `attribute toggles in the contextual toolbar` (3 tests)

| Test | What it checks |
|---|---|
| `the autoclose button flips the accordion attribute` | Pressing the real control toggles the node attribute both ways |
| `the open button flips the details attribute` | Same for details |
| `each control group is revealed only inside its own block` | Accordion controls show and details controls hide inside an accordion, and vice versa |

### `a descriptor owns its declared attributes` (4 tests)

The carrier preserves every attribute the delimiter held, which is what keeps unmodeled attributes safe — but it also means `attrsFrom` returning `{}` can't be told apart from "this block has no such attribute". A descriptor names the keys it owns; those are dropped from the carrier before the DOM values merge.

| Test | What it checks |
|---|---|
| `turning off an owned attribute removes it from the saved delimiter` | `autoclose` disappears entirely rather than sticking at its loaded value |
| `an unowned attribute is still preserved when an owned one changes` | `showContent` goes, `metadata` stays |
| `turning an owned attribute back on restores it` | The delimiter comes back with `{"autoclose":true}` |
| `a column width is not owned and survives an edit` | `columnBlock` deliberately does not own `width` — Quill has no UI for it, so the carried value is the only copy |

### `editor chrome stays out of saved markup` (13 tests)

Accordion, tabs and details carry editor-only chrome: a forced-open `<details>`, a collapsed-for-preview class, the active tab. All of it is applied as ProseMirror decorations, which live outside the document — this group is the guard that none of it can reach a save.

| Test | What it checks |
|---|---|
| `a details block is open in the DOM even when showContent is false` | Forced open so the body stays editable, with no `open` in the save |
| `showContent true still saves the open attribute` | The real attribute is not suppressed along with the chrome |
| `collapsing an accordion item changes the DOM and not the document` | The DOM gains `is-collapsed`; the save is byte-identical to before |
| `collapsing an item from its header moves a caret in its panel up to the title` | A press on the header with the caret in the item's panel collapses the item and moves the caret to the `accordionHeading`, so the caret is never left in the hidden panel |
| `collapsing is a toggle` | A second press clears it |
| `collapsing one item leaves its sibling expanded` | Collapse is per-item |
| `a details block collapses for preview the same way` | Stays `open` in the DOM — CSS does the hiding — and `is-collapsed` never saves |
| `the first tab is active when the cursor is elsewhere` | Default active tab with the cursor outside the block |
| `putting the cursor in a tab panel activates that tab` | Button and panel both gain `is-active-tab`; the sibling panel does not |
| `putting the cursor in a tab label activates that tab` | Same from the tab-list side |
| `the active tab class never reaches saved markup` | No `is-active-tab` in the output |
| `an accordion survives collapse, edit and save without losing an item` | Both items and the edit are present, with no chrome classes |
| `code, preformatted and inline code opt out of smart quotes in the DOM only` | The code block and Preformatted carry `spellcheck="false"` as a node decoration, inline code text sits in a `spellcheck="false"` span, a plain paragraph has none, and nothing reaches the save. WebKit skips smart quotes and dashes inside `spellcheck="false"` |

### `accordion headings match current core save markup` (9 tests)

Quill's heading markup was copied from `post-17780.html`, which an older WordPress wrote. Current `core/accordion-heading` emits `has-icon` classes and a `+` icon span and never emits `wp-block-heading`, so the old shape matched no registered save or deprecation and Gutenberg rejected every accordion Quill saved. Expected markup was verified against the live site's own bundled `block-library.js` (`showIcon` defaults true, `iconPosition` defaults right).

| Test | What it checks |
|---|---|
| `an accordion Quill inserts saves the heading exactly as core writes it` | Exact class set, button `type`/`class`, title-then-icon child order, and an `aria-hidden` `+` icon span |
| `wp-block-heading is never emitted` | The class core dropped is not written |
| `an old-format heading is upgraded on an edited save` | Loading old markup and typing produces current markup |
| `showIcon false in the block comment suppresses the icon and its classes` | No `has-icon*` classes, no icon span, title text kept |
| `iconPosition left puts the icon before the title, as core does` | `has-icon-left` and icon-then-title child order |
| `saving a showIcon-false accordion twice is idempotent` | The second save matches the first |
| `showIcon false is recovered from the markup when the comment is gone` | An in-editor copy/paste re-parses rendered markup with no delimiter, so the `has-icon` class is the only surviving copy of the setting |
| `the icon span is not typed into and the title still takes the text` | Typing lands in the title span; the icon keeps its `+` |
| `the editor hides the icon span so the ::after affordance still reads` | The stylesheet sets `display: none` on the icon span inside the editor |

### `container rows read as clickable` (10 tests)

The toggle used to be a narrow hit zone — the right 32px of an accordion header, the left 22px of a details summary — with no cursor affordance, so nothing about the row said it could be clicked. The whole row is the target now, with the row's own text as the one exception so a title can still be typed into.

| Test | What it checks |
|---|---|
| `the accordion row cursor sits on the toggle button, which covers the row` | The toggle rule sets `cursor: pointer` and not `text` |
| `the accordion title keeps a text cursor, because clicking it types` | The title span rule sets `cursor: text` |
| `only the details arrow is a pointer target, not the summary text` | `summary::before` is `pointer`; `summary` itself is `text` |
| `the details arrow box is big enough to hit` | At least 22px square, and drawn with `mask` rather than `clip-path` — a clipped box is hit-tested only where it paints, so the pointer appeared over the triangle alone |
| `an accordion header has no hover tint` | No `:hover` background rule |
| `tab labels are pointer targets` | `button[role="tab"]` is `pointer`, not `text` |
| `pressing an accordion header row collapses the item` | A real `mousedown` on the header collapses it |
| `pressing the details arrow collapses it` | A real `mousedown` on the summary collapses the block |
| `pressing a header row with an empty title places the caret instead of collapsing` | An empty title has no text to aim at, so the row must yield the click or a new accordion could never be named |
| `collapse state still never reaches saved markup` | A press-driven collapse leaves no `is-collapsed` in the save |

### `empty titles show a hint` (17 tests)

An accordion heading, details summary or tab title with no text is zero-width, so there is nothing to click and nothing to see. The hint is a node decoration plus CSS, never text in the document.

| Test | What it checks |
|---|---|
| `a freshly inserted accordion marks its own title as untitled` | The `is-untitled` decoration |
| `a freshly inserted details marks its own title as untitled` | |
| `an emptied tab title is marked as untitled` | Deleting a tab's title marks it `is-untitled`, and the CSS draws 'Tab title' |
| `a tab title is edited as a span and still saved as a button` | The live tab titles are `<span role="tab">`; the saved markup still has `<button type="button" role="tab">` (WebKit left a stale caret in an editable button) |
| `a loaded title with text is not marked` | |
| `typing a title clears the mark and an empty one brings it back` | |
| `every empty title in a multi-item accordion is marked, not just the focused one` | |
| `the mark is decoration only and never reaches saved markup` | |
| `the hint is drawn in CSS, never inserted into the document` | A widget decoration next to the caret makes WebKit drop every keystroke, so the hint has to be CSS |
| `the hint names each block` | |
| `the hint cannot swallow the click that would place the caret in it` | |
| `the hint is out of flow, so an untitled row is no taller` | |
| `the hint is legible in dark mode too` | |
| `the details status badge is drawn on the box, not the summary` | |
| `pressing an untitled accordion row seats the caret in the title, not the panel` | The deferred caret placement an untitled row needs |
| `pressing an untitled details summary seats the caret in the summary` | |
| `the details arrow still collapses an untitled details` | |

### `delete block control` (3 tests), `a selected separator` (14 tests) and `an image` (8 tests)

The ✕ button, ⌘⇧⌫ and the block selection all resolve through one list, `DELETABLE_BLOCKS`, so teaching Quill a new container gives it all three gestures at once. The separator is the awkward case: it is a leaf, so it is reachable only through the node selection, not the ancestor walk every other container uses. An image is reached both ways: selected, through the node selection, and with the caret in its caption, through the walk.

| Test | What it checks |
|---|---|
| `the ✕ deletes a ${label} block` / `the ✕ is offered inside a ${label} block` | Generated per deletable type |
| `the ✕ is hidden in ordinary body text` | |
| `offers the ✕, named as a separator` / `is removed by the ✕` / `is removed by ⌘⇧⌫ too` | The separator through both gestures |
| `leaves the surrounding paragraphs alone` | |
| `selected, offers the ✕, named as an image` / `selected, is removed by the ✕ and leaves its neighbours alone` / `selected, is removed by ⌘⇧⌫ too` | The image through both gestures, from a node selection |
| `with the caret in its caption, the ✕ removes the image` | The caption reaches the image through the ancestor walk |
| `Esc in its caption moves the caret out, below the image` | Esc leaves the image the way it leaves a container, and keeps it |
| `Esc in a caption lands in a new paragraph, not the next image's caption` / `Esc in a caption inside a quote does not move into the citation` / `Esc from a container lands in a new paragraph, not a caption after it` | Esc reuses only an ordinary textblock after the block, never one in `_LINE_TEXTBLOCKS` (a caption, citation or title) |
| `the ✕ stays hidden with the caret merely next to one` | |
| `the table group no longer carries its own delete button` | One control, not one per block type |
| `a nested block is removed before the one holding it` | Innermost first |
| `the cursor lands in the block after the deleted one` / `…falls back to the block before when nothing follows` | |
| `deleting the only block leaves an empty paragraph to type in` | |
| `⌘⇧⌫ removes the block the cursor is in` / `…leaves ordinary body text alone` | |
| `the minus buttons still refuse to remove the last part` | A columns block cannot be emptied of columns |

### `leaving a container block` (36 tests)

Esc and double-Enter are the two ways out of a container. Both resolve through the same list as the delete gesture, so every container behaves the same way — and the behaviours deliberately left alone (table Enter, mid-panel splits, preformatted line breaks) are pinned so a future change has to be deliberate.

| Test | What it checks |
|---|---|
| `Esc leaves a tab panel / a column / a table / a preformatted block / a details body / a blockquote / a code block` | One test per container |
| `Esc leaves the first tab panel, not just the last` | |
| `Esc leaves a column without breaking the columns block apart` | |
| `Esc makes the paragraph to land in when the block is last` / `…reuses the paragraph already below instead of stacking a blank one` | |
| `Esc steps out one container at a time when nested` | |
| `Esc does nothing in ordinary body text` | |
| `Esc closes an open menu rather than leaving the block` | The editor keymap runs before the document-level listeners that close menus, so the menu case has to be handled explicitly |
| `Enter twice leaves the first tab panel / a column / a details body / an accordion panel / a pullquote` | |
| `Enter twice still lifts out of a blockquote` / `three Enters still leave a code block` | Pre-existing behaviour, unchanged |
| `Enter on an empty last line leaves the container for a new line, never the block after it` | A quote or details body before a heading or code block: the caret lands in a new empty paragraph after the container, and an empty paragraph already there is reused (cpoteet/Quill#24, bug 5). Esc still lands in the next textblock |
| `Enter on a panel's only empty paragraph leaves without emptying it` | |
| `Enter on an empty line mid-column adds a line, never a column` / `…mid-panel adds a line, never a tab panel` | The base keymap's `liftEmptyBlock` would split the column or tab panel at the caret |
| `Enter on an empty last bullet in a column ends the list, not the column` / `…in a quote ends the list, not the quote` | A paragraph in a list item is left to the list keymap |
| `Enter in a button with text still makes a new button` / `Enter twice leaves a Buttons block, dropping the empty button` / `Enter in an empty middle button splits the Buttons block around a paragraph` / `Enter in the only button, empty, turns the Buttons block into a paragraph` | Core's button `useEnter`: an empty button gives way to a paragraph |
| `Enter in a table cell still just adds a paragraph` / `Enter mid-panel still splits the paragraph normally` | Deliberately left alone |
| `Enter in a preformatted block adds a line, not a paragraph` / `three Enters leave a preformatted block, trailing blank lines trimmed` | |
| `Enter in a pullquote makes a paragraph, never a citation` | |
| `three Enters at the end of a preformatted block leave it for a new line, never the block after it` | The lift-out on two trailing newlines makes a new paragraph before a heading, a code block or a line with text, and reuses only an empty paragraph |

### `citation control` (9 tests)

| Test | What it checks |
|---|---|
| `the control reads Cite rather than showing an icon` | |
| `the control is offered inside a pullquote` / `it still adds and removes a blockquote citation` | One control, both quote blocks |
| `it adds a citation to a pullquote` / `it removes a pullquote citation again` | |
| `the caret lands in the pullquote citation ready to type` | |
| `a pullquote citation saves inside the blockquote` | Where core puts it |
| `Enter in a pullquote citation leaves the pullquote` | |
| `the control stays hidden in ordinary body text` | |

### `the table figure, its classes and its caption` (8 tests)

| Test | What it checks |
|---|---|
| `the caption stays inside the figure rather than becoming a paragraph` | |
| `the figure keeps the style class core put on it` / `the class never lands on the inner table` | |
| `the block comment keeps both of its attributes` / `the caption never reaches the delimiter` | The caption is markup, not a block attribute |
| `a table with no caption gains no empty figcaption` | |
| `a classic bare table saves as a core/table figure with fixed layout off` | |
| `a bare fixed-layout table keeps the class on the table, not the figure` | |

### `table row sections` (8 tests)

A table's `<thead>`/`<tfoot>` are document structure, not a setting, so they are hand-written rather than derived from the settings registry.

| Test | What it checks |
|---|---|
| `a loaded footer row comes back in a tfoot` | |
| `head, body and foot come back in core's own order` | |
| `the body keeps only its own rows` | |
| `the whole fixture round-trips byte-identically through an edit` / `it is idempotent across a second cycle` | |
| `a classic all-th first row is still promoted to a thead` | |
| `a picker-inserted table saves a thead and a tbody` | |
| `RECORDED LIMIT: sections plus a colspan gain a phantom cell` | Asserts the known upstream limit, so a future fix fails this test and points at the note below |

### `header and footer section toggles` (12 tests)

| Test | What it checks |
|---|---|
| `both toggles live in the table controls` / `they are hidden outside a table` | |
| `they reflect the sections a loaded table has` / `a table Quill inserted reads as header-on, footer-off` | |
| `turning the footer on adds a tfoot row of the right width` / `turning it off again removes the row` | |
| `turning the header off drops the thead` / `turning it back on adds a header row of th cells` | |
| `adding a footer does not demote an implicit header row` | |
| `the header toggle still reads as on once a footer exists` | |
| `pressing Header with a footer present never makes a second header row` | |
| `the last remaining row is never removed` | |

### `the table style toggle` (5 tests) and `the footer row reads as a footer` (4 tests)

| Test | What it checks |
|---|---|
| `it is labelled with the style it turns on` / `it reflects a loaded style` | The stripes style |
| `turning it off strips the class and the comment attribute` / `turning it on writes both halves back` | Both halves, or Gutenberg invalidates the block |
| `the block class is never mistaken for a style` | |
| `a foot row carries a marker the CSS can reach` / `the marker never reaches saved markup` | |
| `it is tinted like the header row, in both themes` / `a heavier top border separates it from the body` | Editor preview only |

### `group block` (22 tests)

| Test | What it checks |
|---|---|
| `a plain group loads as a groupBlock holding its blocks` / `a group with a list loads its list too` | |
| `a group that opens draws no locked card` | |
| `a section group keeps its tag` | `tagName` is read from the element |
| `<fixture> saves back unchanged before any edit` / `… after an edit inside a group` (10 tests) | Every `settings-group*.html`, byte for byte, after typing and deleting one character inside a Group |
| `pasting Quill's own copy of a group yields a groupBlock` | |
| `an outside div group is kept by the paste cleaner and pastes as a groupBlock` | Pasted between paragraphs: a lone container pasted into an empty paragraph is opened into it by ProseMirror, as any container is |
| `an outside section group still flattens to its contents` | `cleanPastedHTML` keeps only `div` wrappers |
| `pasting Quill's own copy of a locked group keeps it a card` | A copy of a class-only Group holding a `<video>` pastes back as one `gutenbergPassthrough` with its markup byte for byte, not a `groupBlock` |
| `a paste does not make the next load open a group that has no comments` | After an outside div Group is pasted as a `groupBlock`, a comment-less Group loaded next is still a byte-exact card |
| `a group whose comments are present opens even when its markup came from a code view edit` | Editing `settings-group.html` in code view and leaving it reloads as a `groupBlock` |
| `the corpus runner reports a card count, zero for every group that opens and non-zero for a locked one` | `window.__runFixtureCorpus` returns `cards` per fixture: 0 for every `settings-group*`, above 0 for `group-unsupported-children`, and every row untouched, identical and idempotent |
| `editing the label text outside the content does not touch the saved group` | Changing `.group-label` text leaves `getContent()` and the doc unchanged and keeps one label (`ignoreMutation`) |

### `group label and editing` (5 tests)

| Test | What it checks |
|---|---|
| `each group is labelled by its layout` | Group, Row, Stack, Grid |
| `a custom name follows the type, shown as text` | `"Group: <b>Hero</b>"` stays literal |
| `the label never reaches the saved markup` | It is drawn by the node view, outside `contentDOM` |
| `Enter on an empty last line leaves the group` | |
| `the ✕ removes the whole group` | `groupBlock` is in `DELETABLE_BLOCKS` |

### `table size picker` (12 tests)

The Word-style grid the table button opens instead of inserting a fixed 3×3.

| Test | What it checks |
|---|---|
| `the grid is ten columns by eight rows` | |
| `the table button opens it instead of inserting` | |
| `hovering reports the size it would insert` | |
| `clicking inserts exactly that size, with a header row` | |
| `it closes after inserting` / `pressing the button again closes it` | |
| `arrows resize and Enter inserts` / `arrows never run past the edges of the grid` | Keyboard parity |
| `Escape closes it and inserts nothing` / `Escape belongs to the picker before it belongs to the editor` | |
| `it refuses inside a footnote` | |
| `the panel is themed for dark mode` | |

### `edges of buttons, captions, titles and tab panels` (6 tests)

cpoteet/Quill#24, bugs 2–4. Each case records the document, the selection type and whether the key was consumed: a key that does nothing must still be `defaultPrevented`, or WebKit runs its own Backspace across the boundary.

| Test | What it checks |
|---|---|
| `one Backspace or Delete beside an image never deletes it or moves its caption` | A button, paragraph or uncaptioned image on either side: from outside the key selects the image, from the caption it does nothing |
| `a button keeps its label and link at either edge, whatever sits beside it` | Tabs or a paragraph before a lone button, a paragraph after it |
| `Backspace in an empty button still removes it, and the Buttons block with the last one` | Regression guard: the caret lands at the end of the previous button or text |
| `no key at a tab title or tab panel edge changes how many titles and panels there are` | Enter (end and middle) in a title, Backspace and Delete at every title and panel edge |
| `an accordion heading and a details summary keep their text at either edge` | Delete at the heading or summary end, Backspace at the start of the panel or body |
| `joins that belong to ordinary text still happen` | Two paragraphs, two lines in one tab panel, two lines in a details body still join |

### `Cut and Copy for a cell selection` (1 test)

| Test | What it checks |
|---|---|
| `a cell selection enables Cut and Copy; a caret leaves them alone` | `beforecopy` and `beforecut` are cancelled only while a focused editor holds a cell selection (cpoteet/Quill#24, bug 15). Last in the file: once the view has had focus, later `chain().focus()` calls scroll, which jsdom cannot measure |

---

## JS block move tests (136 tests)

File: `Scripts/test-editor-block-move.js`
Editor files: `Sources/QuillKit/Resources/block-move.js`, `block-grip.js`, `editor.html`

Loads the real `editor.html` in jsdom. jsdom has no layout (every rect is zero) and no `DataTransfer` or `DragEvent`, so the grip is driven through the object `installBlockGrip` returns (`window._blockGrip.showFor`, `.click`), drags through `gripDragStart` with a stub `dataTransfer`, and drops through the `BlockMove` plugin's `handleDrop` or a synthetic `drop` event on `#editor-wrap`. Real drags are §7.3 manual steps. Design: `docs/superpowers/specs/2026-10-31-drag-to-reorder-blocks-design.md`.

### top-level ranges (8 tests)

| Test | What it checks |
|---|---|
| `movableCount excludes a trailing footnotes list` | The footnotes list is not a movable block |
| `topLevelIndexAt returns -1 inside the footnotes list` | A position inside the list maps to no block |
| `sectionEnd: an H2 stops at the next H2 or H1, not at an H3` | H2 p H3 p H2 p → the section ends at index 4; an H1 also ends it |
| `sectionEnd: the last H2 stops before the footnotes list` | The section never includes the list |
| `sectionEnd: a heading inside a Group does not start a section` | The Group is one block |
| `sectionEnd: a non-heading is one block` | `index + 1` |
| `isNoOpMove: gaps from..to inclusive are no-ops` | Dropping in place or inside the moved range does nothing |
| `adjacentGap: null at the top, null at the bottom, null next to the footnotes list` | Move Up/Down limits |

### a move saves exactly what loading the post in that order saves (22 tests)

One test per block: `paragraph`, `H2`, `bulleted list`, `numbered list (start=3)`, `quote`, `pullquote`, `code`, `preformatted`, `separator`, `image with caption and alignment`, `gallery`, `embed`, `table`, `columns`, `group`, `buttons`, `details`, `accordion`, `tabs`, `synced pattern card`, `Custom HTML card`, `unsupported block`. Each loads `A`, the block, `B`, moves the block below `B`, and compares the save with the save of a post loaded as `A`, `B`, block. The three cards also check that their source appears in the save byte for byte.

### footnotes and undo (12 tests)

| Test | What it checks |
|---|---|
| `moving a paragraph with a footnote reference reorders getFootnotes()` | The notes follow the new marker order, and the list stays last |
| `one undo restores the document and the notes order` | One step |
| `a move straight after typing in the same block is its own undo step` | The move sets `closeHistory$`, so it does not merge into the typing |
| `moving a final separator up does not leave a saved empty paragraph` | The generated trailing paragraph is removed when its block moves |
| `moving a last section that ends in a separator drops the generated paragraph` | The same, when the paragraph moves inside a section |
| `a block moved below a final table does not strand the generated paragraph` | Move Down onto a final table, and a drop after the generated paragraph, save no `<p></p>` |
| `moving a final table down past only its generated paragraph is a no-op` | Returns `null` |
| `generatedTrailingIndex finds the generated paragraph before a footnotes list` | |
| `an author's empty paragraph after a plain paragraph is not treated as generated` | |
| `an anchored empty paragraph after a final table is not treated as generated (#35)` | Deleting the paragraph between them leaves it after the table; it is not generated and saves with its anchor |
| `the footnotes list stays the last child after any move` | Four moves, one list, always last |
| `a no-op move returns null and adds no undo step` | |

### blockMarker (5 tests)

| Test | What it checks |
|---|---|
| `maps every top-level node type to the spec marker` | Kind, value and tooltip label for every modeled block |
| `headings use h1..h6 and a "Heading N" label` | |
| `tells synced pattern, Custom HTML and unsupported cards apart` | Read from the card's `unsupportedSource`; any other card is named by its block (`acme/widget` → "Widget", with the plug) |
| `an unsupported block is named as its card names it, "Unsupported block" only without a name` | The marker label is the card's `blockLabel` ("Latest Posts: Recent" for a renamed block), so the grip and the Outline say what the block is; "Unsupported block" only when the card has no name |
| `a card's glyph says what Quill is keeping: <> only for Custom HTML` | Custom HTML `<>`, a shortcode `[/]`, a plugin's block the plug, a synced pattern its arrows, any other card (Calendar, a Group Quill can't open) the dashed placeholder; a nested card with no source reads its comment's bare name as core's |

### moveBlock (12 tests)

| Test | What it checks |
|---|---|
| `moves the caret block up one place and keeps the caret offset` | |
| `moves a node-selected embed down and keeps it node-selected` | |
| `moves a whole Group past its neighbour as one unit` | The caret stays in the Group |
| `does nothing at the top, at the bottom, or above the footnotes list` | |
| `does nothing from the generated paragraph after a final table` | Moving it would save an empty paragraph |
| `keeps a node-selected image node-selected` | An image is not an atom, so this needs the node-selection path |
| `keeps a nested node selection on the nested node` | A separator in a Group stays selected when the Group moves |
| `does nothing in code view` | |
| `does nothing while an AI operation is pending` | A move would collapse the pending range |
| `does nothing while the find bar is open` | `_overlayOpen()` |
| `a move sends contentChanged to Swift` | The post is marked edited |
| `typing straight after a move is its own undo step` | `_selectAfterMove` sets `closeHistory$` too |

### grip overlay (16 tests)

| Test | What it checks |
|---|---|
| `#block-grip exists outside .ProseMirror and is aria-hidden` | Not focusable either |
| `getContent() never contains block-grip markup after hovering` | |
| `blockGlyphSVG returns an <svg> for every glyph id blockMarker can return` | |
| `Quote is drawn, so it cannot be mistaken for the Pullquote mark` | Quote is a glyph, Pullquote a typed ” |
| `the Quote grip sits level with its first line, like Pullquote, not on its top edge` | Quote is drawn as a glyph but holds text, so its grip follows the first line |
| `Details and Accordion get different glyphs` | |
| `the bulleted-list marker has its own size class` | The • is set at 16px; at the grip's 11px it drew about 3px wide |
| `the grip shows the block marker` | Text marker for a heading, SVG for a table |
| `the grip hides on keydown` | |
| `a ⌘ keydown leaves the grip visible` | Otherwise ⌘ for a section could never be used |
| `the grip hides when the document changes` | A menu move, undo or AI accept leaves no stale grip |
| `the grip stays hidden in code view, during an AI operation, and with the find bar open` | |
| `no grip for the footnotes list or the generated trailing paragraph` | |
| `clicking the grip on a paragraph puts the caret at its start` | |
| `clicking the grip on a list puts the caret in its first item` | |
| `clicking the grip on an embed node-selects it` | |

### grip drag (10 tests)

| Test | What it checks |
|---|---|
| `gripDragStart clears the pasteboard and never sets data` | Guards the empty-pasteboard gotcha in `docs/editor-gotchas.md` |
| `gripDragStart sets view.dragging with move: true and the block slice` | And `endGripDrag` clears it |
| `gripDragStart with a section range carries every block in the section` | |
| `the drag card shows the marker, the first line and "+ N more" for a section` | The card is outside the document |
| `handleDrop returns false for a drag the grip did not start` | Text drags and Finder drops keep ProseMirror's path |
| `handleDrop for a grip drag moves the block and returns true` | One undo step |
| `a grip drop on a no-op gap changes nothing and adds no undo step` | |
| `a grip drop released over the margin moves the block once` | The `#editor-wrap` drop listener |
| `nearestGap picks the closest gap, ties go to the earlier one` | |
| `gapYs has one entry per gap, none after the footnotes list` | |

### grip drag from the grip element (5 tests)

| Test | What it checks |
|---|---|
| `⌘ read from the mouse drags the section even when the web view never saw the key` | ⌘ comes from the mouse event, since key events miss the web view while the sidebar or title has focus |
| `⇧ does not select the section` | WebKit never starts a drag from a ⇧-press, so ⇧ must never be the section key |
| `window.setSectionKey shows the section while the pointer is on a heading's grip` | The entry point `DroppableWebView`'s `flagsChanged` monitor calls |
| `a mousedown elsewhere ends a grip drag whose dragend never came` | A stale grip drag can never capture a later text drag |
| `autoscroll during a grip drag does not hide the drag source` | |

### the section range is fixed at mousedown (1 test)

| Test | What it checks |
|---|---|
| `letting go of ⌘ between mousedown and dragstart still drags the section` | A mousemove with the button held and a `dragstart` without ⌘ cannot shrink the range read at mousedown |

### Dropcursor during a grip drag (2 tests)

| Test | What it checks |
|---|---|
| `the CSS hides ProseMirror's drop cursor while body.block-dragging is set` | Hidden by ProseMirror's own `prosemirror-dropcursor-*` classes; the Dropcursor's `class` option does not reach it through the extended StarterKit |
| `a drag from the grip sets body.block-dragging until dragend` | |

### the press fixes the section range (2 tests)

| Test | What it checks |
|---|---|
| `leaving the grip between mousedown and dragstart still drags the section` | The range is captured at mousedown, so a `mouseleave` before `dragstart` cannot shrink it |
| `a ⌘ key-up between mousedown and dragstart still drags the section` | Nor can letting go of ⌘ |

### hover beside a floated image (2 tests)

Rects are stubbed, since jsdom has no layout: a floated image and the paragraph wrapping beside it share a vertical band.

| Test | What it checks |
|---|---|
| `the wrapped paragraph gets its grip from the margin` | Row boundaries clamp to the next block's top when two blocks overlap |
| `pointing at the image itself shows the image grip` | The block under the pointer (`elementFromPoint`) wins over the row search |

### review fixes (7 tests)

From the branch review on 2026-10-31.

| Test | What it checks |
|---|---|
| `a grip drop after the document changed mid-drag moves nothing` | The drag records the document it started on; block indexes from another document are never used |
| `a last section does not count the generated trailing paragraph` | The slice and the card's "+ N more" stop before the paragraph `TrailingParagraph` adds |
| `a mousedown in the text hides the grip` | A click can open a popover under a still pointer; the grip waits for the next move |
| `clicking the grip on a codeBlock puts the caret in its text` | And the same for `preformatted`, `blockquote` and `pullquote` (4 tests) |

### every range, every gap (2 tests)

| Test | What it checks |
|---|---|
| `the blocks end up in the order the gap names, and the result points at the first moved block` | In a five-block post, every range of one to five blocks to every gap: a gap inside or touching the range returns null, and the other 40 moves give the expected order, with `start` on the first moved block |
| `one undo puts any move back` | Four ranges and gaps, including to the end and to the top: one undo restores the original order |

### the drag source mark (4 tests)

| Test | What it checks |
|---|---|
| `only the dragged block is marked, and only until the drag ends` | `dragstart` on the grip adds `.block-drag-source` to that block alone; `dragend` removes it |
| `a section marks every block in it` | ⌘ held at the press marks a heading and the blocks under it |
| `an edit mid-drag clears the mark` | A change to the document during the drag removes it |
| `a drop clears the mark` | The drop also ends the active grip drag |

### where a drop leaves the selection (6 tests)

| Test | What it checks |
|---|---|
| `a moved paragraph gets the caret at its start` | |
| `a moved embed is node-selected` | An atom block cannot hold a caret |
| `a moved Group gets the caret in its first text block` | |
| `a moved section keeps the caret in its heading` | |
| `typing after a drop is its own undo step` | One undo removes the typing and leaves the move |
| `a drop with the find bar open ends the drag and moves nothing` | |

### the drop line and the gaps (6 tests)

| Test | What it checks |
|---|---|
| `gapYs: the middle of each space between blocks, and a little beyond the first and last` | With stubbed rects, 6, 40, 95 and 124 for blocks at 10-30, 50-90 and 100-120 |
| `a drag the grip did not start is left alone` | A `dragover` with no grip drag is not cancelled and draws no line |
| `the line sits on the gap nearest the pointer` | `dragover` is cancelled and `#block-drop-line` is placed at that gap |
| `the line is hidden over a gap that would not move the block` | Over the gap directly above the dragged block (a drop that leaves the order unchanged) the line is hidden; over the gap at the end it shows |
| `leaving the editor hides the line, moving between its children does not` | `dragleave` with a related target inside keeps it; `null` hides it |
| `the line is gone once the drag ends` | `dragend` hides it |

### autoscroll and the grip tooltip (3 tests)

| Test | What it checks |
|---|---|
| `a drag near the top edge scrolls up, the middle does not scroll, and the scrolling stops with the drag` | Edge scrolling of `#editor-wrap` runs only near an edge and stops at the end of the drag |
| `a drag near the bottom edge scrolls down` | |
| `the tooltip names the block, and a heading adds the section hint` | "Heading 2 · Drag to move, ⌘ for the section" on a heading, "Paragraph · Drag to move" on a paragraph, shown after a delay and hidden on `mouseleave` |

### deleteTopLevelBlocks (4 tests)

The Outline's Delete Block and Delete Section (`window.deleteFromOutline` in `editor.html` calls it).

| Test | What it checks |
|---|---|
| `a range outside the movable blocks, empty, reversed or not integers is null` | -1, an empty or reversed range, one past `movableCount`, 1.5, `'0'` and `null` |
| `deletes exactly the range, as one closed undo step` | |
| `the post's one bare empty paragraph is null, an empty paragraph with an anchor is not` | Deleting a lone bare paragraph would replace it with itself; an anchored one is deleted and replaced by a bare one |
| `deleting a table that is the only block leaves one paragraph` | |

### the generated trailing paragraph is a bare one (7 tests)

cpoteet/Quill#35: only a bare empty paragraph after a final table is the editor's own.

| Test | What it checks |
|---|---|
| `listing and saving agree on an empty paragraph after a final table (${shape})` | One test each for `bare`, `anchor`, `className` and `align` (4 tests): `generatedTrailingIndex`, `blocksSnapshot` and the save all drop the bare one and keep the other three |
| `an anchored empty paragraph after a final table saves byte for byte as it loaded` | And a second load of that save saves the same |
| `an anchored empty paragraph before the footnotes list is kept` | |
| `moving an anchored empty paragraph to the top and back saves what loaded` | With it at the top the table is last again and gets its generated paragraph; moved back, the save equals the loaded one |

## JS outline tests (89 tests)

File: `Scripts/test-editor-outline.js`
Editor files: `Sources/QuillKit/Resources/outline.js`, `editor.html` (the Outline bridge beside `window.moveBlock`)

Loads the real `editor.html` in jsdom and captures `outlineChanged` and `outlineCurrent` posts. Snapshots are built in the jsdom window's realm, so every compared array is rebuilt in Node with `Array.from` (`node:assert/strict` compares prototypes). The throttle is waited out with real timers. jsdom has no layout, so the check that a scroll leaves the current row alone uses stubbed rects; real dragging, focus and scrolling are §7.3 manual steps. Spec: `docs/superpowers/specs/2026-12-05-document-outline-design.md`, revised by `2026-12-05-outline-single-view-design.md` (one Blocks list; ⌘ moves a heading's section).

### blocksSnapshot (8 tests)

| Test | What it checks |
|---|---|
| `blocksSnapshot labels each top-level block with blockMarker and its first line` | Marker, first line and heading level per block |
| `blocksSnapshot skips the generated trailing paragraph` | The empty paragraph after a final table is not a row |
| `blocksSnapshot lists an anchored empty paragraph left after a final table by Delete Block (#35)` | It is a row, and the save keeps its anchor |
| `blocksSnapshot leaves out the footnotes list` | The footnotes list is not a row |
| `blocksSnapshot changes when typing inside a paragraph` | Body text shows in the list |
| `blocksSnapshot gives a heading its sectionEnd, and no other block one` | Each heading's section end, stopping before the generated paragraph as the grip's ⌘-drag does (`sectionEndFor`); paragraphs have none |
| `blocksSnapshot stops a section before the footnotes list` | A last section ends before the footnotes list |
| `blocksSnapshot reads a container's first line from its first textblock` | A Group's row shows its first paragraph |

### outlineFirstLine and outlineSectionEnd (4 tests)

| Test | What it checks |
|---|---|
| `outlineFirstLine stops at a hard break and cuts at 120 characters` | The first line only, cut to 120 characters ending in `…` |
| `outlineFirstLine never cuts a surrogate pair in half` | An emoji straddling the cut is left out whole: half of it is not valid UTF-8, and `OutlineSnapshot.decode` would drop the whole snapshot (reproduced in real WebKit) |
| `outlineFirstLine collapses whitespace and gives "" for a block with no text` | Whitespace collapsed; a separator gives `""` |
| `outlineSectionEnd matches sectionEnd except before the generated paragraph` | One less than `sectionEnd` only when the section ends in the generated paragraph |

### bridge (49 tests)

| Test | What it checks |
|---|---|
| `setOutlineActive posts a snapshot at once` | Opening the pane posts without waiting for an edit |
| `setOutlineActive opens only on true` | The old view names (`'headings'`, `'blocks'`) open nothing |
| `an edit posts at most once per 250ms, and only when the snapshot changed` | Five keystrokes in a heading give one post; bold, which leaves the rows as they were, gives none |
| `nothing is posted while the pane is closed` | No snapshot or current-row post with the pane closed |
| `closing the pane cancels a pending post` | A throttled post due after the pane closes is not sent |
| `moveFromOutline moves a section exactly as the grip does` | The saved HTML equals the same move made with `moveTopLevelBlocks` |
| `a section move from the Blocks view saves as the grip's ⌘-drag does` | An H2's section dropped before an H3 (a gap the old Headings rule refused) saves exactly as the grip's move of the same range |
| `a heading moves alone as a one-block move` | Without its section, a heading is one block |
| `moveFromOutline refuses an old rev and reposts the snapshot` | An old `rev` changes nothing and posts a fresh list |
| `moveFromOutline refuses a document changed since the last post (block)` | An edit inside the throttle window, with the `rev` still current, is refused and a fresh list posted |
| `a stale block move is refused` | Geometry from an older snapshot, sent with that snapshot's `rev`, is refused even when it fits the new rows |
| `moveFromOutline refuses a document changed since the last post (section)` | The same for a section move |
| `a stale section move is refused` | The same for a section move |
| `moveFromOutline refuses a to that is no longer the section end` | A heading range that is not its section is refused |
| `a range that is neither one block nor a heading's section is refused` | Two paragraphs, part of a section, or a range starting at a paragraph |
| `moveFromOutline refuses in code view` | `_blockMoveAllowed` guards it, as it does the grip |
| `moveFromOutline refuses while the pane is closed` | No move without an open pane |
| `a successful move returns the new rev and posts at once` | The new snapshot is posted outside the throttle, and a second move with its `rev` succeeds |
| `swapping two same-looking sections still bumps rev and carries moved` | An identical snapshot after a swap still gets a new `rev` and `moved` |
| `an editor move inside the throttle posts the pending edit first, so moved describes the list Swift holds` | An insertion just before ⌃⌘↑ is posted without `moved` first, so the move's indexes apply to the rows Swift has, not to the list from before the insertion |
| `a move made in the editor bumps rev and carries moved, even when the snapshot is unchanged` | The editor's ⌃⌘↓ (and the grip's drop, through the same `_outlineMoved`) posts `moved` with a new `rev`, so a list move computed before the swap is refused |
| `a grip drop posts the pending edit first, then the move with moved` | The grip's drop (`_dropGripDrag`) flushes an insertion still inside the throttle, then posts `moved` with a new `rev`, as ⌃⌘↑/↓ do (fails without either `_outlineFlush` or `_outlineMoved` there) |
| `moveFromOutline refuses the unlisted generated paragraph and indexes outside the post` | The generated paragraph after a final table, a gap past `movableCount`, a negative or past-the-end index and a non-integer are each refused with a repost, the post and `rev` unchanged |
| `a drop below the last row lands past a final table and leaves no stray paragraph` | Swift's end-of-list gap (`movableCount`, past the unlisted generated paragraph) gives `table, A` with no empty paragraph left between, and `moved.newFrom` 1 |
| `reopening the feed sends the caret's row again, even when it has not changed` | `setOutlineActive(true)` on an open pane (Swift's call when a post finishes loading, after it reset its current row) re-sends `outlineCurrent` for the same block |
| `revealTopLevel ignores an index outside the movable blocks, and focusEditor focuses` | -1, `movableCount`, 1.5 and `'1'` leave the caret alone; `focusEditor: true` places the caret and focuses the editor |
| `an outline move marks the same blocks moved as the grip` | The change bars mark the section and its separator moved, not the heading it passed |
| `the snapshot after a move carries moved with newFrom as a top-level index` | `moved` is `{ from, to, newFrom }` in indexes, not positions |
| `setContent while active posts the new post's snapshot` | A post switch shows the new post's rows at once |
| `setContent while active posts even when the new post looks the same` | Two identical posts still post, with a new `rev`, and the caret's row is sent again for the new post though its index is unchanged (fails without `setContent`'s `_outlineCurrentSent = null`) |
| `scrolling the editor does not move the current row: it marks the caret's block` | An author's scroll that a scroll-following rule would read as row 1 posts nothing; the bar stays on the revealed (caret's) row |
| `leaving code view while active posts a snapshot` | Code view edits reach the pane, and the snapshot no longer carries `codeView` |
| `entering code view while active posts a snapshot marked codeView` | Entering code view, or opening the pane in it, posts `codeView: true`, so the pane shows it is unavailable instead of rows that do nothing |
| `revealTopLevel does nothing in code view` | The hidden visual editor's selection is left alone |
| `a no-op drop returns the current rev and adds no undo step` | A section dropped inside itself, or a block on its own place, changes nothing |
| `a move is one undo step` | One ⌘Z restores the post |
| `undoFromOutline undoes and redoes a move without focusing the editor` | ⌘Z / ⇧⌘Z from the list: one step each way, and keyboard focus stays in the pane |
| `undoFromOutline returns false with nothing to undo, and refuses in code view` | Swift beeps on `false` |
| `undoFromOutline still undoes with the find bar open` | As the editor's own ⌘Z does; only code view and an AI operation refuse it |
| `historyChanged posts whether undo and redo can run, only when that changes` | A selection change or more typing posts nothing; a load always posts |
| `moveFromOutline leaves the editor unfocused` | Keyboard focus stays in the pane; the grip's path still focuses (the check can fail) |
| `revealTopLevel puts the caret at the block start, node-selects an atom` | A paragraph gets a caret, a separator a node selection |
| `reveal scrolls with the editor unfocused` | The block's own `scrollIntoView` runs, since ProseMirror's does nothing without focus |
| `the Headings-only editor API is gone` | `headingsSnapshot`, `revealHeading`, `outlineHeadingPos`, `outlineSectionMayLandAt` and `_outlineEachHeading` are not defined |
| `handing focus to the editor restores the selection it held, not where WebKit puts the caret` | Esc and ⌃⌘O keep the outline's caret when the web view becomes first responder |
| `a held selection is dropped once the document changes` | A stale held selection is never applied |
| `outlineCurrent marks the caret's block` | The bar follows the caret's block, posted only on change |
| `an index into an edited document waits for the post with its rows` | Return at a paragraph's start moves its index while the caret stays in its text; the new index is held until the throttled post with the new rows, then sent after it, so Swift never pairs it with the old rows |
| `outlineCurrent marks a container's row for a caret inside it` | A caret in an Accordion title marks the Accordion's row |

### deleteFromOutline (18 tests)

Delete Block, Delete Section and ⌫ from the Outline, through `window.deleteFromOutline(rev, from, to)` and `deleteTopLevelBlocks` in `block-move.js`. It makes every check `moveFromOutline` makes.

| Test | What it checks |
|---|---|
| `a heading deleted alone leaves its section's body to the section above` | Delete Block on an H2 removes only its line; the post carries `removed: { from, to }` |
| `a section delete takes its subsections and stops at the next heading of its level` | Delete Section saves exactly as deleting the range by hand: the H2, its body and its H3 subsection go; the next H2 stays |
| `the caret goes to the block that took the deleted one's place, without focusing the editor` | The caret is in the next block, the post carries `removed: { from, to }`, `outlineCurrent` reports the new index only after the post with its rows, and focus stays out of the editor |
| `deleting the last block puts the caret in the block above` | With nothing after it, the caret goes to the block above |
| `deleting the only block leaves one empty paragraph` | The post is never left with no block |
| `deleting a whole post's only section above its footnotes leaves one empty paragraph and no notes` | The footnotes list goes with its last marker |
| `a deleted block's footnote goes with it, and one undo brings both back` | One ⌘Z restores the block and its note |
| `a delete straight after typing is its own undo step` | `closeHistory$`: undoing the delete keeps the typing |
| `deleting a final table drops the generated paragraph after it` | The empty paragraph after a table never becomes a real row |
| `deleting a last section that ends in a table drops the generated paragraph` | The same for a section, whose end stops before that paragraph |
| `deleting the block between a table and its generated paragraph keeps the paragraph` | A table still last keeps its paragraph, and it stays unlisted |
| `deleting the block above a final table leaves the table its paragraph` | |
| `the generated paragraph itself is refused` | It is not a row, so an index to it is refused |
| `an old rev, a changed document and a range that is not a block or a section are refused` | Two paragraphs, part of a section, a range from a paragraph, an empty or past-the-end range, a non-integer, an edit inside the throttle and an old rev all change nothing |
| `deleting the post's one empty paragraph again changes nothing and adds no undo step` | It would only replace the paragraph with itself, and the first ⌘Z would then do nothing visible |
| `undoing a pane delete posts the rows it brings back, and redoing it posts the delete` | `inserted` on the undo, `removed` on the redo, so Swift's row IDs and selection follow their blocks (`_outlineReplayed`) |
| `undoing a swap of two same-looking blocks posts the reverse move and refuses the pre-undo rev` | The rows read the same after the undo, but a new rev and the reverse `moved` are posted, so a delete or move computed before the undo is refused instead of landing on the other image |
| `deleteFromOutline refuses in code view and while the pane is closed` | |

### undo, redo and refusals from the pane (10 tests)

`window.undoFromOutline` and the mappings `_outlineReplayed` posts for an undo or redo (regression rows 365, 367, 372–374).

| Test | What it checks |
|---|---|
| `redoing a section move posts the move again, and undoing it posts the reverse of all its blocks` | |
| `an undo from the pane posts its mapping at once, so a delete sent straight after it at the old rev is refused` | After undoing a swap of two same-looking blocks, the reverse `moved` and a new rev are posted before `undoFromOutline` returns (a direct `_outlinePost`, since no throttle timer is pending yet), so a ⌫ computed against the pre-undo rows is refused (wrap-up review, 2026-12-08) |
| `undoing a move made with moveBlock posts the reverse move` | |
| `undoing a grip drop posts the reverse move` | |
| `undoing two pane edits in turn posts each one's own mapping, newest first` | |
| `undoing typing made after a pane delete carries no mapping` | Only an undo that lands on a recorded edit carries one |
| `a caret index waiting on an edit the rows do not show is sent once the throttle runs` | |
| `the editor posts whether it can undo and redo as the pane moves and undoes, with the editor unfocused` | `historyChanged` keeps Edit → Undo / Redo current for the list |
| `deleteFromOutline refuses with the find bar open, where undoFromOutline does not` | |
| `a delete and an undo from the pane are refused while an AI operation is pending` | |

## JS change bar tests (103 tests)

File: `Scripts/test-editor-change-bars.js`
Editor files: `Sources/QuillKit/Resources/change-bars.js`, `editor.html` (`_buildChangeBaseline`, `_blockKey`, `_changeKeyOf`, `setChangeBaseline`, `setBodyDirty`, `_changeMarks`, `_trackMove`, the `movedBlocks` plugin), `block-grip.js` (`isGripHidingKey`)
Spec: `docs/superpowers/specs/2026-10-31-change-bars-design.md`; moves: `docs/superpowers/specs/2026-11-14-change-bars-moves-design.md`

jsdom has no layout, so these check which blocks are marked, the gating and the overlay's structure and state, not where the marks land. Placement, the tooltip and the gutter click are checked by hand (§7.29).

### `baseline equals the loaded document` (6 tests)

The gate: if any of these fails, the bars would show on unchanged blocks. Proven to fail with the whitespace-node strip removed from `_buildChangeBaseline` (every fixture) and with the editor's plugins left out (footnotes out of order).

| Test | What it checks |
|---|---|
| `every post fixture` | For every `Scripts/fixtures/*.html` and `script-sinks/*.html`, the baseline built from the HTML has the same block keys as the document `setContent` loads |
| `after a save, only the edited block is marked` | Per fixture, with no reload: append a paragraph, take `flushContent()`'s payload as the saved body, build a baseline from it → no marks; append another → only that one |
| `accordion, gallery and post-17780 pass the save test` | The three fixtures whose nodes reparse with different attributes (why the keys are saved HTML, not `node.eq`) |
| `a paragraph saved with trailing spaces is not marked when another block is edited` | The parse drops the trailing spaces the live node keeps; an unmatched block is keyed again as it reads after a reload (Codex review, 2026-10-31) |
| `footnotes stored out of marker order` | `FootnoteSync` reorders the list on load and the baseline matches it; the save test passes too |
| `a synced pattern` | A `wp:block` card, as loaded and after a save |

### `changedBlocks` (9 tests)

| Test | What it checks |
|---|---|
| `editing a paragraph: one bar, no dash` | |
| `inserting at the top marks only the new block` | |
| `deleting a block leaves a dash and no bars` | |
| `deleting two adjacent blocks leaves one dash` | |
| `a moved block: a moved bar at the new place and no dash at the old` | Moved across three blocks, so the LCS has no tie; the block is in `moved` |
| `undo back to the original: no marks` | |
| `a change inside a Group marks the Group` | |
| `editing a footnote marks the footnotes list` | |
| `the generated trailing paragraph is never marked` | The empty paragraph after a separator |

### `bridge` (12 tests)

| Test | What it checks |
|---|---|
| `no marks before any baseline arrives` | |
| `restored unsaved changes are marked` | `setContent(stash)` then `setChangeBaseline(server)`: the bar is on the restored block |
| `no marks while the body is clean` | `setBodyDirty(false)` wins over the comparison |
| `a second baseline replaces the first` | Two baselines in a row leave only the second's result (saving while typing) |
| `marks follow edits after the baseline arrives` | |
| `no marks in code view` | |
| `no marks with an overlay open` | The find bar |
| `the first paragraph typed in a new empty draft is marked` | Baseline `""` |
| `loading another post drops the old baseline until its own arrives` | `window.setContent` clears it, so a frame drawn before Swift's next baseline marks nothing |
| `an edit in code view marks only what it changed` | Against a saved `A`, `B`, `C`, a code-view edit that deletes the first block gives one dash at 0 and no bar, one that inserts a new first block a bar on 0 only, and one that edits the middle block a bar on 1 only. The reparse is one step that replaces the whole document, which `mapMovedBlocks` does not map (`_replacesWholeDoc`): each block takes its node's last entry, and a new node is paired by HTML; mapped, the first block kept the old first block's origin |
| `undoing a code-view edit marks only the edit made before it` | Against a saved `A`–`D`: type in `D`, delete `A` in code view (a dash at 0 and a bar on `xD`), then undo the reparse: four blocks and a bar on `D` only. The undo is another whole-document replace, and the restored blocks are the very nodes it replaced, so each takes its own origin back from `seen`. Re-initing origins after the reparse instead put bars on `A` and `B` here |
| `marks never appear in getContent()` | |

### `overlay` (11 tests)

| Test | What it checks |
|---|---|
| `one .change-bar per changed block and one .change-bar-removed per gap` | And none once the body is clean |
| `the layer is outside the contenteditable and aria-hidden` | The tooltip is on `body` |
| `marks have pointer-events: none` | The layer, a bar and a dash — the gutter press handler needs `#editor-wrap` as the target |
| `a keypress fades the layer; a mousemove with no buttons shows it` | A move with a button held does not count |
| `a modifier key alone does not fade it` | |
| `isGripHidingKey matches the grip: the grip also hides on "a" and not on "Meta"` | One key rule for both overlays |
| `opening an overlay clears the drawn marks` | The `MutationObserver` on the overlays' `class`; proven to fail without it |
| `a grip drag clears the drawn marks until it ends` | |
| `a table wider than the column scrolls inside it, so nothing reaches the bars` | The `<table>` is a `display: block` scroller and its `<tbody>` lays out the rows at full width; the layout itself is checked by hand (§7.29) |
| `a table that scrolls fades the edges it hides` | The mask reads two scroll-driven custom properties, so the fade follows `scroll(x self)` with no script; the look is checked by hand (§7.29). The `var()` references are read from the stylesheet rule, since jsdom 31, like WebKit, substitutes them in computed values; the computed timeline is `scroll(self x)`, the order WebKit serializes it in |
| `no marks drawn in code view` | |

### `the WebKit fixture corpus` (1 test)

| Test | What it checks |
|---|---|
| `reports whether the baseline matched, both as loaded and after a save` | `__runFixtureCorpus` returns the `baseline` flag `--check-fixtures` reads |

---

### `changedBlocks, where the marks fall` (20 tests)

| Test | What it checks |
|---|---|
| `deleting the first block puts the dash above everything` | `removedGaps` is `[0]` and no block is marked |
| `deleting the last block puts the dash below everything` | |
| `deleting every block leaves a dash, not a bar on the empty paragraph left behind` | ProseMirror fills an emptied doc with one empty paragraph; it stands in for nothing until the author types in it, and then it is a bar and no dash |
| `a saved empty paragraph left on its own is not taken for the empty paragraph a deletion leaves` | Unchanged, the dash for a deletion after it stays below it; with only an anchor added, it is a bar, not a dash |
| `two removals apart from each other leave two dashes` | |
| `replacing a block marks the new one and leaves no dash` | |
| `deleting one of two identical paragraphs leaves a dash, not a bar` | |
| `adding a copy of a paragraph marks one of the two` | |
| `swapping two neighbours with no hint marks one block as moved and leaves no dash` | A block move through `moveTopLevelBlocks`; with no hint the tie goes to the block first in the new order, as before cpoteet/Quill#28 |
| `a swap marks the block the author moved` | Either neighbour, whichever `known` flags as moved; both flagged falls back to the unflagged result |
| `blocks the author never moved are matched first` | `C B A` from `A B C` with A and C moved: B, never moved, is not marked |
| `a two-block run moved past two blocks marks the run the author moved` | An equal-length tie between two runs |
| `a moved block that is then edited is changed, not moved, and leaves no dash` | With its origin known; without it (no history) the old place gets a dash, as before |
| `a move and a deletion from the same gap keep the dash` | A move never hides a deletion |
| `a moved copy of an identical paragraph is still one move` | Pairing is counted per key, and the one mark is on a copy of the repeated paragraph |
| `an edit is never a move` | |
| `a block rewritten and another deleted beside it: one bar, no dash at the rewrite` | |
| `the footnotes list is a block of its own, and unchanged it is not marked` | |
| `origins name the saved block each block came from, and placed the ones still in saved order` | From the saved HTML alone: a new block has no origin, an edit in place pairs with its removal, a moved block takes the saved block with its HTML; `placed` is true for the blocks in saved order and false for the moved one |
| `known origins decide which saved block a block came from` | With origins from the editor, the block the author moved is the one out of saved order, even when the other reads the same |

### `moves through the editor` (27 tests)

Through `window.moveBlock`, a grip drop on `#editor-wrap`, typing, deletion, undo and redo, so the `movedBlocks` plugin (each block's saved origin, followed through every transaction) and `_trackMove` (which blocks the author moved) are in play (cpoteet/Quill#28). Proven to fail with the grip's flag removed, with flags kept for blocks back home, and with the plugin following only a transaction's end state instead of each step (the grouped-undo test).

| Test | What it checks |
|---|---|
| `a grip drag of Columns below a Group marks the Columns, not the Group` | The issue's case, with real `wp:columns` and `wp:group` markup |
| `Move Block Down past one block marks the moved block, not the one it passed` | The same Columns and Group, by ⌃⌘↓ |
| `Move Block Up marks the moved block` | |
| `two Move Block Down presses mark only the moved block` | |
| `a grip drop past one block marks the dragged block` | |
| `a section moved past two blocks marks each of its blocks` | A heading and its paragraph, one bar each |
| `editing another block after a move keeps the move mark` | The hint outlives the move transaction |
| `a block moved back home does not steer a later move` | `_trackMove` unflags blocks back in their saved order |
| `a move then an undo does not steer a later move` | |
| `a footnoted paragraph moved past another is moved` | The footnotes list reorders; the paragraph's own key survives the renumbering |
| `a Group dragged down, a paragraph edited, then moved below the Group: no dash` | The hand-check report of 2026-11-14 |
| `an edited block moved: a changed bar and no dash` | |
| `a moved block edited afterwards: a changed bar and no dash` | |
| `a block the author never moved is never marked as moved` | `A G B`: G dragged below B, then A moved down; B stays unmarked |
| `undo and redo of a move and an edit give the same marks back` | Redo puts back the same node objects, and the plugin finds their entries again |
| `one undo that puts a block back and reverses an edit to it keeps its origin` | The undo ends on a node object no doc the plugin saw held; fails if `mapMovedBlocks` maps only `tr.doc` |
| `a moved paragraph turned into a heading: a changed bar and no dash` | The block's opening is replaced, and it keeps its origin |
| `a moved paragraph wrapped in a list: a changed bar and no dash` | |
| `Backspace on an image that was the only block leaves a dash, not a bar` | The real key path. The empty paragraph left behind takes the image's origin, as a block replaced in place does, and still gets the dash rather than a bar; undo gives no marks |
| `Enter at the start of a block marks only the new empty paragraph` | The origin goes with the text, not the new empty block |
| `a block edited to read like another saved block does not take its place` | Known origins are reserved before any match by HTML (Codex review, 2026-11-14) |
| `undoing Enter at the start of a moved block keeps it the moved one` | The text's entry takes the merged block back from the new empty one (Codex review, 2026-11-14) |
| `a moved and edited block that is then deleted leaves its dash` | |
| `random moves, edits, deletions, undo and redo keep the marks honest` | 60 seeded sequences of 20 steps, one undo step per action. Actions: moves, grip drops, typing, deletion, undo, redo, heading, list, Enter at the start or middle, join, insert. Set `CHANGE_BAR_SEEDS` and `CHANGE_BAR_STEPS` to run more. Checks: no dash unless a saved block is gone (deleted or merged); an edited paragraph is changed and never moved; an unedited marked block is moved; a never-moved block reading as saved is never marked; a new block is marked; undoing everything leaves no marks. Known gap at 2,000 × 40: edit a block, join it into the block above, undo the join, then move it, and its old place shows a dash (main shows one too) |
| `undoing a move leaves no marks` | |
| `a new baseline forgets earlier moves` | After a save, an old hint must not steer a new tie |
| `loading another post forgets earlier moves` | |

### `overlay behaviour` (12 tests)

| Test | What it checks |
|---|---|
| `an edit redraws the marks on its own` | |
| `a bar spans its block and a dash lies across the bar column in the gap where a block was removed` | With stubbed rects: the dash is centred on the gap and on the bar column |
| `a bar stops short of a deletion dash at its end` | At least 6px of clear space, so a bar and a dash never read as one shape |
| `the bars sit to the right of the text column` | |
| `hovering a bar names it after a delay, and moving off hides the name` | "Changed since the last save" |
| `hovering a moved bar says it moved` | "Moved since the last save", class `moved`, and no dash |
| `hovering a deletion mark says what it marks` | "Removed since the last save" |
| `a press-and-drag over a bar names nothing` | |
| `scrolling hides the name` | |
| `a fade during typing is drawn fresh when the pointer comes back` | The overlay fades on a keypress and holds its redraw until the pointer moves |
| `a bar too short to stop short of a dash keeps its block's full height` | A 5px bar that trimming would leave under 4px keeps its full height |
| `a bar starts below a dash just above its top` | A dash within 6px above a bar's top pushes the bar's top 6px below it |

### `every overlay hides the marks and blocks moves` (5 tests)

One test each for `insert-menu`, `embed-menu`, `find-bar`, `table-size-menu` and `inline-image-popover`: while it is visible the layer is empty, `_changeMarks().changed` is empty and `moveBlock('up')` returns false; once it closes the marks return.

## JS click seat tests (30 tests)

File: `Scripts/test-click-seat.js`
Editor files: `Sources/QuillKit/Resources/click-seat.js`, `editor.html` (`_seatForPress`)

`clickSeatTarget(lines, y)` is pure. `_seatForPress` is driven in jsdom with a stubbed view (jsdom has no layout), so the stub supplies the rectangles and what `posAtCoords` returns. The press-to-click handoff and the real WebKit geometry need the app and are checked by hand (§7, "Clicking outside a line").

### `clickSeatTarget` (10 tests)

| Test | What it checks |
|---|---|
| `a click on a line is left to WebKit` | Returns null |
| `a click in the padding above a line seats on that line` | Middle of the line |
| `a click in the padding below a line seats on that line` | Middle of the line |
| `a multi-line block seats on its first line from above and its last line from below` | And a click between its lines is left alone |
| `a click between two blocks seats on the nearer one` | |
| `a click midway between two blocks seats on the later one` | Matches WebKit's pick of the next block |
| `a click farther than two lines from every line is left to WebKit` | Keeps a click far below the post at the end of the post |
| `a click on any line leaves the whole click to WebKit` | |
| `no candidate lines means nothing to seat` | |
| `the reach above a block is measured in first-line heights` | |

### `seating a press that lands outside every line` (11 tests)

| Test | What it checks |
|---|---|
| `a click in the gap seats on the nearer block at the click` | A gap resolves to a boundary position, not a position in a block |
| `a click on a line is left to WebKit` | |
| `a secondary button, a double click and a modifier are left to WebKit` | Right button, `detail` 2, shift, meta, alt |
| `a click on non-editable chrome is left alone` | `[contenteditable="false"]` target |
| `a click inside a node never seats in a block outside it` | Keeps accordion and details titles, images and separators out of a neighbour |
| `a block that does not span the click horizontally is not a candidate` | A click in one column never seats in another |
| `a position that lands outside the chosen block seats nothing` | |
| `beside a block that keeps WebKit's default` (3 tests) | A click on a Buttons block's line, or nearer to it than to the paragraph above, is not seated in that paragraph; one nearer to the paragraph still is |
| `the seat records the document it was measured against` | The press and `handleClick` apply it only to the same document |

### `the seat is applied on the press, after ProseMirror places the caret` (5 tests)

Dispatches real `mousedown`, `mousemove` and `mouseup` events at the editor, so ProseMirror's own mouse handling runs (prosemirror-view 1.43+ places the caret on mousedown and calls `handleClick` only for a press that might start a drag). The stub's `posAtCoords` answers the press with the start of the block below, as WebKit does, and a move of a pixel or two with a position inside that block. Each press resets ProseMirror's last-click record, or presses in consecutive tests count as a double-click.

| Test | What it checks |
|---|---|
| `a press outside every line seats the caret on the nearer line as the button goes down` | The caret is on the nearer line before the release, not at ProseMirror's pick |
| `a jitter of a few pixels before the release keeps the seat` | Moves within 4px of the press do not reselect; fails without `_holdSeatThroughJitter` |
| `a drag from a seated press still selects` | A move past 4px reaches ProseMirror, which selects from its own anchor |
| `a press on a line keeps ProseMirror's caret` | No seat, nothing overridden |
| `a double press is left to ProseMirror` | `detail` 2 takes no seat |

### `a seat ProseMirror leaves to the click that follows (a press inside a selection)` (4 tests)

Drives the `mousedown` handler and `handleClick` together with stubbed geometry: the path for a press inside a selection, where ProseMirror sets nothing until the release and still calls `handleClick`.

| Test | What it checks |
|---|---|
| `the click seats the caret where the press measured` | After a press in the gap, `handleClick` returns true and puts the caret at the position the press chose, not the one the click reports |
| `a seat is used by one click only` | A second click with no new press is left to WebKit |
| `a seat measured on an earlier document is dropped` | An edit between press and click discards the seat |
| `a press on a line takes no seat, so the click is WebKit's` | A press where `posAtCoords` returns a position inside a node stores no seat |

---

## JS showcase story tests (10 tests)

File: `Scripts/test-showcase-story.js`
Content file: `video/story.js` (design: `docs/superpowers/specs/2026-12-06-showcase-stage-design.md`)

The story feeds the intro video, the site's stills, the seeded showcase Studio site and the homepage's live demo, so every body must load as real blocks and survive a save, or those four show different posts. Media references are resolved with a stand-in lookup (IDs from 900, URLs on `slowmiles.example`).

- `every story body loads with no passthrough cards`, `every story body saves back byte-identically unedited`, `every story body passes WordPress's validator`, `every story body still passes WordPress's validator once Quill saves it` — over the finished story post, its opening, and every other post, page and local draft.
- `the story post opens with the blocks the spec lists` — captioned lead image, paragraph, pull quote, Tabs (Day 1–3), Columns, table, three-image gallery, in that order; a footnote in the prose; no Accordion (the video's write beat adds it).
- `the finished post ends with the closing section` — `finished()` is the opening with the typed closing section before the footnotes.
- `shorter targets a paragraph` — the block at `shorterIndex` is a paragraph whose text is the recorded Shorter source.
- `the lists match the demo` — 6 posts, 4 pages, 3 local drafts (one a page), one draft page.
- `no filler copy`, `every media reference resolves`.

## JS live demo build tests (4 tests)

File: `Scripts/test-live-demo-build.js` · builds with `Scripts/build-live-demo.js`

`site/demo/` is committed and generated; these fail when it is stale or loses its Content-Security-Policy.

- `site/demo matches a fresh build` — a build into a temporary folder has the same files, byte for byte.
- `editor copy is the source plus one CSP line` — removing the policy line leaves `Sources/QuillKit/Resources/editor.html` exactly.
- `every generated html page carries its CSP` — the window and editor pages carry theirs, and no generated page or script contains `eval(`.
- `the window has no stage-only parts` — none of the video's preview, back button, upload pill, drag ghost, pointer, captions, opening or closing; the editor frame points at `editor/editor.html`.

## JS live demo model tests (21 tests)

File: `Scripts/test-live-demo-model.js` · module: `video/demo/demo-model.js`

The demo's state without a DOM, each rule as the app has it.

- Lists and opening: `createState …`, `open from a masthead row switches tab`, `showTab opens the tab's last opened item, or nothing`, `stashing unchanged content clears the stash`.
- Continue Writing (`Masthead.leads`): `leads for drafts`, `leads for pages`, `leads for posts`, `leads for media are none`, `a stashed published page leads pages`.
- Publishing (`PostEditorView`): `publishButton covers the five states`, `saving a local post moves it to posts`, `saving a local page moves it to pages`, `publishing the trip post`, `switching a published post to draft`, `a save makes the stashed content the saved content`, `saving locally keeps the draft where it is`.
- Inspector: `inspector holds one pane`, `leaving the Media tab closes the media inspector`.
- AI replays: `aiEnabled is the trip post only`, `shorter only on the untouched paragraph`, `the recorded evaluation stays on the trip post`.

## JS live demo outline tests (41 tests)

File: `Scripts/test-live-demo-outline.js` · modules: `video/demo/outline-model.js`, `outline-panel.js`

`OutlineModel` is a function-for-function port of `OutlineGeometry` (`OutlineModel.swift`), and these are `OutlineModelTests.swift`'s tests of it, with the same names, inputs and expected values: row identity (10), the ⌘ section tint (3), drags (5), keyboard section and block moves (6), row labels (3) and deleting (13, with removal and insertion mapping). Tests of Swift-only API (decoding, VoiceOver text, announcements, focus requests, AppKit drawing) are not ported. `glyphShapesMatchTheEditorGrip` checks `outline-panel.js`'s glyph shapes against `blockGlyphSVG` in `block-grip.js`, as the Swift suite checks `OutlinePanel`'s. A change to `OutlineModel.swift` needs the same change in `outline-model.js` and its test here.

## JS passthrough tests (65 tests)

File: `Scripts/test-editor-passthrough.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Tests load the real `editor.html` in jsdom and instantiate the live Tiptap editor via `window._tiptapEditor` — the same approach as the JS gallery/keyboard tests — because `gutenbergPassthrough`'s `parseHTML`/`renderHTML` can't be exercised through the pure `editor-transforms.js` helpers alone.

`gutenbergPassthrough` has two parse rules: a non-figure catch-all (`[class*="wp-block-"]:not(figure)`) and, since 2026-08-19, a figure-only rule (`figure[class*="wp-block-"]`) that claims every `wp-block-*` figure except the four in `QUILL_MODELED_FIGURE_CLASSES`. Both halves are covered here, along with guards that neither rule steals an element a real node already claims.

### `gutenbergPassthrough` — class-only markup, no wp: comments (4 tests)

| Test | What it checks |
|---|---|
| `parses into a single gutenbergPassthrough node` | An accordion's `div.wp-block-accordion` (no adjacent comments) parses into exactly one `gutenbergPassthrough` node with `blockLabel: 'Accordion'`, `blockName: null` |
| `round-trips the essential markup through getContent()` | `data-wp-interactive`, the heading toggle class, and list item text all survive a save with no `<!--` comments introduced |
| `an unrelated edit elsewhere in the document does not disturb the passthrough node` | Typing into a paragraph before the accordion doesn't touch the accordion's markup — it's a real schema node, not text riding on the `_rawHTML` safety net |
| `renders a static card, not the raw accordion markup, in the editor DOM` | The live editor DOM shows a `.passthrough-card` labeled "Accordion", not an actual clickable `<button class="wp-block-accordion-heading__toggle">` |

### `gutenbergPassthrough` — comment-wrapped markup (2 tests)

| Test | What it checks |
|---|---|
| `recovers blockName and attrsJSON from adjacent comments` | `<!-- wp:accordion {"autoclose":false} -->`/`<!-- /wp:accordion -->` around the same markup populates `blockName: 'accordion'`, `attrsJSON: '{"autoclose":false}'` |
| `regenerates matching wp:accordion comments on save` | Saving re-emits `<!-- wp:accordion {"autoclose":false} -->`/`<!-- /wp:accordion -->` around the element |

### `gutenbergPassthrough` — nested media blocks survive save (regression) (2 tests)

| Test | What it checks |
|---|---|
| `a wp:image comment nested inside a passthrough wp:group survives getContent()` | A `wp:group` passthrough wrapping a real `wp:image` figure round-trips the nested `<!-- wp:image {"id":42} -->`/`<!-- /wp:image -->` comments and the `<img>` intact, with no `data-quill-passthrough*` marker leaking into the output |
| `surviving through getContent() is stable across repeated saves (idempotent)` | Saving twice in a row produces byte-identical output |

### `gutenbergPassthrough` — does not steal elements other rules already claim (11 tests)

| Test | What it checks |
|---|---|
| `a real gallery figure still parses as galleryBlock, not gutenbergPassthrough` | `figure.wp-block-gallery` still parses as `galleryBlock` |
| `a real image figure still parses as image, not gutenbergPassthrough` | `figure.wp-block-image` still parses as `image` |
| `a real embed figure still parses as embedBlock, not gutenbergPassthrough` | `figure.wp-block-embed` still parses as `embedBlock` |
| `a table wrapped in figure.wp-block-table still parses as a table, not gutenbergPassthrough` | Regression guard for the precedence gap found during planning: the table's figure wrapper has no dedicated rule of its own and relies on `:not(figure)` to stay out of the catch-all's reach |
| `a heading with a wp-block-heading class still parses as heading, not gutenbergPassthrough` | Bare-tag rules (heading, by extension list, quote, code, hr) keep winning regardless of their `wp-block-*` class |
| `a wp-block-list <ul> still parses as a bulletList, not gutenbergPassthrough` | `ul.wp-block-list` → `bulletList` |
| `a wp-block-list <ol> still parses as an orderedList, not gutenbergPassthrough` | `ol.wp-block-list` → `orderedList` |
| `a wp-block-footnotes <ol> still parses as footnotesList, not gutenbergPassthrough` | `ol.wp-block-footnotes` → `footnotesList` |
| `a wp-block-quote blockquote still parses as a blockquote, not gutenbergPassthrough` | `blockquote.wp-block-quote` → `blockquote` |
| `a wp-block-code <pre> still parses as a codeBlock, not gutenbergPassthrough` | `pre.wp-block-code` → `codeBlock` |
| `a wp-block-separator <hr> still parses as a horizontalRule, not gutenbergPassthrough` | `hr.wp-block-separator` → `horizontalRule` |

### `gutenbergPassthrough` — unmodeled blocks on tags core nodes also match (3 tests)

| Test | What it checks |
|---|---|
| `a wp-block-social-links <ul> parses as gutenbergPassthrough, not a bulletList` | A `<ul>` the list extension would otherwise claim is recognised as an unmodeled block instead |
| `its anchors and icons survive a save that round-trips through Tiptap` | The social links' `<a>`s and inline SVG icons come back unchanged |
| `an unmodeled <pre> block (wp-block-verse) is preserved, not turned into a code block` | `pre.wp-block-verse` stays a verse block rather than being rewritten as a code block |

### `gutenbergPassthrough` — figure-rooted blocks Quill does not model (5 tests)

Before 2026-08-19 the catch-all excluded every `<figure>`, on the assumption Quill modeled them all. It models four. Every other `wp-block-*` figure was destroyed on save; these tests pin the fix.

| Test | What it checks |
|---|---|
| `a wp:playlist figure parses to gutenbergPassthrough, not shredded into loose nodes` | WordPress 7.1's new Playlist block becomes one passthrough node instead of a pile of loose paragraphs |
| `a wp:playlist figure survives a save byte-for-byte, comments and all` | The figure, its `<!-- wp:playlist -->` comment pair, and its `<figcaption>` all come back intact |
| `an audio figure is preserved rather than reduced to its caption text` | Regression: `figure.wp-block-audio` used to collapse to a bare `<p>` holding only the caption. Asserts `<audio>` and `figcaption.wp-element-caption` are still direct children with the right caption text, nothing hoisted out, and no `wp-block-image` class added |
| `a video figure is preserved rather than emptied` | Regression: `figure.wp-block-video` used to collapse to an empty `<p>` |
| `a pullquote figure stays a pullquote instead of being rewritten as a quote` | Regression: `figure.wp-block-pullquote` was silently rewritten as `blockquote.wp-block-quote`. Asserts `figure > blockquote > p`/`cite` nesting and text, the body child count, and that no `wp-block-quote` class is stamped on |

### `gutenbergPassthrough` — modeled figures still go to their own nodes (4 tests)

Specificity guards for the new figure rule: the four figures Quill does model must never reach the catch-all.

| Test | What it checks |
|---|---|
| `a wp-block-image figure still parses as an image` | `figure.wp-block-image` → `image` |
| `a wp-block-gallery figure still parses as a galleryBlock, nested image figures included` | `figure.wp-block-gallery` → `galleryBlock`, with its nested image figures intact |
| `a wp-block-embed figure still parses as an embedBlock` | `figure.wp-block-embed` → `embedBlock` |
| `a wp-block-table figure still parses as a table` | `figure.wp-block-table` → `table` |

### `gutenbergPassthrough` — figure blocks and the rest of the document (4 tests)

| Test | What it checks |
|---|---|
| `a playlist figure is stable across repeated load/save cycles` | Idempotency: the `wp:playlist` comment-pair count is unchanged across two save cycles (no comment stacking) |
| `passthrough figures keep their position among modeled blocks` | Asserts the exact top-level node-type sequence and output element/class sequence `p, figure.wp-block-audio, h2.wp-block-heading, figure.wp-block-image, p` — a passthrough figure does not migrate to the top or bottom of the document |
| `an unmodeled figure containing an img is not rewritten into an image block` | The passthrough stash shields a third-party figure that happens to hold an `<img>`: arbitrary attributes are kept, an empty `<figcaption>` is not pruned, and no `data-quill-passthrough*` marker leaks |
| `a classic figure with no wp-block class still parses as an image` | Guards the new `figure[class*="wp-block-"]` selector against claiming classic-editor image markup |

---

### `a locked card is labelled by its custom name` (4 tests)

A top-level card and a card nested in a Column read the block type then its `metadata.name` (`Cover: Hero`); without one they read the block type; a name holding markup shows as text.

### `a locked card is one row without its text` (3 tests)

A Cover card, top-level or nested in a Column, shows no text from inside it and is drawn as a single row; a Custom HTML card still shows its markup in the monospaced box (`has-peek`).

### `synced pattern cards` (20 tests)

| Test | What it checks |
|---|---|
| `a load posts each ref once` / `a post without synced patterns posts nothing` / `each load posts a higher generation` | `requestSyncedPatterns({ generation, refs })` |
| `before a result the card is loading, with a working edit button` | The button posts `openSyncedPattern({ ref })` before any fetch answers |
| `a loaded result titles every card with that ref` / `an empty title falls back to the ref` / `a pattern that is gone says so and has no button` / `a failed fetch keeps the button` | The spec's table of states |
| `a result changes neither the content nor the history` | `editor.state` is the same object: no transaction at all |
| `a result for a ref not on the page changes nothing` | |
| `a ref too large to be an ID is not a synced pattern` | `syncedPatternRef` takes a positive safe integer, so one bad ref cannot make Swift's `[Int]` cast drop the whole request |
| `a card pasted in after the load asks for its pattern` | A new card's view requests any ref not yet asked for this load |
| `a card deleted while its fetch is out shows the result once undo brings it back` | A result for a ref this load asked for is kept with no card showing; otherwise the restored card stayed on loading for good, since its ref was already asked for |
| `a late result from an earlier load cannot overwrite the next post's card` | Load generation, with both posts using the same pattern |
| `a result from the last post never shows on the next one's card before its own arrives` | Results are cleared before the next `setContent`, since ProseMirror may reuse an identical card's view |
| `the synced pattern saves back byte for byte after an edit elsewhere` | |
| `a code view edit that adds a synced pattern asks for it and shows it loading` | Leaving code view after an edit posts one `requestSyncedPatterns` for the new ref; the card reads `Synced pattern` until `setSyncedPattern` titles it |
| `a code view edit retires the results of the load before it` | The edit bumps the generation, redraws the card as loading, and ignores a late result from the earlier generation |
| `opening and closing code view without an edit asks for nothing` | No `requestSyncedPatterns` post |
| `a shortcode card shows its text as a preview and a synced pattern card does not` | The shortcode card has `has-peek` and its text; the synced pattern card has neither |

---

## JS paste tests (167 tests)

File: `Scripts/test-editor-paste.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Loads the real `editor.html` in jsdom and drives the live Tiptap editor, covering both clipboard branches — `transformPastedText` and `transformPastedHTML` (see the paste-path gotcha in `Sources/QuillKit/Resources/CLAUDE.md`) — plus `window.insertMarkdown`. Assertions are made against a flattened string form of the resulting ProseMirror document, so structure and text are both pinned.

**jsdom caveat:** jsdom has no `DataTransfer`, so the suite hand-builds `event.clipboardData`. It therefore exercises the flavors the tests construct, not what WKWebView actually delivers (RTF, webarchive, Word conditional-comment HTML, syntax-highlighted HTML from code editors). Treat green here as weaker evidence than the keyboard suite, and confirm real pastes in the app.

### `paste into footnotes` (6 tests)

| Test | What it checks |
|---|---|
| `multi-line plain text stays inside the footnote` | Blank-line-separated text collapses into the one footnote item instead of breaking out into body paragraphs |
| `single-line plain text is inserted unchanged` | One line keeps its own edge spaces, as in a title; only line breaks become spaces (cpoteet/Quill#27) |
| `one line of HTML keeps the spaces at its edges (cpoteet/Quill#27)` | `<span> by&nbsp;</span>` goes in as ` by` plus U+00A0: the flatten's `.trim()` deleted both |
| `block HTML is flattened into the footnote` | A heading and a list paste in as plain text — the pre-existing `transformPastedHTML` guard |
| `CRLF and lone-CR line endings collapse the same way` | Windows and old-Mac line endings behave like `\n` |
| `escaped markup in pasted HTML stays text in the footnote` | `&lt;b&gt;literal&lt;/b&gt;` pastes as the literal text `<b>literal</b>`, not bold: the flatten escapes the text it puts back in as HTML |

### `paste into the body is unaffected` (4 tests)

| Test | What it checks |
|---|---|
| `multi-line plain text still becomes one paragraph per line` | The footnote handling did not change ordinary paste |
| `single-line plain text is inserted as-is` | One paragraph, no wrapping |
| `block HTML keeps its structure` | A heading and a list arrive as a heading and a list |
| `a line holding only spaces between two lines leaves no empty paragraph` | A line of spaces and a tab between two lines of pasted plain text is dropped, not turned into an empty paragraph |

### `window.insertMarkdown` (15 tests)

| Test | What it checks |
|---|---|
| `converts headings, lists and inline marks` | Headings, list items and bold/italic all survive conversion |
| `converts blockquotes, fenced code and horizontal rules` | Each becomes its own node type |
| `emits no blank paragraphs between blocks` | No empty paragraphs padding the output |
| `converts tables` | GFM tables become real table nodes |
| `keeps images, matching what an HTML paste does` | Image handling is consistent with the HTML paste path |
| `an image on an empty line replaces that line instead of leaving an empty paragraph` | marked's `<p>` around an image is removed before insert, so no empty paragraph is left above the image |
| `an image inside a line of text splits it around the image` | Text before and after an inline image become their own paragraphs |
| `a linked image on its own line keeps its link` | Unwrapping the `<p>` keeps the `<a>` around the image |
| `aligned table columns save as valid Gutenberg table markup` | GFM column alignment saves as `has-text-align-*` plus `data-align`, and WordPress's validator accepts it unchanged |
| `task list checkboxes degrade to plain list items` | Quill has no task-list node, so checkboxes become ordinary items rather than raw text |
| `strips raw script tags in the source` | `<script>` in Markdown source does not reach the document |
| `refuses inside a footnote and leaves the document untouched` | Refusal is total — no partial insert |
| `refuses inside a code block and leaves the document untouched` | Same for code blocks |
| `reports empty input without touching the document` | Empty input is reported, not inserted |
| `inserts at the cursor rather than replacing the document` | Existing content survives the insert |

### `paste into a title, label or caption stays on one line` (25 tests)

A tab label, button, details summary, accordion heading, quote citation and image caption hold inline content only. `_pasteMustBeInline()` makes `transformPastedText` and `transformPastedHTML` flatten a paste there to one line, as they do in a footnote.

| Test | What it checks |
|---|---|
| `multi-line plain text pasted into <node> joins with spaces and leaves its block whole` (6 tests) | One test per node: the top-level block count is unchanged, the lines are joined with a space at the caret, and the save passes WordPress's validator |
| `paragraphs of HTML pasted into <node> become one line that keeps its inline formatting` (6 tests) | The same for two pasted paragraphs, with the bold word still bold |
| `escaped markup in the pasted HTML stays text, never becomes a tag` | Escaped `<b>` and `<img>` in a tab label stay literal text; unescaped, the image split the tabs block |
| `one line of plain text keeps its own spaces, non-breaking ones too` | ` by ` with a U+00A0 pasted into a citation keeps every space; only line breaks are collapsed |
| `one line of HTML pasted into <node> keeps the spaces at its edges` (6 tests) | `<span> by </span>` goes in as ` by ` in every one of these nodes, and the save is valid (cpoteet/Quill#27) |
| `an edge space counts only when it is in the copied text, not at a block edge or between blocks` | Bare text, bold, `&nbsp;`, WebKit's `Apple-converted-space` spans, a `<meta>` before the text and a block a ProseMirror copy left open (`data-pm-slice`) keep their edge spaces; a closed `<p>`'s edge spaces and the whitespace between blocks do not |
| `a leading space WebKit dropped from the HTML comes back from the plain text` | What real WebKit delivers for `<span> by </span>` (`by` plus an `Apple-converted-space`, its leading space gone) with plain text ` by ` goes in as ` by ` |
| `the plain text adds no space when it is not the same line as the HTML` | A plain flavour with other text, or more than one line, adds nothing |
| `Quill's own copy of a phrase pastes into a citation with its spaces` | ` by ` copied in Quill (`<p data-pm-slice="1 1 []">`, the cleanup skipped) keeps both spaces |
| `a heading still splits into blocks, as in the block editor` | A heading is not one of these, so a paste there still becomes a heading and a paragraph |

### `a drop is shaped by where it lands, not by the caret` (10 tests)

ProseMirror runs the clipboard hooks for a drop from another app too, parsing at the drop point, but a drop leaves the caret where it was. Each test drops through ProseMirror's own drop handler with `posAtCoords` stubbed to the drop point (jsdom has no layout). The suite's `before()` stubs `getClientRects` on `Text` and `Range`, because ProseMirror's drop focuses the editor and a focused editor measures the selection on every later dispatch; without the stub every later test's paste threw inside `updateState` and dispatched nothing.

| Test | What it checks |
|---|---|
| `dropped into a tab title with the caret in the body, paragraphs join into one line` | Two paragraphs of HTML dropped at a tab title's start: the title reads `line one line twoTab 1`, the top-level blocks are unchanged (the Tabs block is not split) and the save is valid |
| `dropped into the body with the caret in a tab title, paragraphs stay paragraphs` | The same HTML dropped after `Body`: two paragraphs, `Bodyline one` and `line two text`, not one flattened line, and the tab title is untouched |
| `dropped into the body with the caret in a list item, paragraphs do not become list items` | Exact top-level blocks `bulletList, paragraph, paragraph` and the list item still `Item`: `pastedBlocksAsListItems` follows the drop point, not the caret |
| `plain text dropped into a citation with the caret in the body joins into one line` | `transformPastedText`'s flatten follows the drop point: the citation reads `line one line twoWho` and the blocks are unchanged |
| `dropped on an empty line with the caret in text, the first block replaces the line, class and all` | `_isEmptyTopLevelParagraph` follows the drop point: two paragraphs dropped on an empty `has-x` line replace it, and the first keeps neither the line's `class` nor its `rawAttrs` |
| `dropped mid-line with the caret on an empty line, a leading heading joins the line` | The reverse: dropped after `Body`, the heading's text joins the line (`BodyHead`) and the empty line the caret was on is untouched |
| `dropped into a list item with the caret in the body, paragraphs become list items` | `pastedBlocksAsListItems` follows the drop point into the item: `Itemline one`, then `line two` as a second item |
| `dropped into a table cell with the caret in the body, blocks become lines in the cell` | `_asCellLines` follows the drop point: a heading and a paragraph become `a1Cell heading`, a break, `First` in the cell |
| `after a drop into a tab title, a Markdown rule typed in the body still fires` | The drop point is forgotten once the drop is over: `# h` typed in the body's last line makes a heading |
| `a footnote marker dropped into a footnote with the caret in the body is dropped from it` | `_isInFootnote` follows the drop point: the dropped text goes into the note without its marker, and the body's own marker stays |

Guards: `_recordDropContext` (a capture-phase `drop` listener on `document`, ahead of ProseMirror's handler), `_pasteContext()`, `_pasteMustBeInline`, `_isInFootnote($from)`, the `listItem` check in `transformPastedHTML` and `_isEmptyTopLevelParagraph` in `transformPasted`. Checked in real WebKit with a `WKWebView` probe that dispatches a `DragEvent` carrying a real `DataTransfer` at the on-screen point: before the fix the tab-title drop split the Tabs block and the body drop was flattened; after it, both land as above.

### `one line of HTML pasted mid-paragraph keeps its edge spaces` (3 tests)

| Test | What it checks |
|---|---|
| `as the HTML marks them, or as only the plain text does` | ` by ` pasted between `Painted` and `Van Gogh` as a bare span, WebKit's `Apple-converted-space` shape, WebKit's shape with the leading space dropped (recovered from the plain text) and bold all keep both spaces (cpoteet/Quill#27) |
| `block HTML still trims its edges` | `<p> by </p>` goes in as `by`, as before |
| `the save stays valid` | WordPress's validator passes the result |

### `paste into a code block preserves line breaks` (1 test)

| Test | What it checks |
|---|---|
| `multi-line plain text keeps its newlines inside a code block` | Newlines are not collapsed into spaces the way they are in a footnote |

### `plain text that is a numbered list` (12 tests)

Plain text whose every line carries the next number pastes as a list, through the HTML paste path (cpoteet/Quill#26). Tiptap 3's own `OrderedList` paste plugin stays off: it inserted the list straight from the clipboard, into code blocks, footnotes and headings too. See `docs/paste.md`.

| Test | What it checks |
|---|---|
| `pastes into an empty paragraph as one list that saves as a valid core/list` | `1. one` / `2. two` between two paragraphs becomes one `orderedList` in one transaction, and the save passes WordPress's validator |
| `keeps the first number as the start, and takes 1) markers, CRLF and blank lines` | `3. x` / `4. y` saves `start: 3` (valid); `1)` markers, CRLF and blank lines between items all convert |
| `item text is text, never markup` | `<b>x</b> & y` in an item stays literal text |
| `joins the list, quote or column the empty paragraph is in` | An empty item adds the pasted items to its list (also when it is the list's only or first item), an empty nested item to its nested list, and an empty paragraph in a quote, even its only one, or at a column's start gets the list inside it |
| `at the start of a quote with a citation, the quote and citation stay` | The list lands inside the quote, before the `cite` |
| `a lettered or roman list pastes as core writes one, and passes WordPress's validator` | `a.`, `A.`, `i.` and `I)` lists save `list-style-type:<type>` plus `"type":"<type>"` in the delimiter, as core and the Word-list conversion write them; `iv.` / `v.` keeps `start: 4`, and the editor draws the letters (cpoteet/Quill#27, item 3) |
| `a list starting at a letter other than a stays paragraphs` | `c.` / `d.` is not a list to Tiptap's parser, so it stays text |
| `stays one paragraph per line anywhere else` | Pre-change values: one line (`1. Introduction`, `C. Smith`), a skipped number, a line without a marker, mid-paragraph, over selected text, a heading, a code block and a table cell |
| `a Group holding only an empty paragraph gets the list inside it` | A Group is `isolating`, so the list stays inside it rather than replacing it |
| `in a footnote it stays inline text` | The footnote flattening still applies |
| `a clipboard that also carries HTML pastes that HTML` | The plain flavour is used only when there is no `text/html` |
| `a details body, a tab panel and an accordion panel take the list; a pullquote keeps paragraphs` | The hosts that open with a title take the list inside them; a pullquote, which holds paragraphs only, keeps one paragraph per line |

### `where a paste came from` (4 tests)

Every ProseMirror or Tiptap app (Confluence, Substack, GitLab) writes `data-pm-slice`, and WebKit keeps it, so the marker alone does not mean the copy was Quill's. A paste is Quill's own only when it carries the marker **and** its `text/plain` matches, whitespace-normalised, the text of Quill's last copy or cut. See `docs/paste.md`.

| Test | What it checks |
|---|---|
| `another ProseMirror editor's copy is cleaned like any outside paste` | HTML carrying `data-pm-slice` with no Quill copy behind it goes through `cleanPastedHTML`: inline styles, spans, a foreign class and the marker are gone, a bold span becomes `<strong>`, and WordPress's validator finds no problem |
| `the same markup pasted right after a Quill copy of other text is still cleaned` | A Quill copy of one passage does not vouch for a later paste of different text that carries the marker |
| `Paste as Markdown cleans raw HTML that carries the marker` | `window.insertMarkdown` always cleans, since `cleanPastedHTML` no longer checks the marker itself |
| `a copy holding a line break is still recognised as Quill's own` | The remembered text comes from the editor's own clipboard text serializer, which writes a hard break as `\n`; `textBetween` drops it, so a copy with a `<br>` would be cleaned as an outside paste and lose carried attributes such as `metadata` |

### `copy and paste inside Quill` (40 tests)

One test per `Scripts/fixtures/*.html`: load it, select all, copy through ProseMirror's own copy handler, paste into an empty post, and save. The save must equal the fixture's own save, carry no `data-pm-slice`, and add no validation problem. ProseMirror's clipboard marker used to be saved on the first pasted block, invalidating accordions, galleries, buttons, columns, details, quotes, lists, separators and tabs. A copied table used to come back as classic HTML, because the unsupported-block rule claimed Quill's own `<table class="wp-block-table">` render.

---


### New in `window.insertMarkdown` (8 tests)

| Test | What it checks |
|---|---|
| `blocks on an empty line after text replace that line instead of leaving it empty above them` | The landing line is replaced |
| `raw HTML with an unclosed tag replaces the empty line and bolds nothing after it` | `_closeRawHTMLBlock` (regression row 338): the raw block keeps its own bold, and the saved HTML from `next para` on, list included, is exactly unbolded |
| `an empty line in the middle is replaced too` | An empty line between two paragraphs is replaced by the list, not left above it |
| `an empty line inside a Quote or Group is replaced inside it` | The landing line is replaced in place, so a heading and paragraph typed on an empty line in a Quote, or a heading and raw HTML in a Group, stay inside the container (regression row 346). The text after the Group's raw block is `paragraph("after")`, a paragraph of its own with no leading space (regression row 349) |
| `text beside raw HTML in a Quote is a paragraph in the quote, not its citation` | `# H`, `<div>raw</div> after`, `next` on an empty quote line and after a quote line with text: heading and three paragraphs, all inside the quote, no `cite` (regression row 349) |
| `a Markdown table pasted into a cell fills the grid, as the same table pasted as HTML does` | In an empty and a non-empty first cell, `insertMarkdown` of a GFM table returns `ok` and the document equals an HTML paste of marked's output for the same table: the grid filled from the cell, no nested table (regression row 350) |
| `Markdown on an empty line in a list item goes after the list, and in a table cell becomes lines` | A heading has no place in a list item or a cell: from a list item the blocks go after the list, and in a cell they become `Head`, a break, `para` (regression row 346) |
| `a raw table split by a blank line keeps both rows` | Closers only, never a DOM round trip, since one table can span two raw HTML tokens (Codex review) |

### `a paste over a selection that ends at the start of the next block` (8 tests)

| Test | What it checks |
|---|---|
| `leaves the next block and its text alone` | `_trimSelectionOffNextBlock`: the code block after the selection is not joined into the paste, and its `**stars**` are not bolded (regression row 336) |
| `a plain-text paste leaves it alone too` | The plain-text branch: the whole document is `Bone`, `two`, `DDD` |
| `a separator inside the selection is replaced, and the next block still left alone` | The trim ends after a block atom inside the selection, so a selected separator just before the next line is replaced by the paste; `CCC` is untouched (regression row 347) |
| `a preserved block inside the selection is replaced too` | The same for a `gutenbergPassthrough` card (regression row 347) |
| `a separator before the selection starts is not reached` | Only atoms from the selection's start on count: a separator ahead of it stays |
| `Paste as Markdown over it leaves the next block alone too` | `insertMarkdown` trims as well; the whole document is compared |
| `a selection of only the break between two lines pastes at the end of the first` | A selection of nothing but the break collapses to the end of the first line, so the paste joins neither (`BBBx`, `CCC`) |
| `a selection that ends inside the next block still joins it` | A real cross-block selection still joins |

### `text beside a block in a paste is a paragraph of its own` (12 tests)

| Test | What it checks |
|---|---|
| `pasted into a Quote, text after a block is a paragraph in it, not its citation` | `wrapLooseRootRuns` (regression row 349): `<p>one</p>tail` into a quote gives `blockquote(paragraph("qone"),paragraph("tail"))`, no `cite`, nothing pushed out |
| `in the body the paste is as before: text first joins the line, text after a block is a paragraph` | `lead<p>mid</p>tail` in the body: `qlead`, `mid`, `tail` |
| `a paste with no block at all stays inline and joins the line` | `<b>bold</b> word` in a quote joins the quote's line, unwrapped |
| `the cleanup wraps each run beside a block, and leaves whitespace between blocks alone` | `cleanPastedHTML` exactly: each run after a block becomes its own `<p>`, inline marks kept; a paste with no block is unchanged |
| `an image or picture after a block, with no text beside it, is left to the parser` | A text-less run is not wrapped: `hoistBlockImages` knows no `<picture>`, and a wrapped one was dropped whole (caught by the `web-images` capture in `test-editor-paste-sources.js`); the image still arrives |
| `a picture in a run with an image and text after a block keeps its image` | `<p>a</p><picture><img></picture><img>tail` keeps both images and `tail`: a `<picture>` is a boundary in `PASTE_ROOT_BLOCK_TAGS`, never wrapped into a run `hoistBlockImages` would drop it from (regression row 349) |
| `an image inside an inline wrapper beside another image is kept, in a run or a paragraph` | `<b><img></b><img>tail` after a block, as a loose run and inside a pasted `<p>`, gives two image blocks and `tail` with no empty paragraph: `hoistBlockImages` hoists the images out of a piece with no text instead of dropping the piece (it did on HEAD for the `<p>` too; regression row 349) |
| `an image hoisted out of a piece with no text keeps the link around it` | `cleanPastedHTML` exactly: a linked image inside `<b>` beside another image comes out as `<a href><img></a>`, and a link holding two images comes out once; pasted, the first image block has `linkHref` and the second none (fails with the link step removed from `hoistBlockImages`; regression row 349) |
| `text after a pasted player becomes a paragraph after the player's closing delimiter` | `<p>a</p><video>tail`: a comment ends a run in `wrapLooseRootRuns`, so `<!-- /wp:video -->` stays outside `<p>tail</p>` and the saved post's delimiters pair up (fails with the comment branch removed; regression row 349) |
| `a break at the edge of the text after a block is dropped, one inside it is kept` | `<p>one</p><br>tail<br>end<br><p>last</p>` gives `tail`, BR, `end` in one paragraph with no hard break at either end: `wrapLooseRootRuns` leaves a run's edge `<br>`s and whitespace outside the new paragraph, where `removeEmptyPastedBlocks` drops them (regression row 349) |
| `pasted into a citation, text after a block keeps its trailing space` | `<p>one</p>tail ` pasted after `W` in a `Who` citation gives `Wone tail ho`: the cleanup gets `inline` for a flattened destination and wraps nothing, so the edge space is not read as paragraph layout (regression row 349) |
| `text before the first block is left unwrapped, to join the line it lands on` | ` lead<p>x</p>` is unchanged by the cleanup, edge space included, and in a quote `lead` joins the caret's line |

### `blocks pasted into a table cell become lines` (11 tests)

| Test | What it checks |
|---|---|
| `a heading, paragraphs and a list become lines with breaks` | `_asCellLines` (regression row 337) |
| `a pasted table still fills the grid from the cell` | A table on its own is cells |
| `a cell range copied in the editor still fills the grid` | Quill's own cell copy |
| `Paste as Markdown into a cell writes lines too` | `insertMarkdown` in a cell |
| `a header cell takes lines too` | The same in a `<th>`; the whole document is compared |
| `a table pasted with a paragraph does not nest a table in the cell` | Only a paste that is nothing but tables fills the grid; with text around it, the table's cells become text on the cell's lines (`a1Lead`, a break, `x y`) |
| `a figure with a caption becomes its caption line, with no image block in the cell` | `CELL_LINE_TAGS` makes a `figcaption` a line of its own, and `_asCellLines` turns the image into its alt text first, so the save holds no `wp:image` (regression row 348) |
| `an image with alt text in a pasted figure keeps the alt as text` | The image becomes the line `A cat` (regression row 348) |
| `a Details block becomes its summary line and its body` | `summary` is a line of its own: `a1Sum`, a break, `body` (regression row 348) |
| `blocks copied in Quill and pasted into a cell become lines too` | A heading and paragraph copied through ProseMirror's own copy handler become lines in the cell, and the originals stay |
| `one line of inline HTML in a cell is unchanged` | Inline HTML passes through |

## JS paste source tests (61 tests)

File: `Scripts/test-editor-paste-sources.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Pastes the clipboards in `Scripts/fixtures/paste/` (what WKWebView handed the editor, from Word, Google Docs, web pages, a WordPress front end, VS Code, chat apps, Notes, the block editor and TextEdit) into the real editor in jsdom, and judges each save with WordPress's own validator. What the cleanup does is in `docs/paste.md`.

| Group | Tests | What it checks |
|---|---|---|
| `every captured clipboard pastes as valid, clean Gutenberg markup` | 16 | One per source: no validation problem, WordPress would save it back unchanged, no foreign style, attribute, class, bare span or empty paragraph, and every word of the plain-text flavor is kept (the chat apps' "Copy code" and language labels excepted) |
| `what each source becomes` | 9 | Word lists become nested core lists with a lettered sub-level; Word and Docs alignment becomes core's `textAlign`; Word's formatting becomes plain marks; VS Code becomes one code block; chat-app code keeps its code and drops the label and copy button; Docs' not-bold wrapper does not bold everything; WordPress emoji become the character; a phrase lands inside a paragraph with its word spaces; a front-end copy loses its render-only classes and gets its embed back |
| `paste fallbacks` | 7 | WebKit's empty HTML for a closed `<details>` falls back to the plain text, short or long; its extra wrapper around an open `<details>` is dropped; a YouTube URL in an empty paragraph becomes an embed, and stays a link in a sentence or for an unknown host; plain text pasted into an empty formatted paragraph keeps that paragraph's alignment, since `transformPasted` leaves a plain-text slice open |
| `pasted images the site does not host yet` | 8 | A screenshot is sent for upload with no token and nothing inserted yet; a `data:` image in pasted HTML is sent with a token and `resolvePastedImage` swaps in the upload's URL and id, and so is one a pasted heading keeps inline (an `inlineImage`, run-log issue 10), where the swap replaces an earlier `wp-image-N` class with the upload's and keeps the other classes; an unreadable `file:` image is dropped; an image Swift gave up on (`forgetPastedImage`) is sent again when pasted again; one undo after the upload lands takes back the whole paste, not just the swap from base64 to the uploaded file; a redo brings back the uploaded file, not the base64 |
| `outside HTML cannot reach Quill internals` | 1 | Pasted `data-quill-block-attrs`, event handlers and `javascript:` links never reach the save |
| `pasting into a list item` | 5 | Pasted blocks become further items, not paragraphs packed into one `<li>`; a single pasted paragraph joins the item; a quote's paragraphs pasted with other blocks become items of their own; a quote pasted alone becomes items too; a quote's citation, bare text, headings and nested lists all survive as items |
| `pasting blocks into a paragraph` | 2 | The first block pasted into an empty top-level paragraph replaces it and keeps its attributes, as in the block editor; pasted into a paragraph with text, it still joins that paragraph |
| `cleanPastedHTML structure` | 8 | A video or audio player becomes a core block and one the site cannot reach (`file:`) is dropped; Vimeo, privacy-mode YouTube and Spotify frames become embeds of their page URL and any other frame is dropped; colour and size presets become delimiter attributes in core's order; `mark.has-inline-color` keeps a background, and its own colour only when no preset class names one; hidden and screen-reader text is dropped, and a button keeps its label unless it is a copy button; a front-end footnote's back-link is dropped and the note keeps its text; a table cell's alignment becomes core's class and `data-align`, written ahead of `scope` and `colspan`; a Word list that starts past one keeps its start number |
| `pasted table cells hold text, as core cells do` | 1 | A list and a nested table inside a cell become lines, and a cell image its alt text |
| `inline <cite>` | 2 | Wikipedia's inline citations stay inside their reference items and what follows stays outside; a quote's `<cite>` is still a citation |
| `block links` | 1 | A card link around blocks becomes the same link inside each block, with no empty paragraphs |
| `custom elements` | 1 | A site's custom-element wrappers leave neither empty paragraphs nor broken lines |

---

## JS footnotes tests (60 tests)

File: `Scripts/test-editor-footnotes.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Loads the real `editor.html` in jsdom. `core/footnotes` is a dynamic block with no `save()`, so the bodies live in post meta rather than in `post_content`: Quill sends `<!-- wp:footnotes /-->` plus a `meta.footnotes` JSON array. The full contract is in `docs/footnotes-meta.md`. The split crosses `setContent`, `getContent`, `getFootnotes()` and code view, so none of it is reachable from the pure helpers.

| Group | Tests | What it checks |
|---|---|---|
| `the transform helpers reach the editor as globals` | 1 | `extractFootnotes`/`inlineFootnotes` are callable in the page — the classic-script global-exposure boundary |
| `loading a post with native footnotes` | 5 | A delimiter plus meta becomes an editable list; the block is not frozen into an unsupported card; a delimiter with **no** meta and no markers falls through to a passthrough card instead; markers with no meta load as an editable list with an empty note each and no card, and a note written there saves with one delimiter and no stray paragraph (run-log issue 12) |
| `saving` | 9 | `post_content` carries the delimiter and never the list; `getFootnotes()` matches what core stores; an edited body reaches the meta; the marker keeps core's `<fnId>-link` anchor; no backref is written into `post_content`, because WordPress renders it; an unedited post saves back byte-identically; an unsupported block with single-quoted attributes beside the footnotes is saved byte for byte after an edit (the list is spliced in at the delimiter, not by re-serializing the post); a second load/save cycle is idempotent; deleting the last marker clears the meta rather than stranding it |
| `migrating a legacy inline list` | 3 | A post written before the move is left exactly as it was until it is edited; the first edit moves the bodies into meta and the list out of the content; the legacy backref anchor does not survive into the meta |
| `two footnotes` | 3 | Both bodies load in meta order, survive a round trip in order, and the markers renumber 1, 2 |
| `copying and pasting a footnote marker` | 11 | A pasted copy of a marker gets an id of its own and a copy of the note, with unique `-link` anchors and links and one meta entry each (cpoteet/Quill#25); one undo removes the paste and the new note; the marker already in the post keeps its id even when the copy goes in before it; two pastes give three notes; the whole post pasted into itself leaves one footnotes list, the post's own, where it was, so a note edited after the copy keeps the edit; a cut and paste keeps the id and the note, but a note cut in one post never comes back in another; a marker pasted into a footnote entry is dropped; a dropped copy is renamed like a pasted one (ProseMirror's own drop handler, with `posAtCoords` stubbed for jsdom); a post that loads with a repeated id saves as it was, and typing does not rename it |
| `inserting a brand-new footnote` | 3 | A post with none gains the delimiter and a meta entry, the marker anchors to the id core renders the backref for, and typing reaches the meta body |
| `code view shows what will actually be saved` | 8 | Code view shows the delimiter rather than the list (`_enterCodeView` builds its own source string, so `getContent`'s extraction had to be duplicated there); entering and leaving without editing keeps the meta; the list comes back in the visual editor afterwards; a list typed in code view sends its bodies to Swift (any ID, not only `fn-<uuid>`), a typed delimiter plus list gives one delimiter and no card, and code view shows the delimiter again afterwards |
| `backref chrome in the editor` | 9 | A press on a footnote's number (the list marker, left of the item's box) puts the caret after its marker, as the ↩ does; a press on the note's text does not (cpoteet/Quill#24, bug 7). The trailing break stays in layout so an empty item keeps its caret (hiding it makes the item uneditable in WebKit); the backref is hidden through a node-view class rather than a `:has()` on the break, which WebKit does not re-evaluate when the break goes; the class tracks the item emptying and filling; the backref and marker opt out of the ⌘-held underline affordance, specifically enough to beat the rule they override; the backref is never serialized into `post_content` |
| `code blocks in dark mode` | 1 | A code block's `<code>` has no inline-code shading in dark mode: `body.dark .ProseMirror code` outranked `.ProseMirror pre code` |
| `link colour is defined once per theme` | 3 | Both themes declared as variables on `:root` and `body.dark`; prose links, footnote markers and backrefs all read the variable; nothing carries a hard-coded colour |

---

## JS inline format tests (24 tests)

`Scripts/test-editor-inline-formats.js` — the real `editor.html` in jsdom. Covers the
inline marks Quill has no toolbar control for, and the Link mark's attribute carrier.

| Test | Checks |
|---|---|
| `<sub>`, `<sup>`, `<kbd>`, `<mark>`, `<abbr>` survive a load → edit → save | the `rawInline` mark preserves a tag and its attributes |
| a custom text colour saves exactly as core wrote it | core's `<mark style="…;color:#cf2e2e" class="has-inline-color">` comes back byte for byte after an edit: the style rides as `data-quill-style`, so it is neither re-serialized to `rgb()` nor moved after `class` (issue 16) |
| a custom text colour still shows in the editor | the mark also draws its `style`, which the save drops |
| a custom text colour keeps core's bytes when Quill's own HTML is parsed again | the path a copy and paste inside Quill takes: the carried style wins over the drawn one |
| a blockquote cite still parses as a cite node | the mark does not steal `<cite>` |
| bold, italic, strike, code and links are untouched | the mark does not shadow the core marks |
| the `inline-formats.html` fixture round-trips byte-identically | whole-fixture guard, no edit |
| the fixture keeps every format after an edit | whole-fixture guard, edited |
| title and data attributes survive an edit | the Link mark's `rawAttrs` carrier (F12) |
| the anchor round-trips byte-identically with no edit | carried attributes land in source order |
| the modelled attributes still win over the snapshot | a re-linked anchor takes the new `href`, keeps its `title` |
| a plain link gains nothing | no empty attributes added |
| a link around inline code survives an edit | Tiptap's code mark excluded every other mark, so a post's `<a><code>` lost its link on the first edit |
| bold around inline code survives an edit | the same, for `<strong><code>` |

## JS block settings registry tests (13 tests)

File: `Scripts/test-block-settings-registry.js`
Source: `Sources/QuillKit/Resources/block-settings.js`

Pure Node, no DOM. Guards the registry's own shape before any consumer touches it: every entry names a known `kind`, every `flagClass` declares `class`/`when`/`default`, every `valueClass` pattern contains `{}`, every `attr` names an attribute, and no entry names a block `block-descriptors.js` has no descriptor for. It also reads its own source to fail on a **repeated block key** — a second `buttonBlock:` literal silently discards the first with no runtime error, which cost a real bug.

---

## JS block settings tests (317 tests)

File: `Scripts/test-editor-block-settings.js`
Editor file: `Sources/QuillKit/Resources/editor.html`

Loads the real `editor.html` in jsdom. The registry generates Tiptap attributes, delimiter keys and toolbar controls, so each half has to be exercised where it actually runs.

| Group | What it checks |
|---|---|
| `className survives on container blocks` | The carried class is spliced into the rendered class list and back into the comment, never doubled |
| `the markup decides which classes a block keeps` | A class in the comment's `className` but not on the element is dropped on load, so a class deleted in code view stays deleted; a custom class on the element joins a `className` the comment already has, and a class the block draws itself (`has-text-align-center`) does not; a list gains a class added to its markup, while an image (whose figure carries classes it draws itself) drops a missing class but gains none |
| `registry-generated attributes` | `accordionItem.openByDefault` parses comment-first, renders `is-open`, and settles the wrapper nesting order |
| `the delimiter half comes from the registry` | `attrsFromSettings`/`ownedAttrsFor` replace a hand-written `attrsFrom` |
| `the toolbar control comes from the registry` | A generated control appears only inside its block, reflects the value, and flips it |
| `block styles` | Button, quote, separator, image and table each keep a style through a save, replace rather than stack, and leave the user's own classes alone; an image stays selected through a style change (`the image stays selected through a style change, so its toolbar and popover stay`), with its second-row controls still showing |
| `the tabs default tab` | A control on the panel writing `activeTabIndex` onto the tabs block, with the mark suppressed on a lone tab (where it would be noise) and back the moment a second tab exists. With the caret in a tab title the control is on for that title's own tab (`the control is on in a tab title, for the tab the title belongs to`), pressing it with the caret in the second title writes index 1, and a title with no panel behind it neither throws nor offers the control |
| `a button / a prose link opening in a new tab` | `target` and `rel` as markup only, with core's own `noopener` append-and-trim |
| `the New tab control is gated on the link existing` | The one `showWhen` that names the node's own `href` rather than a sibling setting: hidden on an unlinked button, shown the moment a link is set, hidden again when it is cleared, and left standalone rather than paired with the style toggle |
| `accordion icons propagate to every heading` | Core stores `showIcon`/`iconPosition` twice, so the control writes the block and every heading in one transaction — one undo reverses the lot, and an item added afterwards inherits them. The side control is Left | Right segments with exactly one highlighted, the side the icon is on; pressing the highlighted one changes nothing (`the side the icon is on is the highlighted segment`) |
| `the whole settings fixture corpus` | All forty `settings-*.html` come back untouched with no edit, save idempotently once edited, and (except `settings-separator.html`) save byte-identically once edited. `settings-gallery.html` covers a gallery linked to attachment pages at Medium, a gallery caption, an image class, and a gallery of mixed sizes with a custom link and a formatted caption |
| `a table keeps the style on its figure` | A line height and padding core draws on the table's `<figure>` survive an edit, beside an inner-table style without mixing, and a table with no figure style writes none (cpoteet/Quill#37) |
| `an image keeps wide and full alignment` | `align` wide and full stay in the comment; Align Left on a wide image replaces wide, and turning it off leaves no alignment rather than wide again; the `<img>`'s `style` comes before `title`, and `role` after it, as core writes them (cpoteet/Quill#39) |
| `an unlinked image keeps the "none" core wrote` | An unlinked image whose comment says `"linkDestination":"none"` keeps it; one that says `"custom"` still loses it (`an unlinked image writes no linkDestination`) |
| `sibling blocks are separated by a blank line` | Quill now writes core's blank line between sibling blocks inside a container, and a block that already carries its own delimiters is not given a second one |
| `every class-writing setting claims its class` | A drift guard with no runtime symptom: a setting that writes a class on its node's own root needs that node to claim `class` in `RAW_ATTRS_MODELED`, or the raw-attribute replay puts the source's class list back and resurrects the token the user just turned off |
| `the second toolbar row divides the groups it shows` | GitHub issue 20: every shown group but the first on screen (in CSS `order`, so `#block-controls` counts as last) carries `tb-divided`, and no hidden group does. Two cases: a table cell, and a selected separator, whose `#block-controls` comes before its settings group in the markup |
| `the second toolbar row waits for the mouse button to come up` | Row 2 neither hides nor shows, nor changes its groups, while a press in `#editor-wrap` is held, and updates on mouseup, on `dragend`, or 100 ms after a move with no button down (a lost mouseup). Leaving a table and entering one, each during a press. The flicker itself needs WebKit's layout and is checked by hand (§7, "Second toolbar row during a click") |
| `every registry entry is covered` | Fails if a registry entry is named by no test in this file (before this check) or the containers suite — the drift guard. A block-style setting must have each of its option classes (`is-style-outline`, …) mentioned, since the name `className` is everywhere |

**Recorded limit — sections plus colspan.** When a table has explicit `<thead>`/`<tfoot>` *and* a colspanned body cell, ProseMirror pads every row to a uniform cell count at parse time, so the header and footer each gain a phantom empty cell. This is upstream of anything the save transform can reach; in isolation colspan round-trips correctly and sections round-trip correctly, and only the combination fails. `test-editor-containers.js`'s `RECORDED LIMIT: sections plus a colspan gain a phantom cell` **asserts the phantom cell**, so if it is ever fixed upstream that test fails and points here.

**Blank lines between sibling blocks.** Gutenberg separates sibling blocks with a blank line and Quill now does the same (`sibling blocks are separated by a blank line`). The fixture corpus test still asserts idempotency after an edit rather than byte-identity against the fixture, because several fixtures were captured with single newlines in the gaps.

---


The corpus test counts twenty-nine `settings-*` fixtures. A fixture with a `.saved` sibling (`settings-unclosed-tag`) is compared with that file once edited; `--check-fixtures` does the same.

## Manual / functional test checklists

Run these against a real WordPress test site (or a local Docker WordPress) using an Application Password. Before each pass, quit the running app first — `build.sh` replaces the binary underneath it, so skipping the quit tests the old build:

```bash
pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && open Quill.app
```

> Tip: use a disposable WordPress instance so destructive tests (delete, trash, publish) don't pollute a real site.

### Running the manual pass with an agent

Notes from the 2026-10-10 agent run. Its run log, `docs/manual-test-run-2026-10-10.md`, which the "run-log issue N" notes in this file refer to, was deleted once every issue was closed; `git show 8cb26e2:docs/manual-test-run-2026-10-10.md` prints its final version. Most of §7 can be driven by computer use plus the REST API; a few items need a person.

- **Testing gotchas** (full text in `docs/gotchas.md`): verify saved draft HTML straight from SQLite rather than through the UI; jsdom and Chrome both lie about ProseMirror's empty-node caret; background computer-use clicks do not reach the WKWebView's DOM handlers; the computer-use tool's Cmd+click does not reach the editor as a Cmd+click; scripted clicks do not focus an `NSViewRepresentable`, only real `CGEvent` clicks do; measure the region the user is describing, not the whole strip.
- **Full-screen control is required** for the editor, the Media gallery and Finder drags. Background clicks do not reach the WKWebView or the `NSCollectionView`. Grant Quill, Finder and TextEdit; grant no browser (browsers are read-only for computer use).
- **Check what was saved from outside the app.** For a remote post, fetch `…/wp-json/wp/v2/posts/<id>?context=edit` with an application password; for a local draft, read SQLite (`docs/gotchas.md`). Run `Scripts/wp-validator.js` (`problems(html)`) on the bytes. Keep the REST helper out of the transcript: read `credentials.json` inside the script and never print it.
- **Seed posts from the fixtures** instead of building blocks by hand: `POST /posts` with `Scripts/fixtures/*.html` as `content`, then open the post in Quill, type one character in the first paragraph, ⌘S, and diff the raw content. This covers most of §7.3 and §7.24 in minutes. Start every fixture post with an ordinary paragraph to type into.
- **Test files.** Make a folder with a PNG, a JPEG, a GIF, a TIFF, `IMG_1234.HEIC` and `other.heic` (`sips -s format heic in.png --out x.heic`), a 12 MB PNG, a `.pdf`, a `.docx` (`textutil -convert docx`), a `.txt` and a `.csv`.
- **Drag from Finder** with `left_mouse_down`, three or four `mouse_move` steps with a 0.2–0.3 s `wait` between them, and `left_mouse_up`; without the waits Finder rubber-bands a selection instead of dragging, and `left_click_drag` is too fast. (`left_click_drag` does work for the image resize handles and for a gallery-sheet row grip dragged downwards.) Click a Finder row once to select it, then drag at once. A second click on an already-selected row starts a rename. Drop where the Quill editor is visible, not under the Finder window.
- **Slow or failing network without touching Wi-Fi.** `Scripts/qa-fault-injector.php` is a throw-away mu-plugin: copy it to `wp-content/mu-plugins/`, then write `wp-content/qa-fault.json` (`{"status":503,"match":"/media","method":"POST"}`, `{"delay_ms":5000,"match":"/posts/297","method":"PUT"}`, `{"warn":true}` for a PHP warning in the reply, `"log":true` to log requests to `qa-fault.log`). Quill saves with PUT and uploads with POST. Delete `qa-fault.json` to switch it off, and remove the plugin afterwards. `studio site stop` and `start` give a true "can't connect".
- **Test files** live in `~/Documents/Claude/QuillTestFiles/` (the set above, plus `rich.rtf` and `rich.html`).
- **Forcing the block-risk banner (§7.22):** in code view, replace the content with a paragraph plus `<!-- wp:heading --><p>Not a heading</p><!-- /wp:heading -->` and leave code view. Deleting a card does not raise it.
- **UI traps.** A toolbar button keeps its hover highlight while the pointer is on it; move the caret to see its true state. The sidebar search stays set across ⌘N and section switches; clear it before a test that needs the full list. Settings buttons shift when a caption line appears; screenshot again before clicking Save.
- **A second site** (only for checks that need one): `studio site start` in `~/Studio/codex` (port 8882), make a throw-away application password with `studio wp user application-password create admin "<name>" --porcelain`, and revoke it with `… delete admin <uuid>`. It answers in several seconds per request.
- **Media paging and the 500+ grid:** seed with a loop of tiny PNG `POST /media` calls, then delete them by ID at the end.
- **Thumbnail bandwidth:** `nettop` does not count Quill's loopback traffic, but `nettop -m tcp -n -x -s 1 -L 14 -J bytes_in,bytes_out` shows the Studio node and PHP processes' byte counts.
- **Needs a person.** WordPress's Authorize Application page (browsers are read-only for the agent; replay the redirect instead: `open "quill://authorize?nonce=<nonce from the authorize URL>&site_url=…&user_login=admin&password=<new application password>"`), switching System Settings to Dark (a system setting), and VoiceOver.
- **Timing.** A toolbar click within about a second of typing was ignored on several runs; pause a second after typing before clicking Save Draft, Connect or similar. A Finder `open` leaves Quill behind Finder's window: click Quill's sidebar or press the Finder Dock icon to bring the right one forward before the next drag. In an open panel the first click on **Open** after selecting a row is swallowed; click it twice.
- **Clipboards.** Plain text: `write_clipboard`. A PNG: `osascript -e 'set the clipboard to (read (POSIX file "…/second.png") as «class PNGf»)'`. HTML with its plain-text flavor (what a web page or app puts there): `swiftc -O Scripts/paste-harness/setpb.swift -o setpb`, then `setpb clip.html clip.txt`; the pairs in `Scripts/fixtures/paste/` work as they are. Overwrite the clipboard when you are done with anything secret on it.
- **Typed paths.** `⌘⇧G` in an open panel takes a path (`~/Documents/…/file.png`), then Return.
- **Server down.** `cd ~/Dev/Studio && studio site stop`, and `studio site start` (it prints the admin password; do not copy it into notes, and it may open Safari). The fault injector holds one rule at a time, so a case that needs two faults (a failing save plus a slow upload) cannot be built from it.
- **Toasts are short.** An error toast shows for about 6 s and the featured-image "wasn't set" toast for 2–3 s; take a screenshot every second, not every five.
- Restore `credentials.json` and `ai_settings.json` byte-for-byte after §7.1 or §7.11 (keep a copy before you start; Quill rewrites the files with a different key order), quit the installed `/Applications/Quill.app` if it opened (a `quill://` URL launches it when only the dev build is running), and revoke the application passwords the pass created.

### Rebuilding the testing site

The testing site is Studio's site in `~/Dev/Studio`, at `http://localhost:8881`: a local copy of the live blog (title "Siolon", about 650 posts, the `editorial` theme and the blog's plugins), WordPress 7.1.5 on PHP 8.4. Its content is disposable: no check depends on a particular post, and agents may edit or delete anything on it. Nothing records how it was first made, so keep a backup to rebuild from:

```bash
cd ~/Dev/Studio && studio export ~/Backups/quill-testing-site.zip
```

**From the backup:**

```bash
studio create --path ~/Dev/Studio --name "Siolon" --php 8.4 --skip-browser
cd ~/Dev/Studio && studio import ~/Backups/quill-testing-site.zip
```

**Without a backup:** create the site as above, export the live blog's content from its WordPress admin (Tools → Export, All content), then `studio wp plugin install wordpress-importer --activate` and `studio wp import <export.xml> --authors=create`. The importer fetches media from the live site's URLs; that only reads from production. Theme and plugins don't matter to the checks.

**Then:**
- **The port.** Studio picks it; there is no option to set one. If the new site isn't at 8881, change every place that names it (`grep -rln 8881 CLAUDE.md .claude Scripts video/fidelity docs`), including `CLAUDE.md`, the `manual-test-pass` and `wp-release` skills, `Scripts/wp-release-preflight.sh`, `Scripts/wp-release-checks.sh` and the fidelity scripts in `video/fidelity/`.
- **Connect Quill** the way the `manual-test-pass` skill's setup does it (a new application password written straight into `credentials.json`).
- **The extras, only when a check needs them:** the second site (`studio create --path ~/Studio/codex --name codex`, used at port 8882 above), the fault injector (`Scripts/qa-fault-injector.php`, copied in per check) and WP-Cron off (`DISABLE_WP_CRON` in `wp-config.php`, per check, restored afterwards).
- **The showcase site** ("Slow Miles", port 8883) is separate and rebuilt from the repo: `video/README.md`, "Seed the showcase site".

### 7.1 Authentication & onboarding

**First run.** Move `~/Library/Application Support/Quill/credentials.json` and `ai_settings.json` aside before these checks (never delete them), and put them back afterwards. Dev and release builds both register `quill://`. Chunk 1 of the onboarding plan checked this on 2026-10-02: with an installed copy also declaring the scheme and launched first, every callback still reached the dev build, and each running copy kept one window. After a pass, revoke the "Quill on {Mac} ({date and time})" application passwords it created on the site's profile.

- [ ] **Fresh install.** Launch with neither file → the Welcome panel fills the window and no Settings window opens. Enter the site address and click Continue → the browser opens the site's Authorize Application page, and Quill shows "Approve Quill in your browser" with the site name in bold. Approve → Quill shows "Connected to {site name}" and the AI step.
- [ ] **Callback routing.** After the approval, Quill has exactly one window (Window menu), and the approval landed in it.
- [ ] **A second attempt is accepted.** Connect through the browser, then quit, move `credentials.json` aside and connect again within the same minute → WordPress's Authorize page creates the second password without a "name already in use" error, and the profile lists two passwords, each "Quill on {Mac} ({date and time to the second})".
- [ ] **Site name with entities.** On a site titled with an apostrophe and an ampersand (e.g. `Chris's Blog & Notes`), Continue → the waiting screen and the AI step show `'` and `&`, not `&#039;` or `&amp;`.
- [ ] **PHP warnings.** On a site with `WP_DEBUG_DISPLAY` on and a plugin that prints a PHP warning, Continue still reaches the Authorize page instead of "not a WordPress site" (discovery asks for JSON, so WordPress hides the warning).
- [ ] **Decline, manual entry, dark mode.** Decline in WordPress → Welcome returns with a tinted note above the field: "**Quill wasn't approved.** Continue to try again, or use an application password." Click "Use an application password instead" → the manual panel opens with the address carried over, and Back keeps it. On a site with application passwords turned off (`add_filter( 'wp_is_application_passwords_available', '__return_false' );`), Continue → the manual panel opens on its own with the amber note. Switch System Settings to Dark → every state is readable, and the Quill tile and the fields keep visible edges.
- [ ] **AI step.** Skip for Now → the app appears, posts load, and Settings shows no Claude API key. Repeat with a real key and Save → the app appears and Evaluate works. Move only `credentials.json` aside and connect again → the app appears straight after approval, with no AI step.
- [ ] In the manual panel or Settings, enter a valid site URL, username, and app password → app connects and post/page lists appear.
- [ ] Enter a site URL without `https://` (e.g. `example.com`) → app either adds the scheme automatically or shows a clear error.
- [ ] Try a site URL with a trailing slash, a subdirectory install (`example.com/blog`), and a non-standard port → all connect successfully.
- [ ] Enter a wrong password → a readable error message appears (not a silent failure or crash). Quit and relaunch → the app still shows the Welcome panel (bad credentials were never written to disk, since validation now happens before the save).
- [ ] In the manual panel, enter an address that does not exist (a misspelled domain) → the error reads "Couldn't reach {host}. Check the address and your connection.", the same wording as the Welcome panel, not raw system text.
- [ ] Enter a URL for a non-WordPress site or one with the REST API disabled → a clear error appears.
- [ ] Paste an app password that contains spaces → authentication succeeds (WordPress app passwords normally have spaces).
- [ ] No macOS Keychain password prompt appears during normal use.
- [ ] Quit and relaunch → credentials are remembered and lists reload without re-entering them. A spinner appears during loading — the empty-state placeholder does NOT flash before posts arrive.
- [ ] Change the site URL in settings → lists update to the new site; any saved AI sample posts are cleared.
- [ ] **Switching sites flushes the open post first.** Edit a post on site A without saving, then connect site B in Settings → reconnect to A and reopen the post: "Unsaved changes restored" shows the edit. While on B: nothing is selected, the lists and Media show only B's items, and opening a B post with the same ID as an A post that has a stash shows no restore toast.
- [ ] **Switching sites shows loading, not an empty site.** With Posts selected and nothing open, connect another site that has posts → the sidebar shows its spinner until the new posts arrive; neither "No posts yet" nor the start page's New Post card flashes in between. Do the same on Pages.
- [ ] **A late alt-text save stays on its own site.** Throttle the network, edit an image's alt text on site A and click away, then switch to site B before the save returns → B's Media item with the same ID (if any) keeps its own alt text.

### 7.2 Sidebar, lists, navigation

- [ ] Posts, Pages, Local Drafts, and Media sections each load and show their items.
- [ ] The section picker sits at the top of the sidebar, not in the window toolbar. Each segment carries an icon; hovering a segment shows a hover state and the pointer does not change to a resize cursor.
- [ ] Switch sections with the picker → the list, the search prompt and the editor empty state all follow, and the selection in the old section is not carried over.
- [ ] Save a remote post, and publish a local draft → the row for the saved post stays highlighted in the sidebar afterwards.
- [ ] Clicking a sidebar item highlights it with a pale amber wash (`ListSelectionBackground`), its text in the normal colour and its status dot with no ring — not a solid fill with white text, and not macOS blue. The post list, the Media filter list and the Outline draw the same wash, in light and dark. The amber follows the accent, so it holds only while the user's System Settings accent is "Multicolor" — see the root `CLAUDE.md`.
- [ ] Type in the search field → the current section filters case-insensitively; clearing the search restores all items.
- [ ] **New draft with a search active.** Type a word in the search field, then choose File → New Post (⌘N) → the search clears, the new draft is listed in Local Drafts and selected, and the title field is empty and shows the "Title" placeholder (the sidebar row and window title still read "Untitled"). Save it to WordPress without typing a title → the post's title on the site is empty, not "Untitled".
- [ ] **The section picker does not slide.** Open Media Info on Media (or Post Settings on a post), then click Posts or Pages in the section picker, and repeat from the + menu and File → New Post → the inspector closes, then the section changes, and the selected picker button stays where it is instead of sliding up into place. Switching back to Media does not reopen the inspector.
- [ ] **Search field focus.** On launch the search field does *not* hold focus (no caret, typing does not land in it). Click it → it takes focus. Then press Tab from elsewhere, or turn on Full Keyboard Access → the field is reachable without the mouse.
- [ ] The search prompt names the section: Search Posts, Search Pages, Search Drafts, Search Media.
- [ ] **Status filter.** On Posts and Pages, the filter button right of the search field opens a menu of All, Published, Draft, Scheduled (plus Pending and Private when the site has any) with counts that match WordPress admin. Scheduled is always listed (with no count when none exist). Pick one → the list narrows and the button turns solid amber; search narrows it further. Switch to Pages and back → each section kept its own filter. Scheduled lists soonest first. The button is absent on Drafts and Media.

**Sidebar focus — the four checks.** Nothing here is automatable: the bug only appears once the WKWebView holds first responder, and scripted clicks cannot put it there (see the scripted-clicks gotcha in `docs/gotchas.md`). A selected row draws *emphasized* (a pale amber wash) when the list has focus and *unemphasized* (flat grey) when it does not. Grey is the failure. The main, Media and Outline checks last ran green on 2026-12-06 (light and dark); Settings open on 2026-09-20.

- [ ] **The main case.** Open a post, click into the editor body and type a character, then click a different post in the sidebar → the newly selected row is amber, not grey.
- [ ] **Media round trip.** Click into the editor body, switch to Media, click a few thumbnails, switch back to Posts and click a row → the row is amber and nothing flickers. `focusPostList()` returns early in Media mode; this checks the return trip still works.
- [ ] **Outline open.** Open the Outline (⌃⌘O), click into the editor body, then click a different post → the row is amber, not grey. `focusSidebarList` must find the sidebar's table, not the Outline's (`NearestTableAnchor`).
- [ ] **Settings open.** Open Settings (⌘,) and leave it open, click back on the main window and select a different post → the row is still amber. Clicking the main window makes it key first, so `NSApp.keyWindow` is correct by the time the handler runs.
- [ ] Collapse the sidebar with the toolbar toggle → the toolbar shows only the sidebar toggle; Refresh and the + menu are gone. Expand it again → the order is toggle, Refresh, +, all above the sidebar. Press ⌘R → the current section still refreshes. The shortcut lives on View → Refresh, not on the toolbar Refresh button, so a collapsed sidebar must not take it away.
- [ ] When a section is empty (no posts, no pages, no drafts), the sidebar says only "No posts yet" (pages, drafts), with no feather and no hint. An empty Media library shows the feather, "No media yet", "Images and files you upload to your site appear here" and an **Upload Media…** button that opens the file picker; with a type filter on, it names the filter and offers no button.
- [ ] **Continue writing at launch.** Launch with nothing open → the editor area shows the site's name and host, with its Site Icon beside them when the site has one. Under Continue Writing, up to three rows, the post last written first; click one → it opens.
- [ ] **A newer local draft leads on Posts.** File → New Post, then switch to Posts → Continue Writing shows "Untitled", "Post draft · on this Mac · edited now"; click it → Drafts opens with that draft selected.
- [ ] **A local page draft leads on Pages.** File → New Page, then switch to Pages → Continue Writing shows "Untitled", "Page draft · on this Mac · edited now"; click it → Drafts opens with that draft selected. A local post draft never appears on Pages.
- [ ] **Missed schedule.** With WP-Cron disabled on the Studio site (`define('DISABLE_WP_CRON', true)` in `wp-config.php`, restored afterwards), schedule a draft 3 minutes ahead. Leave the page open, without ⌘R or a section switch → it shows under Scheduled with its date and time, then "Missed schedule" in the Pending colour once 5 minutes have passed. With WP-Cron on, a post that publishes on time drops off instead, and its sidebar row reads Published. If Wi-Fi is off when the 5 minutes pass, the post is not marked missed; once Wi-Fi is back and the page is shown again (switch section and return) it is.
- [ ] **Recently edited.** On Pages, with no page draft of your own and no unsaved changes → a Recently Edited group lists up to three of your pages, last edited first, e.g. "Published · edited 3 days ago"; click one → it opens in Pages. Edit and save a published post, then switch to Posts with no drafts → it leads Recently Edited. Leave one draft → Continue Writing shows and Recently Edited does not.
- [ ] **Nothing to show.** In a section with items but nothing to continue, recently edited or scheduled → the same header as a page with items (Site Icon, name, host, top-left, no feather) and "Select a post to edit" beneath it (page, draft). In an empty section → below the header, a grey card with the feather, "No posts yet" (pages, drafts), the line about drafts staying on this Mac, and New Post (Posts), New Page (Pages) or New Post and New Page (Drafts); the first is amber when the window is key. Click one → a new local draft of that type opens in Drafts.
- [ ] **Layout.** Give the site a long name and narrow the window to its minimum with the sidebar open → the name stays on one line and truncates; nothing is clipped. Check light and dark, with and without a Site Icon.
- [ ] **Accessibility.** With Full Keyboard Access, Tab reaches each row and Return or Space opens it. VoiceOver reads each row as one element, e.g. "Continue writing, Packing for the coast, Draft, edited 2 hours ago".
- [ ] **Nothing new in Media**, and offline Posts still says "Couldn't load posts" with the feather.
- [ ] Switch to the Media section → the post list, search bar, and toolbar are replaced by a thumbnail grid.
- [ ] Scroll to the bottom of the Posts or Media list → more items load automatically; loading stops when all items have been fetched.
- [ ] The dividers between sidebar/editor and editor/settings panels have no drag cursor — they are fixed boundaries, not resizable splitters.
- [ ] Click the native sidebar toggle at the left of the window toolbar → the sidebar collapses; click again → it returns. The detail column expands to fill the space. `NavigationSplitView` owns this; there is no app-side visibility flag any more.
- [ ] Upload a PDF via the Media tab → the sidebar cell shows a document icon (not a broken image); the detail panel shows a document icon with "Preview unavailable" (not "Image unavailable"); no alt text field appears.
- [ ] Collapse and expand the sidebar repeatedly → the post list does not refetch from the server each time (no spinner flash). The `lastLoadedCredentials` guard is what prevents it; collapsing no longer remounts the view, so this is now a guard against future remounts rather than a live trigger.
- [ ] **Sidebar width.** Delete the `NSSplitView Subview Frames main-AppWindow-1, SidebarNavigationSplitView` key in `com.siolon.quill` defaults → the sidebar opens at 260pt. Drag it narrower → it stops at 260pt. In a window at least 1300pt wide, drag it to about 300pt, quit, reboot and relaunch → it opens at the dragged width.
- [ ] **Sidebar drag-collapse.** With the window at 900pt and the inspector hidden, drag the sidebar divider all the way left until it collapses, keep holding, drag back out → the sidebar returns and the window stays 900pt wide.
- [ ] **Offline, Local Drafts shows the drafts and no error.** Turn off Wi-Fi and launch → Local Drafts lists every saved draft. The sidebar shows no error row, the empty-state overlay does not appear, and the detail placeholder does not say "Couldn't load…". Switch to Posts → the error row and "Couldn't load posts" appear there.
- [ ] A failed load in Posts, Pages or Media says "Couldn't load …", not "No … yet". The red error icon lines up with the first line of the error text, not the middle of a wrapped message.
- [ ] **Retry after a failed launch load fills every section.** Turn off Wi-Fi and launch → Posts shows the error row. Turn Wi-Fi back on and click Retry → Posts loads; switch to Pages → the pages are listed, not "No pages yet". Repeat with ⌘R and with the toolbar Refresh button instead of Retry.
- [ ] **Refresh reloads the open post when it has no unsaved changes.** Open a post, change its title and body in the WordPress admin, return to Quill and click the toolbar Refresh (or press ⌘R) → the editor shows the new title and body without reselecting the post. Then type a character in Quill and click Refresh → your text stays and nothing reloads. Click Refresh right after Save, while the request is still running → the editor keeps the saved text. Click Refresh with an unchanged post open → the caret and scroll position stay where they were. Open a local draft and click Refresh → the draft is untouched. (`reloadIfClean`'s checks on `isDirty`, `isSaving`, `lastSavedServerModified` and an unchanged server copy have no automated test.)
- [ ] **Open Blog Settings… only when Settings can fix it.** In Settings, change the site URL to a domain that does not exist and relaunch → the sidebar error says to check the URL and the row offers Open Blog Settings… beside Retry. Turn off Wi-Fi and relaunch with the correct URL → the error says the Mac is offline and the row offers only Retry. (An HTTP 400 with no WordPress message also offers Settings; `ErrorMessageTests.settingsFixableErrors` covers it.)

### 7.3 Editor — content & Gutenberg round-trip

- [ ] Open an existing remote post → content renders the same as it does in WordPress.
- [ ] When clicking a post, the editor briefly shows "Start writing..." while loading, then content appears. Content should be complete and not truncated.
- [ ] Apply each formatting option: bold, italic, strikethrough, inline code, links, headings (h1–h6), bullet lists, numbered lists, blockquote, code block, table. Each renders correctly.
- [ ] Save a post containing all formatting types → fetch the raw content via the WordPress REST API (`?context=edit`). Verify: headings have `wp-block-heading` class, lists have `wp-block-list`, tables are wrapped in `figure.wp-block-table`, images are wrapped in `figure.wp-block-image`, and the first all-header row in a table is promoted to `<thead>`.
- [ ] Open a post, save it without making any changes, then fetch the raw content → it should be identical to before (no drift).
- [ ] Multi-paragraph list items survive a save without being collapsed into a single paragraph.
- [ ] **Block fidelity round trip.** In Gutenberg, make a post with: a paragraph given a text colour and a font size, a button given background and text colours and a border radius, an accordion whose heading has a text colour, a quote containing a heading and a list, a default table, an image linked to a custom URL with "open in new tab", a Group, and a Media & Text. Save. Open it in Quill, type one character in an unrelated paragraph, save. Reopen in Gutenberg → **no block shows "Block contains unexpected or invalid content"**, and every colour, radius, link target and table layout is as it was. This is the one check `--check-fixtures` cannot make, because only Gutenberg runs Gutenberg's validator.
- [ ] Open a **classic** (pre-Gutenberg) post, type one character, save → the post is converted to blocks. Expected, not a bug; confirm no prose is lost. A `<div>` with a class, style or id shows as a "Custom HTML" card and saves as a `wp:html` block with its markup intact; a bare `<div>` is unwrapped and its paragraphs become paragraph blocks.
- [ ] In the same kind of classic post, text in `<big>` or `<strike>` stays ordinary editable text, not a Custom HTML card.
- [ ] A post where a styled `<div>` wraps block markup (the `<div class="…">` opens before a `<!-- wp:paragraph -->` and closes after it) loads its blocks normally, with no empty Custom HTML card.
- [ ] A post containing a Media & Text shows a single-row "Media & Text" card reading "Edit in Code View (</>)", with none of its text, and saving without touching it leaves the post byte-identical. A Cover renamed "Hero" in Gutenberg's List View reads "Cover: Hero".
- [ ] **Groups.** Insert a Twenty Twenty-Five pattern built from headings, paragraphs, lists, images and buttons inside a Group. Open it in Quill → the Group is outlined with a small "Group", "Row", "Stack" or "Grid" label (followed by its custom name, as "Group: Hero") and everything in it is editable. Type one character inside it, save, reopen in Gutenberg → no invalid block, and the Group's colours, spacing and layout are unchanged. A Group holding a Spacer, Cover or any other block Quill does not model stays one locked card.
- [ ] **A Group's edges hold.** With an open Group between two paragraphs: Backspace at the start of the Group's first line, Delete at the end of the paragraph above, Backspace at the start of the paragraph below and Delete at the end of the Group's last line → each time the Group stays, with its label and layout, and no paragraph moves in or out of it. Backspace between two paragraphs inside the Group still joins them. Two Groups in a row: Backspace at the second's start → they stay two Groups.
- [ ] **Synced patterns.** In WordPress, create a synced pattern and insert it into a post. Open the post in Quill → the card is one row reading "Synced pattern: {title}", with none of the pattern's text, and "Shared across posts · Edit in WordPress"; the button opens the pattern in the block editor. Trash the pattern, reopen the post → "Synced pattern #{id} (not found)" with no button. Delete it permanently, reopen → the same. Saving the post never changes the `<!-- wp:block … /-->` line.
- [ ] **Synced pattern added in code view.** Open a post in code view, add `<!-- wp:block {"ref":N} /-->` with the ID of a real synced pattern, and leave code view → the card reads "Synced pattern" while it loads, then "Synced pattern: {title}". Open and close code view without typing → no request goes out and the cards are unchanged.
- [ ] **Group label colour and pasted Groups.** In light and dark mode, read the small Group, Row, Stack or Grid label above an open Group → it is legible against the page (`#737373` light, `#8f8f8f` dark, the same as a locked card's hint). Click the label text and try to type in it → nothing in the saved post changes. Copy a locked Group (one holding a Spacer or Cover) in Quill and paste it between two paragraphs → it stays one locked card. To observe, not yet judged a bug: copy a Group from the WordPress block editor and paste it into an empty paragraph by itself → note whether it arrives as a Group or flattens to paragraph text (the `groupBlock` node may lack `defining: true`).
- [ ] **Blockquote behavior:**
  - [ ] Toggle blockquote on → text is wrapped in a blockquote.
  - [ ] In a new pullquote with a citation, click Quote (and, separately, press ⌘⇧B) → it becomes a regular quote with the same text and citation. In a list item, nested ones too, click Quote → the whole list goes inside a quote; click Quote again → the list is back as it was. Save, open in Gutenberg → no block is invalid.
  - [ ] Click the cite toggle button (bookmark icon, appears in toolbar when inside a blockquote) → an empty cite line appears at the bottom (subdued, flush with the quote's text and following its alignment). Click again → the cite is removed.
  - [ ] Type an author name in the cite line, save → `<cite>` persists in the saved HTML.
  - [ ] Leave the cite line blank, save → no empty `<cite>` appears in the saved HTML.
  - [ ] Press Enter inside the cite → cursor exits the blockquote into a new paragraph below.
  - [ ] Press Enter at the end of a paragraph inside a blockquote → a new paragraph is created inside the blockquote (not outside it).
  - [ ] Press Enter in an empty paragraph inside a blockquote → the empty paragraph exits the blockquote (lift out): the caret is in an empty paragraph right after the quote, even when a heading or code block follows it.
  - [ ] Backspace at the start of a paragraph right after a quote with a cite → the paragraph becomes the quote's last line, above the cite. Backspace at the start of the cite, or Delete at its end, does nothing.
  - [ ] **Backspace into a cited pullquote.** Below a pullquote with a citation, put a paragraph, then a heading, then a Preformatted block, then a code block of two lines, one at a time. Backspace at the start of each → its text becomes the pullquote's last line above the citation, as a plain paragraph (the code block's two lines are one paragraph with a line break), and the pullquote stays one block, not split in two around the line. Save, open in Gutenberg → the Pullquote is valid.
  - [ ] Press Backspace in an empty cite → the cite is deleted (not the entire blockquote).
  - [ ] Toggle blockquote off → the quote and its cite are removed cleanly.
- [ ] Write content with curly quotes, emoji, and non-Latin scripts → save and reload → characters are preserved exactly.
- [ ] Open or create a very long post (10k+ words) → the editor stays responsive; save completes successfully.
- [ ] Paste content from Word, Google Docs, or Safari → HTML is reasonable; no script tags or unexpected elements injected.
- [ ] **Unmodeled Gutenberg block passthrough:** open code view (`</>`), paste an unsupported block's markup (e.g. a Core Accordion block's rendered HTML — `div.wp-block-accordion` with nested items/panels), exit code view → an "Accordion" card appears instead of flattened/merged text. Make an unrelated edit elsewhere in the post, save, re-enter code view → the accordion's original markup (including any nested `data-wp-*` attributes) is still present, byte-for-byte.
- [ ] **Figure-rooted blocks (Audio / Video / Pullquote / Playlist):** in WordPress, add an Audio block, a Video block, a Pullquote block, and (on WP 7.1+) a Playlist block to a test post. Open that post in Quill → each appears as a non-editable card, not as flattened text, an empty paragraph, or a plain quote. Make an unrelated edit elsewhere in the post, save, re-fetch the raw content via the REST API (`?context=edit`) → each block's original markup, `<!-- wp:… -->` comments and `<figcaption>` are unchanged. Confirm the blocks are still in their original positions relative to the surrounding paragraphs and images.
- [ ] Save that same post a second and third time without touching the passthrough cards → the raw content does not grow and no block comments are duplicated.
- [ ] **Block delimiters.** Save a post containing a paragraph, headings, lists, a quote, a code block and a separator → fetch the raw content. Every block is wrapped in its own `<!-- wp:name -->` pair, blocks are separated by one blank line, and an `<h2>` writes no `level` attribute (core's default) while an `<h3>` writes `{"level":3}`.
- [ ] Open the same post in Gutenberg → no block shows "This block contains unexpected or invalid content".
- [ ] **Inline formats Quill has no button for.** In Gutenberg, write a paragraph using subscript, superscript, keyboard input, highlight and an abbreviation. Open it in Quill, type one character elsewhere, save → all five survive.
- [ ] **Deliberate `&nbsp;` indentation** at the start of a paragraph survives an edit and a save.
- [ ] **An empty paragraph the author wrote at the end of a post** is still there after an edit and a save. (Quill keeps its own empty paragraph after a table or image so the caret has somewhere to land; that one is chrome and should not be saved.)
- [ ] **An empty paragraph with attributes after a final table** (cpoteet/Quill#35). In WordPress, end a post with a table and then an empty paragraph given an HTML anchor (Advanced → HTML anchor); make a second post with an Additional CSS class instead, and a third with the paragraph centred. Open each in Quill → the Outline lists the empty paragraph as a row after the table. Edit another block and save → code view and WordPress still have the `<p>` with its anchor, class or alignment after the table, and Gutenberg opens the post with no block recovery. A bare empty paragraph after a table is still not listed or saved.
- [ ] Confirm the four blocks Quill *does* model still behave normally in the same post: an image is still selectable/resizable, a gallery still shows its thumbnail grid, an embed still renders, and a table is still editable.

- [ ] **Second toolbar row during a click.** On a new local draft with a heading directly above a table, and a heading directly above a quote: put the caret in the table, then click the heading's text, about twenty times, slowly and quickly → row 2 keeps its buttons while the button is down and hides once on release each time, never flickers, and the caret sits in the heading with nothing selected. Click a body cell from the heading → row 2 shows once and the caret is in that cell, not a two-cell selection. Repeat with the quote.
- [ ] **Clicking outside a line.** On a new local draft holding a heading, two paragraphs, a list, a Columns block, a table, a quote, a Preformatted block, a Group, a Pullquote and a last paragraph, with the caret in a plain paragraph first (selecting a quote, Preformatted block, Group, Pullquote or table adds a toolbar row that moves the layout, so look before each click): click the blank band above and below each block's text, inside a table cell's padding, in the margin between two blocks and between two list items, each once to the right of the text and once to the left, and once more pressing, moving a pixel or two and letting go → the caret lands on the nearest line at the click's x, right of the text at the line's end, left of it at the line's start; never at the start of the block whatever the x. In Columns, a click in one column never lands in the other. A click on a text line puts the caret under the pointer; double-click selects a word; shift-click extends the selection; a click well below the last block goes to the end of the post; a click on a separator selects it; clicking the row to the right of an untitled Details or accordion title still puts the caret in the title, not the body. A footnote entry follows the same rule as a paragraph. Buttons, image captions and tab, accordion and Details titles keep WebKit's default: a click to the right of a Button on its row, or of an image caption on its row, must not land in the paragraph above or below it, and a click on an image still selects it with its handles.
- [ ] **Moving blocks.** On a new local draft with paragraphs, an H2 section with an H3 inside it, a list, a table, a Group or Columns block and an embed: point at each block → a grey type marker shows left of the column, level with the first line of text blocks and the top edge of media and cards; after a moment the tooltip reads "<Block> · Drag to move" ("Heading 2 · Drag to move, ⌘ for the section" on the H2). Drag a paragraph, a table, the Group and the embed by their markers, letting go over a column, a quote, a list and a table → each lands in the nearest gap between top-level blocks, never inside a container; an amber line shows the gap during the drag, the source is dimmed, and a small card follows the pointer. Let go with the pointer in the left margin → it still drops. ⌘Z undoes each move in one step. Repeat in dark mode.
- [ ] **Section drag.** Hold ⌘ with the pointer on the H2's marker → the marker turns amber and the section (down to the next H2 or H1) is tinted; let go of ⌘ → both go. Do it once with the editor focused and once after clicking a post in the sidebar (⌘ then reaches the page through `DroppableWebView`'s `flagsChanged` monitor). Hold ⌘ and drag → the whole section moves and the card reads "+ N more". ⇧ on the marker does nothing: WebKit never starts a drag from a ⇧-press.
- [ ] **Move Block Up / Down from the keyboard.** With the caret mid-paragraph, press ⌃⌘↑ and ⌃⌘↓ (not Edit menu clicks) → the paragraph moves and the caret keeps its place.
- [ ] **Autoscroll during a drag.** In a post with about 60 paragraphs, drag the last paragraph's marker to the top edge of the editor and hold → the editor scrolls up and the amber line follows; let go → the block lands at the top.
- [ ] **Other drags are unchanged.** Drag selected text within the post → the normal thin drop cursor shows, not the amber line, and the text moves. Grab an embed itself (not its marker) and drop it inside a column → it lands inside the column as before. Drop an image from Finder → it still uploads.
- [ ] **Toolbar pane buttons.** On a new local draft: with the Outline open, click Post Settings → settings show (the panel stays open); click it again → the panel closes. With Evaluate's results showing, Post Settings switches to settings, and the Evaluate button closes the results (it is disabled while a review runs). Outline from Post Settings switches to the Outline. The View menu lists Hide Sidebar (⌃⌘S), Show Code View, Show Outline and Show Post Settings (⌥⌘I) in that order; with the Outline open, Show Post Settings switches to settings and the sidebar stays, and the item then reads Hide Post Settings. ⌃⌘S hides and shows the sidebar from the editor. In Media the item reads Show Media Info, is disabled with no file selected, and opens file details once one is.
- [ ] **Outline: opening, rows and navigation.** On a new local draft with an intro, three H2 sections (one with an H3), an Accordion and a final table: the toolbar's Outline button and ⌃⌘O open and close the pane; it lists every top-level block, not the empty paragraph after the table, with no Headings/Blocks switch. A heading row shows its text in semibold; every other row names its type alone ("Paragraph", "Table"), and each row's marker is the one beside its block in the editor. The list sits on the same grey as Post Settings in light and dark, with no row separators. Typing in a heading updates its row. A click selects a row, puts the caret there and leaves keyboard focus in the list; ↑/↓ move the selection without moving the editor; Return or a double-click goes there with focus in the editor; Esc hands focus back with the caret where the outline put it. The bar beside a row follows the caret's block, and is hidden while that row is the selected one; scrolling the editor leaves it where it is. Select a row, then click into a different block in the editor (or arrow to another row and press Esc) → the grey selection goes and only the bar remains; ⌃⌘O or Tab back into the list selects the caret's row. With the pane open, switch to another post → its rows show, nothing selected.
- [ ] **Outline: moving** (the ⌘ steps need a person: computer use's `left_click_drag` holds no modifier). In a post of about 40 blocks: drag a paragraph row and a heading row without ⌘ → each moves alone. Select a heading row and hold ⌘ → its section is tinted (through the block before the next heading of the same or a higher level); let go → the tint goes; on a paragraph row ⌘ tints nothing. Hold ⌘, then drag the heading row → the whole section moves, including to a gap before a lower heading (an H2 before an H3). Drop a row or section on its own place → nothing happens and ⌘Z has no new step. Each move is one ⌘Z and shows as a move in the change bars. Mid-drag, the dragged row's icon and text are legible in light and dark. The right-click menu has Go to Block, Move Block Up/Down and, on a heading, Move Section Up/Down, each disabled where it can't move, then Delete Block and, on a heading, Delete Section (see Outline: deleting). With code view open, a move beeps and changes nothing. Agent note: a plain drag only completes with computer use's `left_click_drag`, at least ~60pt long.
- [ ] **Outline: keyboard.** ⌃⌘O from the editor opens the pane with the list focused. Click a heading row and press ⌃⌘↑ twice quickly → the heading moves up two blocks and focus stays in the list; ⇧⌃⌘↑ and ⇧⌃⌘↓ move its whole section to the next section boundary. Edit → Move → Section Up/Down are enabled only with a heading selected in the focused list, each only when the section can move that way; Move Block Up/Down always read so. With a paragraph selected, ⇧⌃⌘↓ beeps and leaves the selection where it is. In the editor ⌃⌘↑ moves only the caret's block and ⇧⌃⌘↑ does nothing. After a move from the list, ⌘Z undoes it and ⇧⌘Z redoes it with focus still in the list (↓ moves the row selection), and Edit → Undo / Redo there are enabled only when there is something to undo or redo. ⌃⌘O in the focused list closes the pane and the next keystroke lands at the editor's caret. A pass with no mouse: ⌃⌘O, ↓, ⌃⌘↓, Return, type.
- [ ] **Outline: deleting.** On a new local draft with an intro, H2 A (a paragraph and an H3 with its own paragraph), H2 B and a final table: right-click H2 A → after the Move items, Delete Block and "Delete Section (4 Blocks)". Delete Block → only the heading line goes, its body stays. ⌘Z, then Delete Section → A, its paragraph and the H3 subsection go, B stays; ⌘Z brings all of it back in one step. On a heading straight above the next heading of its level, Delete Section is disabled; a paragraph row has no Delete Section. Select a row and press ⌫ → only its block goes, the row that took its place is selected, and keyboard focus stays in the list, so ⌫ again deletes the next one. ⌫ on a selected heading deletes the heading alone. Delete the table → no empty paragraph row is left behind. Right-click a row other than the selected one and delete it → the selection stays where it was. With the caret in the editor, ⌫ deletes text as usual and never reaches the list. Delete a block with a footnote → its note goes; ⌘Z restores both. In code view, a delete beeps and changes nothing.
- [ ] **Outline: undo and redo from the list.** On a new local draft with a paragraph and two captionless images with different pictures (same-looking rows): select a paragraph row, press ⌫, then ⌘Z with focus still in the list → the block is back, the row selection stays where it was, and ⇧⌘Z deletes it again. Select the second image's row and press ⌃⌘↑ (the two swap; the selection follows the moved image), then press ⌘Z and ⌫ straight after it, as fast as you can → the image you moved goes (or, if the ⌫ beat the update, Quill beeps and nothing changes), never the other picture; repeat with ⌃⌘↓ for the second key (regression row 367). Open the find bar (⌘F), click a row and press ⌫ → it beeps and nothing goes, while ⌘Z from the list still undoes. Start a right-click AI rewrite and, while "✶ Rewriting…" shows, press ⌫ and ⌘Z in the list → both beep and change nothing (row 372).
- [ ] **Outline: ⌃⌘O three times.** With the caret in the editor, press ⌃⌘O (the pane opens, list focused), ⌃⌘O again (it closes, the next keystroke lands at the caret), then ⌃⌘O a third time → the pane opens with keyboard focus in the list (↓ moves the row selection, not the caret) and the View menu reads Hide Outline; a fourth ⌃⌘O closes the pane rather than just focusing the list (regression row 359).
- [ ] **Outline: the editor's own moves and the list's end.** With the pane open, type a new paragraph at the top and, at once, drag another block by its grip in the editor → the rows show the new paragraph and the move. (A selected row no longer survives this: the caret leaving its block clears it, since 2026-12-06. Row IDs following their blocks are covered by `OutlineModelTests`.) In a post that ends in a table, drag a row below the last row → the block lands after the table, with no empty paragraph left between them. Switch to another post with the pane open, then to a second post with the same body → each time the bar shows beside the row of the block holding the caret (regression rows 355, 357, 358).
- [ ] **Outline: a long post.** With the pane open in a post of a few hundred blocks, type steadily → no visible lag.
- [ ] **Outline: VoiceOver** (needs a person). Rows read their type and text; a heading reads its text, then "Heading N" once; the Move Up, Move Down and Go to actions work, headings also have Move Section Up and Move Section Down, and a section move announces "Moved section … above …". Every row has a Delete action and headings a Delete Section action; a delete announces "Deleted section …" or "Deleted Paragraph …".
- [ ] **Clicking in the gutter.** In a post with a few paragraphs, click in the blank area to the left and right of the text column, level with a paragraph, and type → the caret lands at the start (left) or end (right) of that line and the text goes there. A click below the last line puts the caret in the last paragraph. A click on the editor's scroll bar still scrolls.
- [ ] **⌃⌘F is not Find.** With the caret in the editor, press ⌃⌘F → the find bar does not open (macOS 27 shows full screen as 🌐F; View → Enter Full Screen works). ⌘F still opens it.
- [ ] **Style menu opens on mouse-down.** Click the Paragraph/Heading button, choose Heading 2, wait 2 s, and click the button once → the menu opens on that first click, as it does on any other single click. Space or Return on the focused button opens and closes it too.
- [ ] **Undo is empty after a post loads.** Open a post → Edit → Undo is greyed out, and ⌘Z does nothing. Type a word, then open another post → ⌘Z does not bring back the first post's text or empty the editor. After an AI rewrite is accepted, ⌘Z still removes it (§7.11).
- [ ] **Narrow window.** At the narrowest window with the sidebar and Post Settings open, point at blocks → the marker never covers text.
- [ ] **Typing hides the marker.** Point at a block, then type → the marker disappears and comes back on the next mouse move. It never shows in code view.

- [ ] **⌘← / ⌘→ beside a card.** Put the caret at the start of a paragraph that follows a gallery, embed or preserved-block card and press ⌘← → the caret stays in the paragraph and the card is not selected. Do the same at the end of a paragraph that precedes a card with ⌘→.
- [ ] **One key never deletes a block with no text.** On a new local draft with `hello`, a separator and `after`: Backspace at the start of `after` → the separator is selected, not deleted; Backspace again → it goes. Delete at the end of `hello` → the separator is selected; Delete again → it goes and `hello` and `after` stay two paragraphs. Make `hello` a Quote, then a list item, and press Delete at the end of its last line → the separator is selected, not pulled into the quote or list; Delete again → it goes and the quote or list ends where it did. In a Quote of two lines, Delete at the end of the first line → the two lines join. Put an empty line between the separator and `after` and press Backspace on it → the empty line goes and the separator is selected (no empty line is left). Select the separator and type a letter → the letter replaces it. Paste a preserved block (an `acme/widget` comment in code view), select its card and type → the card stays and the letter starts a new paragraph after it.

- [ ] **A tag left open stays in its own block.** On a new local draft, in code view, enter a paragraph whose link is never closed (`<p>See <a href="https://example.com">this</p>`) followed by a heading and a paragraph; a quote whose citation leaves a link open (`<cite>By <a href="https://example.com">Someone</cite>`) followed by a paragraph; a Details block whose summary leaves `<b>` open followed by a paragraph; and a Columns block holding an `acme/widget` block that leaves `<b>` open, followed by a paragraph. Leave code view → none of the blocks after the leaking ones is a link or bold, and the citation, summary and widget card look as they did. Type a character in the last paragraph, Save Locally and read the bytes from SQLite → each closer sits at the end of its own block (the widget's after its `<!-- /wp:acme/widget -->`, its bytes otherwise unchanged), and every other block is byte for byte as entered. Gutenberg opens it with no block invalid that was valid before.

### 7.4 Editor — images

- [ ] Click the insert image button in the toolbar → select an image from the picker → it appears at the cursor position in the editor.
- [ ] In the image picker grid, click a specific thumbnail → it selects that exact image (not an adjacent one).
- [ ] Drag an image file from Finder onto the editor → a progress pill reading "Uploading image…" appears at the bottom **before** the upload finishes, then the image inserts and a success toast replaces it.
- [ ] Drag a non-image file (e.g. a `.txt` or `.pdf`) onto the editor → nothing happens (file is ignored).
- [ ] Drag multiple image files onto the editor at once → all upload and insert; the pill counts up ("Uploading image 2 of 3…") and the drop ends in **one** summary toast ("3 images inserted"), not one toast per file.
- [ ] Drop a `.heic` alongside two ordinary images → the batch still ends in a single "3 images inserted" toast (the "Converted to JPEG" note only appears on a single-file drop).
- [ ] Disconnect the network and drop one image → the editor banner reads "Upload failed: …" with the underlying error. Reconnect, then drop three images with one deliberately unusable → the banner summarizes as "1 of 3 images failed to upload".
- [ ] Drop a batch of images, and while the pill is still counting, drop a second batch → the two batches run one after the other: the pill never disappears early, and a toast and the pill are never visible on top of each other in the bottom slot.
- [ ] **An upload clears an error toast.** Throttle the network, turn it off, press ⌘S on post A and click post B before the save fails → a "wasn't saved" error toast shows for 6 seconds. Turn the network back on and drop an image on B while that toast is showing → the toast goes away and the progress pill takes the bottom slot; the two never overlap.
- [ ] **A slow drop goes only to its own post.** Throttle the network, drop a large image on post A and click post B before the upload finishes → B is unchanged, A is unchanged when reopened, and the toast says the image reached the Media Library but was not inserted. Repeat with a pasted image.
- [ ] **A section round-trip does not insert into a dead editor.** Drop a large image on post A, click Media and then back to A before the upload finishes → the image is not in A, and it is in the Media Library. Known limit: the "not inserted" toast is drawn on the editor the section switch tore down, so no message shows.
- [ ] After any image insert (toolbar button, media picker, or Finder drop), start typing immediately → the text goes into a new paragraph **below** the image, not into the caption. Click the caption area under the image → the caret moves there and a caption can be typed.
- [ ] Insert two images back to back → only one empty paragraph sits between/after them (blank paragraphs don't stack).
- [ ] Save a post with an inserted image and check code view → no `<p></p>` follows the `<!-- /wp:image -->` block: Quill's own empty paragraph after an image is chrome and is not saved (one you typed into, or that sits inside a quote or table cell, is saved).
- [ ] Insert an image with the cursor inside a list item and a blockquote → in each case the image and its new paragraph stay inside that container. In a table cell → the image goes inline in the cell's text (at most 150 px wide, its own width if narrower), and saves as `<img class="wp-image-N" style="width: Npx;" …>` with no `wp:image` comment.
- [ ] Open a post whose table cell or paragraph holds an inline image written by the block editor, edit another block, save → the image is still inline and its markup is unchanged.
- [ ] **Inline images in text.** Open a post where the block editor put an image inside a paragraph of text, a heading, a list item and a linked image inside text → each stays inline (the paragraph is not split around an image block), a linked one keeps its link, and a save after an unrelated edit leaves their markup unchanged. A paragraph holding only an image still opens as an image block.
- [ ] **Inline image popover.** Click an inline image in a table cell → a popover opens beside it with Width and Alternative text and an Apply button, and Apply is disabled. Change Width to 200 and the alternative text, click Apply → the image is 200 px wide, the popover stays open with the new values, Apply is disabled again, and code view shows `style="width: 200px;"` and the new `alt` and no `wp:image` comment. Clear the width and Apply → `style=""`. Type alt text with a double quote and `&` → code view escapes them as core does. Escape closes the popover, the image stays selected and the caret stays in the cell, not outside the table. Press Delete with the image selected, or switch to code view → the popover closes. Click the help link → it opens the W3C decision tree in the default browser and the editor does not navigate. Compare with the same image in the block editor's popover.
- [ ] **Inline image with a longer style.** In code view, change an inline image to `style="width:150px;height:100px"` and switch back, then click the image → Width shows 150 (not 150100). Change the alt text and Apply → the saved `style` still contains `height:100px`.
- [ ] **Inline image in a pullquote.** In a pullquote, insert an image inline in its text (paste one into the quote, or load a pullquote with `<img>` in its paragraph), save and read the code view → the block is still `wp:pullquote` with no `wp-block-image` class and no `wp:image` comment, and Gutenberg shows no invalid-block warning.
- [ ] **Action buttons in dark appearance.** The embed Insert button, the inline image popover's Apply button and the find bar's active toggle show white text on the accent fill (amber), readable in light and in dark, and match the link popover's Apply button.
- [ ] Disconnect from the network, then try to insert or drag an image → an error message appears; the editor content is not corrupted.
- [ ] Drag a large file (10+ MB) onto the editor → the UI stays responsive during upload (no freeze). Same check using the Media tab upload button.
- [ ] Click an image in the editor → resize handles appear on the corners and edges. Drag a corner handle → the image resizes while keeping its aspect ratio (Shift frees it). An edge handle stretches one axis only, by design.
- [ ] Add a caption to an image, then click the image → resize handles should align to the image edges, not extend down to the bottom of the caption.
- [ ] Click inside an image caption and press Enter → a new paragraph is created below the image; the cursor moves to it. The image and caption remain intact.
- [ ] **Deleting an image, and Esc from its caption.** On a new local draft with a paragraph, two captioned images in a row, a quote holding a captioned image and a citation, and a last paragraph: select the first image → the ✕ shows in its toolbar with the tooltip "Delete image"; press it → only that image goes, its neighbours untouched. ⌘Z, then select it and press ⇧⌘⌫ → the same. Put the caret in its caption and press the ✕ → the whole image goes, not just the caption text. ⌘Z, then Esc in the first image's caption → the caret lands in a new paragraph below it, not in the second image's caption, and the image stays. Esc in the quoted image's caption → a paragraph, not the citation. Esc in the last image's caption, with a paragraph after it → the caret goes into that paragraph. Repeat with a Details block followed by an image: Esc from the Details body lands in a new paragraph, not the image's caption (regression row 353).
- [ ] Click an image that was inserted from the media library → the image toolbar shows size buttons (Thumb, Medium, Full, plus Large when the media has that size). Click each → the image swaps to that size.
- [ ] Click Reset on an image with sizes loaded → the image returns to its original full-size dimensions. On an image without media sizes, Reset removes custom width/height constraints.
- [ ] **Reset twice.** Click Reset on an image twice in a row → W and H show the natural size after each click, not blank after the second.
- [ ] **Style change keeps the image selected.** Select an image, choose Rounded (or Default) in the second row → the image stays selected, its handles and the size popover stay open, and the next control works on the first click.
- [ ] Click a classic-editor image (no explicit width/height attributes) → the image toolbar shows the image's natural dimensions (not blank fields).
- [ ] Set image alignment to left, center, and right → text wraps correctly for each. Save and fetch the raw HTML → the figure has `wp-block-image alignleft/aligncenter/alignright`.
- [ ] With an image selected, scroll the editor → the image toolbar moves with the image. Click elsewhere to deselect → the toolbar disappears.
- [ ] Click inside the alt text or caption field in the image toolbar → the toolbar stays open (doesn't close when you click its own controls).
- [ ] Insert images of different formats (`.jpg`, `.png`, `.gif`, `.webp`, `.heic`, `.tiff`) → each uploads successfully.
- [ ] **HEIC conversion:** drag an iPhone `.heic` photo (try one named `IMG_1234.HEIC`, uppercase) onto the editor → it uploads and inserts, and the toast reads "Converted to JPEG · Image inserted". Check the WordPress media library → the attachment is a `.jpg` with real dimensions and the usual generated sub-sizes (thumbnail/medium/large), not a size-less HEIC.
- [ ] Upload the same `.heic` from the Media tab's upload button and from the media picker inside `GallerySheet` → both also land as JPEGs with sub-sizes. (Only the drag-and-drop path mentions the conversion in its toast; the other two do not.)
- [ ] Confirm the converted photo is right-side up and at full resolution (EXIF orientation and pixel dimensions are preserved), and that the original `.heic` file on disk is untouched.
- [ ] Drag a large HEIC photo (10+ MB) onto the editor → the editor stays responsive while it converts and uploads (no beachball).
- [ ] Upload a `.jpg`, `.png` and `.pdf` → each uploads unchanged, with no conversion toast and no extension change.
- [ ] **Decorative images:** in WordPress, mark an image as decorative (the image block's "Mark as decorative" toggle, WP 7.1+; REST-seeding `role="none"` images does the same). Open that post in Quill, make an unrelated edit, save → re-fetch the raw content and confirm the `<img>` still carries `role="none"` (Quill also adds `"isDecorative":true` to the block comment). Do the same for a decorative image that also links to its full size → the `role` stays on the `<img>`, not on the `<a>`.
- [ ] Insert a fresh image in Quill and save → its `<img>` has no `role` attribute at all (Quill never invents one).
- [ ] Open the insert image picker from the editor toolbar → the file dialog only shows image files; PDFs and movies are not selectable.
- [ ] Open the upload dialog from the Media tab → the file dialog accepts images, PDFs, Word/Excel/PowerPoint files, `.txt` and `.csv`; movies are not selectable.
- [ ] Upload a `.docx` → it appears under Documents with a document icon and Type DOCX. Upload a `.csv` while Documents is selected → Quill switches to All Media and the file is there.
- [ ] In the media picker sheet, the Cancel button is visible and dismisses the sheet.
- [ ] If the media library has more than 50 images, scroll the picker grid to the bottom → a spinner appears and the next page appends, with no button to click. Keep scrolling → it pages again. Confirm no image appears twice (a duplicated row means the `hasMore`/`isLoadingMore` guards inside `loadMoreMedia` were lost). Do the same in `GallerySheet`.
- [ ] Click the Gallery toolbar button → the `GallerySheet` opens with a media grid; tapping images toggles a checkmark and adds them to the "Selected" list; "Insert Gallery" is disabled until at least one image is selected.
- [ ] With 2+ images selected, set columns, toggle crop, set "Link to" (None / Full Image), set Size (Thumbnail / Medium / Large / Full Size), click Insert Gallery → a read-only thumbnail-grid card appears in the editor. Toggle code view (`</>`) and confirm `<!-- wp:gallery -->`/`<!-- wp:image -->` block comments with the chosen settings, including `"sizeSlug"` matching the selected size.
- [ ] In `GallerySheet`, click Upload → pick a new image from disk → it uploads, appears in the media grid, and is automatically added to the Selected list.
- [ ] In `GallerySheet`, click the chevron on a selected image → an Alt text and a Caption field expand inline beneath it. Click the chevron again → the row collapses; the values typed are retained.
- [ ] Select an image that already has alt text and/or a caption in the media library → expand its row → both fields are prefilled with the library values (plain text, no HTML tags or `&amp;`-style entities).
- [ ] Type into the expanded Alt text and Caption fields → each keystroke lands in the field, the caret stays put, and the row does not collapse or start dragging. (Regression: a `List` row's drag gesture otherwise steals mouse-down from the `TextField`.)
- [ ] With a row expanded, try to drag it by its grip → it does **not** reorder (expanded rows are `moveDisabled`). Hover the grip → the row collapses, and dragging then works normally.
- [ ] Expand a row, then deselect that image in the media grid, then re-select it → its row comes back **collapsed** and draggable, not still expanded (regression: expanded state leaking after deselect).
- [ ] Set alt text and captions on 2+ images, reorder them, click Insert Gallery → check code view: each `alt=""` and `<figcaption class="wp-element-caption">` is attached to the correct image, in the displayed order.
- [ ] Enter alt text and a caption containing `&`, `<b>bold</b>` and a double quote → insert → code view shows them escaped as text, not as live markup, and the gallery card renders normally.
- [ ] Leave alt text and caption blank on an image → insert → that image's markup has `alt=""` and no `<figcaption>` at all.
- [ ] After editing alt text/caption in the sheet, check the image in the WordPress media library (or the Media tab) → its library alt text and caption are **unchanged** (sheet edits are insert-time only).
- [ ] Insert a captioned gallery, make an unrelated visual edit elsewhere in the post, save, re-fetch the raw content → all captions and alts are still present and not duplicated.
- [ ] Save a post containing a sheet-inserted gallery, then make an unrelated visual edit elsewhere in the post and save again → re-fetch the raw content and confirm the gallery block comments are still present (this is the fix for the previous `_rawHTML`-only silent-drop behavior).
- [ ] Open a post containing a gallery authored outside Quill (e.g. in the WordPress block editor) → it loads as a thumbnail-grid card, not exploded into individual resizable images. A single click only selects it.
- [ ] **Editing a gallery** (new local draft; paste `Scripts/fixtures/settings-gallery.html` in code view, switch back): double-click the first card, select the second and press Return, and click the first card's **Edit…** link → each opens **Edit Gallery** with its images in order, its columns, **Keep Current Links**, and **Mixed** for the second gallery. Reorder, change an alt text, change one caption, click **Update Gallery**, Save Locally, then read the draft from SQLite (`docs/gotchas.md`): the attachment links, the custom link, the untouched formatted caption and `is-style-rounded` are all still there, and the gallery comment's keys are in the same order as the fixture. Open the first gallery again, pick **Full Image**, Update → `linkTo` and every `linkDestination` are `media`, still in core's key order. Cmd+Z → exactly that update is undone.
- [ ] Open a gallery for editing, click **Cancel**, then click the toolbar Gallery button and insert → a **new** gallery appears after the selected one; the selected gallery is untouched.
- [ ] Insert a gallery of library images, then edit it → thumbnails, titles and grid checkmarks come back; add an image, pick Full Image and Thumbnail, Update → every image is a `-150x150` file linked to its full-size upload.
- [ ] Edit a gallery whose images were resized or edited in WordPress (one image's file ends `-e…` or is a `-rotated` copy): change only the alt text or the order, leave Size where it opened, Update → each existing image still points at the same file it had, and the gallery's Size menu did not rewrite them to one size. Add an image without touching Size → the new image uses the gallery's size, and the others keep their files. Then change Size → every image switches to it.
- [ ] Open a post containing a gallery with an image caption (authored outside Quill) → make an unrelated visual edit elsewhere and save → re-fetch the raw content and confirm the caption is still present (verifies the `sourceHTML` verbatim round-trip, not just the structured reconstruction path).
- [ ] Insert a gallery (or embed) at the very end of a post, then click just after it → the caret shows as a thin blue vertical bar (not a black horizontal bar). Type → a new paragraph is created at that position and text is entered normally.
- [ ] Click a single (non-gallery) image → in the image toolbar, toggle "Link to Full Image" on → save and check code view/raw HTML: the `<img>` is wrapped in `<a href>` pointing at the media's full-resolution URL. Toggle it back off → save again → the `<a>` wrapper is removed. Open a post with a pre-existing linked image (authored outside Quill) → the toggle shows as already on.
- [ ] Drag an image from Finder onto the editor (or paste one) so it has no `mediaId` → select it → confirm the "Link to Full Image" button is visible and toggling it on wraps the image's current `src` in `<a href>` on save.

### 7.5 Editor — links

- [ ] Select text, click the link button → a link popover appears anchored near the selected text. With no selection, the popover anchors to the toolbar button instead.
- [ ] Type a search query in the link popover → results from posts, pages, categories, tags, and media appear. Search for a name only a category has, then one only a tag has → each is listed, badged "Category" or "Tag", and choosing it fills the URL field with its archive address (regression row 352).
- [ ] As search results appear, the popover grows taller to fit them (results are not clipped or hidden).
- [ ] Select a search result → the URL field fills with that result's address; **Apply** puts the link on the selected text. Manually typing a URL also works.
- [ ] Search for something with no matches → an empty state is shown; no crash.
- [ ] Search while offline → the popover handles the error gracefully (no crash or hang).
- [ ] Insert links with `http://` and `https://` URLs → Cmd+clicking them in the editor opens the system browser. Hold Cmd → links show an underline and pointer cursor. Release Cmd → cursor returns to normal. Insert a `mailto:` link → Cmd+clicking it opens Mail. Insert a `file:///` or `javascript:alert(1)` link in the post → Quill strips the `href` when the post loads (code view shows the text without a link), so there is nothing to Cmd+click.
- [ ] Clicking a link without holding Cmd places the cursor inside the link text (for editing) — it does not open the link.
- [ ] **The editor never navigates away.** Cmd+click an external link → it opens in the browser and the editor still shows the post (toolbar present, content intact, not a blank or remote page). Paste a `<meta http-equiv="refresh">` via code view → the editor stays put. This is the `decidePolicyFor` guard in `EditorCoordinator`; it is only wired up while that method matches `WKNavigationDelegate` exactly, so a "nearly matches" build warning means this test will fail.

### 7.6 Editor — code view

**Entering and exiting**
- [ ] The `</>` button appears in the toolbar's utility group, alongside the spell-check and image-align controls.
- [ ] Click `</>` → the visual editor switches to a code textarea; all other toolbar buttons become disabled; the `</>` button shows an active/highlighted state.
- [ ] The code textarea shows nicely formatted HTML: block elements on their own lines, inline elements (`<strong>`, `<a>`, etc.) stay on the same line as their parent, list items are indented inside their list, table cells are nested under rows, and `<pre>` content is left exactly as-is. Top-level blocks are separated by blank lines.
- [ ] Click `</>` again → the editor switches back to visual mode; toolbar buttons re-enable; any HTML changes made in the textarea are reflected in the visual editor.

**Editing and saving**
- [ ] Make a change in the code textarea, exit code view → the visual editor shows the change.
- [ ] Enter code view without changing anything, exit → the visual editor content is completely unchanged.
- [ ] Enter and exit code view repeatedly without editing → the HTML formatting does not accumulate extra blank lines or whitespace with each cycle.
- [ ] With code view active, press ⌘S → the content from the textarea is saved to WordPress (not stale content from before entering code view).
- [ ] Make a change in the code textarea, press ⌘S without exiting code view first → the change is saved to WordPress.
- [ ] While in code view, click a different post in the sidebar → code view exits automatically and the new post loads in visual mode.
- [ ] In dark mode, the code textarea background and text colors match the rest of the editor (no bright white flash).
- [ ] With the image toolbar or embed menu open, enter code view → both dismiss automatically (no stale floating panels remain).

**Special characters**
- [ ] Write a paragraph containing `5 < 10`, `a & b`, and a `"quoted"` word. Enter code view → the HTML shows `&lt;` and `&amp;`; the quotes stay a plain `"` in text, which is valid HTML (only attribute values need `&quot;`). Switch back to visual → original text is intact. Save and reload → still intact.

**Block posts/pages** (posts created in the WordPress block editor)
- [ ] Open a block-based post that uses Gallery or Columns blocks. Enter code view without making any visual edits first → WordPress block comments (`<!-- wp:gallery -->`, etc.) are visible in the textarea.
- [ ] Open the same post, make a visual edit (e.g. fix a typo), then enter code view → block comments are gone. This is expected: once you edit visually, Quill's editor becomes the source of truth.

**Non-block pages** (pages with plain HTML, no Gutenberg blocks)
- [ ] Open a page with no block comments (e.g. a simple About page). Enter code view → the HTML is indented and readable, not compressed onto a single line.

**Round-trips**
- [ ] Make a visual edit, then open code view → the edit is visible in the HTML.
- [ ] Make a visual edit → save → close the post → reopen → content is intact.
- [ ] Make only visual edits, never open code view → save → content saves correctly.
- [ ] Edit in code view → exit → save → close the post → reopen → enter code view → the edit is present and the HTML is still formatted (not compressed).

### 7.7 Save / publish / draft / schedule

- [ ] Save a local draft → it persists locally only (no network call); toast shows "Saved locally". The toolbar button is **Save Locally** and the primary button reads **Save to WordPress** with the upload icon, not the paperplane.
- [ ] On a local draft, click **Save to WordPress** with Status set to Draft → the toast reads "Saved to WordPress" (not "Draft saved"). Press ⌘S on a draft that is already on WordPress → "Draft saved", unchanged.
- [ ] If the local draft save fails (e.g. disk full) → the editor banner reads "Couldn't save the draft: …" with the failure reason.
- [ ] Publish a local draft → a remote post is created on WordPress; the local copy disappears from the Drafts list; the sidebar selection moves to the new remote item in the Posts or Pages section.
- [ ] A page draft publishes to the pages endpoint; a post draft publishes to the posts endpoint.
- [ ] Press ⌘S on a remote draft → it updates on WordPress while keeping its "draft" status.
- [ ] Press ⌘⇧P or click the publish button on a remote post → the post is saved with the status the Status picker shows (on a draft, set Status to Published first; with Status left at Draft, ⌘⇧P saves a draft — see §7.17). The button label matches the action: "Publish" for drafts, "Update" for published posts, "Schedule" for future-dated posts, "Submit for Review" for pending posts, "Publish Privately" for private posts.
- [ ] Set a future date on a post → status changes to "future" and the post is scheduled. Check on the WordPress server that the scheduled time matches (particularly important for sites in non-UTC timezones).
- [ ] Close and reopen a scheduled post → the correct future date appears in the settings panel.
- [ ] **Unscheduling.** On a scheduled post, set Status to Published and click Publish/Update → the post publishes now: WordPress shows it as Published with the current date (not still Scheduled), and the inspector and the sidebar row show Published with that date. Choose a date in the panel first and publish → the chosen date is kept. Set a scheduled post to Private or Pending and save → no date is sent and it does not publish.
- [ ] **The title badge follows the saved status.** On a draft, open the Status menu and choose Published without saving → the badge next to the title and its tooltip still say Draft, as does the sidebar row. Publish → both change to Published once the save succeeds.
- [ ] Type a new category or tag name in the settings panel, then save → the category/tag is created on WordPress, its ID is attached to the post, and it appears in the category/tag list.
- [ ] If creating a new category or tag fails (e.g. no permission) → the save stops with an error; post content is not lost. Retry the save → any names that already succeeded before the failure are not resubmitted (no "term_exists" error re-blocking the save).
- [ ] **A term that already exists.** In wp-admin create a tag "Quill probe" after Quill has loaded its lists, then in Quill type "Quill probe" as a new tag and save → the save succeeds and the post carries the existing tag, with no error and no second tag. Repeat with a category.
- [ ] **WordPress's reason for a rejected save.** Make the Studio site refuse a save with a 400 (a mu-plugin whose `rest_pre_insert_post` filter returns `new WP_Error('quill_probe', 'Title <b>too</b> long', ['status' => 400])`) → the banner reads "WordPress didn't accept the request: Title too long" with the markup removed, and does not point at Settings. Return a message of over 200 characters → it ends in "…" after 200. Remove the plug-in afterwards.
- [ ] Open a post while offline (or force the full-post fetch to fail) → the editor banner explains the post may be missing content; attempting to save shows "Can't save: this post never finished loading" instead of silently publishing empty content over the real post.
- [ ] **Share.** A published or private post or page shows a Share button (square with an up arrow) in the editor toolbar. It opens the macOS share menu with the post's public URL and title. A draft, scheduled or pending post and a local draft show no Share button.
- [ ] On a new post, leave the slug blank → it stays blank (doesn't inherit another post's slug). Edit the slug and save → the slug is sent. On an existing post, leave the slug blank → the server's current slug is preserved (not overwritten with empty).
- [ ] **Featured image, on a post, a page and a local draft.** Click Choose… and pick an image → the thumbnail shows with its alt text (or "No alt text"), and Replace… and Remove. Save (publish, for the local draft) and reopen → the image is still set. Replace… with another image, save and reopen → the new one is set. Remove, save and reopen → the slot is empty, so `featured_media: 0` reached the server.
- [ ] Drop an image file from Finder on the Featured Image box → the outline turns the accent colour while hovering, "Uploading…" shows, then the uploaded image is set. Drop a HEIC → it uploads as JPEG. Drag a PDF or other non-image file over the box → no outline appears and it can't be dropped, the same as the editor body.
- [ ] Drop a large image on the Featured Image box of a local draft and press Publish while "Uploading…" shows → a toast says the featured image is still uploading and nothing is published. Publish again once it finishes → the post is created with the image.
- [ ] Drop an image on the Featured Image box and switch to another post before the upload finishes → the other post's featured image does not change, and a toast says the image is in the Media Library but wasn't set.
- [ ] **Featured image keeps its file name.** Drop `beach-sunset.png` from Finder on the Featured Image box → in the Media Library (and on the site's Media page) the file is `beach-sunset.png`, not `PNG image.png`.
- [ ] **A section round-trip mid-upload does not set the image.** Throttle the network, drop a large image on the Featured Image box of post A, click Media and then back to A before the upload finishes → A's featured image is unchanged and the reopened editor does not show "Uploading…" or block Save. The image is in the Media Library. Known limit, shared with editor drops: the "wasn't set" toast is drawn on the torn-down editor, so no message shows.
- [ ] Toggle comment status between open and closed → the setting round-trips correctly on save.
- [ ] In the page parent picker, the current page does not appear in the list. Save with a parent selected → the parent is set on the server.
- [ ] The Publish button shows an outline paper plane on a draft (and for other status changes) and an outline up-arrow circle on a published post. Publish a remote draft → the button switches to Update, with the up-arrow icon, straight away, without reselecting the post.
- [ ] **Save, then switch posts while it runs.** Edit post A, press ⌘S, and click post B in the sidebar before the save returns (throttle the network to make the window wide enough). B stays selected and shows its own title and content. A toast names A: “A”: Published, or “A” wasn't saved: with the reason. Reopen A → it has the saved content and no "Unsaved changes restored" toast. Edit B and save → no conflict alert.
- [ ] Repeat with the switch going to another section (Media, Pages) instead of another post → the section you switched to stays selected. The post still saves. The off-post toast is drawn on the editor that the section switch removed, so it does not show; that is known.
- [ ] Publish a **local draft**, then click another section while the request runs → the selection is not pulled back to the newly published post.
- [ ] Publish a **local draft** and keep typing while the request runs → when the new remote post opens, "Unsaved changes restored" shows the text typed during the request, and the Drafts list no longer has the draft.
- [ ] Type a new category name in the settings panel, press Publish, and switch to another post during the request → the category is created and appears in the category list, but is not ticked on the post you switched to. Switch away from a post with a typed but unsaved new category or tag name → the name is not carried into the next post you open.

### 7.8 Conflict detection

- [ ] Open a remote post in Quill. Edit the same post from another client (or directly on the server) so its `modified` date changes. Save in Quill → a "Conflict Detected" dialog appears.
  - [ ] Click "Keep Local" (⌘↩) → Quill saves its version, overwriting the server.
  - [ ] Click "Use Server" → Quill reloads the server's content, discarding local edits. Save again straight away → no second conflict alert. Close and reopen the post → no "Unsaved changes restored" toast, and the edits you rejected do not come back (Use Server deletes the autosave stash). Footnotes show the server's too.
  - [ ] Click "Cancel" → the dialog closes and editing continues; no data is lost.
- [ ] Open a post, immediately save without anyone else changing it → no conflict alert appears.
- [ ] Preview a draft post, then save → no spurious conflict alert appears.
- [ ] **View Post on anything but a draft.** On a published post the toolbar button's tooltip reads View Post (View Page on a page) and File reads View in Browser; on a draft they read Preview and Preview in Browser. Edit a published post and click View Post → the browser opens the live post, and `GET /posts/<id>/autosaves` lists no new autosave.
- [ ] On a site using plain permalinks (`?p=123` URLs), click Preview → the browser opens the correct URL with `&preview=true` appended (not a malformed double `?`).
- [ ] On a site using pretty permalinks (`/my-post/` URLs), click Preview → the browser opens `…/?preview=true`.
- [ ] **Preview is guarded like Save.** Open a post while offline (so its load fails), reconnect, and click Preview → an error ("Can't preview — this post never finished loading…"), and no browser opens. On a post that raises the block-risk banner, edit it and click Preview before acknowledging the banner → refused the same way.
- [ ] Type a word and click Preview within half a second → the preview shows that word (the pending typing is flushed first).

### 7.9 Autosave / unsaved changes / navigation

- [ ] Edit a remote post, wait 30 seconds → an autosave is created. Navigate away and back → a "Unsaved changes restored" toast appears and the stashed edits are shown.
- [ ] Open a remote post that has no local changes → no "Unsaved changes restored" toast appears.
- [ ] Edit a local draft, navigate away without saving → switch back and reopen it → the edits are preserved.
- [ ] Edit a local draft, immediately click the Media section (before the 30-second autosave timer fires) → switch back to Drafts and reopen the draft → the edits are present.
- [ ] Edit a remote post, immediately click the Media section → reopen the post → "Unsaved changes restored" toast appears and the edits are shown.
- [ ] Switch directly between two posts (without going through Media) → edits from the first post don't leak into the second; no duplicate autosaves.
- [ ] Edit a remote post and navigate away → the edits are stashed locally but not pushed to WordPress.
- [ ] Successfully publish or update a post → reopen it → no "Unsaved changes restored" toast (the stash was cleared on save).
- [ ] Edit a local draft → the window's close button shows the standard unsaved-changes dot. Save it (⌘S) → the dot clears.
- [ ] Edit a remote post → the same dot appears, and clears on Update.
- [ ] Switch from a dirty post to a clean one → the dot clears rather than sticking to the window.
- [ ] Edit a post, then click the Media section without saving → the dot clears as the editor closes. SwiftUI can detach the marker view before it is dismantled, so a teardown that reads `nsView.window` finds nothing and leaves the dot lit with no editor open.
- [ ] Rapidly switch between several posts → no autosave data from one post appears in another; no crashes.
- [ ] Quit the app with unsaved local-draft edits → relaunch → the edits are recovered.
- [ ] **Quit saves the open post.** Type into a remote post and press ⌘Q within half a second → relaunch and reopen it: "Unsaved changes restored" shows everything typed, the last characters included. Repeat on a local draft → the draft has every character.
- [ ] Type a word and switch posts (or press ⌘S) within half a second → the word is in the stash (or the save). The editor's 500ms debounce is flushed before any save, preview, switch or quit.
- [ ] **Settings count as unsaved.** On a clean remote post, change only a setting (tick a category, edit the excerpt) → the edited dot and the Revert button appear. Revert → the setting goes back to the server's value. Change a setting, switch away and back → no "Unsaved changes restored" toast (only the body is stashed).
- [ ] Open a remote post, make edits → a "Revert" button appears in the editor header. Click it → a "Revert to Server Version?" dialog appears.
  - [ ] Click "Revert" (⌘↩) → local edits are discarded and the server content reloads.
  - [ ] Click "Cancel" → editing continues; no data is lost.
- [ ] The Revert button does not appear for local drafts.
- [ ] The Revert button does not appear for a remote post that has not been edited.
- [ ] Click Revert, confirm, then switch to another post before the reload returns → the other post keeps its own content; the reverted post's server copy does not land in it.
- [ ] Trigger two toasts in quick succession (e.g. two rapid saves) → the second toast's dismiss timer is not cut short by the first toast's timer; it stays visible for its own full duration.

### 7.10 Delete / trash

- [ ] Right-click a remote post and choose Move to Trash → a confirmation dialog appears. Confirm → the post moves to WordPress Trash (recoverable, not permanently deleted).
- [ ] Same test with a page → the page moves to Trash.
- [ ] Trash the post that is open in the editor → its editor closes; it does not stay open and editable.
- [ ] **Already trashed elsewhere.** Trash a post in WP Admin while Quill still lists it (no refresh), then Move to Trash in Quill → no "Delete Failed (HTTP 410)" alert; the row goes as if Quill had trashed it.
- [ ] Delete a local draft → it disappears from the sidebar and is removed from local storage.
- [ ] Delete a media item → a confirmation dialog warns that deletion is permanent. Confirm → the item is gone from both the grid and the WordPress server.
- [ ] If deletion fails (e.g. no permission, or offline) → an error alert appears; the item remains in the list.
- [ ] Click Cancel on any delete confirmation → nothing happens.

### 7.11 AI features (requires a Claude API key)

**Setup**
- [ ] With no API key configured: the pencil (✦) and checkmark buttons in the editor toolbar are hidden, and AI items are absent from the right-click context menu.
- [ ] Add an API key in Settings → both toolbar buttons appear and AI context menu items appear, without relaunching the app.

**Model and Reasoning (Settings)**
- [ ] With no API key, the Model picker's caption reads "Enter an API key to load models."
- [ ] Enter a key → the Model picker fills from the Models API; with no saved pick it selects the newest Haiku. Quit, go offline, relaunch → the saved list still shows and AI calls still use the saved model.
- [ ] Pick an adaptive-thinking model → Reasoning has no "Off". Pick Haiku 4.5 → Reasoning offers Off, Low, Medium, High. The Reasoning caption reads "Higher levels think longer before answering. Responses take more time and cost more."
- [ ] Pick a model that can't search → the Web Search caption reads "This model can't search the web." and the toggle is disabled.
- [ ] Edit `ai_settings.json` so `model` names an ID the API no longer lists, reopen Settings with a key → the caption reads "Your saved model is no longer available. Switched to <name>." and the picker shows that model.
- [ ] Change Model or Reasoning without pressing Save, close Settings → the AI features keep using the saved choice.
- [ ] Complete onboarding with an API key, or upgrade with an `ai_settings.json` that has no `models`, and don't open Settings → `ai_settings.json` gains a `models` list within a few seconds of launch.
- [ ] **Settings does not save over what the app stored meanwhile.** Move `ai_settings.json`'s `models` list aside, launch and open Settings at once, wait for the list to load in the background, then press Save → the file still holds the `models` list. Likewise, with Settings open, run Generate with Web Search on, then press Save → `webSearchToolByModel` is still in the file.

**Style guide**
- [ ] Choose Posts…, pick sample posts on varied topics, Save → a style guide is generated ("Analyzing writing style…", then "Saved."). Re-save with the same sample posts → no new Claude call is made. Change the site URL → sample posts and style guide are cleared.
- [ ] The Writing Style row is one control tall: the sample count is a caption under the label, as Reasoning's is, and Choose Posts… and Regenerate sit side by side.
- [ ] Click Regenerate → a new guide is generated with the selected model, about 500 words, under the eight labels from "Voice and tone:" to "Avoid:". It describes habits, not topics, and quotes only words or short phrases.
- [ ] Manual prompt check, a few cents per run: `python3 Scripts/style-guide-probe.py <model-id> [effort]` reads the API key, site credentials and sample post IDs from `~/Library/Application Support/Quill/`, fetches those posts, then prints the guide, its word count and stop reason, and how many of its quotes appear in two or more samples. Run it after changing `AIPromptBuilder.styleGuideGenerationPrompt` or the sample reduction; the probe's `PROMPT` must match the Swift prompt.

**Generate content**
- [ ] Click the pencil button on an empty editor → the generate dialog opens directly. On a non-empty editor → a "Replace Content?" confirmation appears first; on a post it says the excerpt is replaced too, on a page it doesn't.
  - [ ] ⌘↩ confirms from the keyboard; Escape or Cancel dismisses without generating.
- [ ] Generate a post → the title, the body (headings, paragraphs, lists as the description needs) and, on a post, the Excerpt field are filled. On a page the excerpt is not touched.
- [ ] Generate with Web Search on, about something recent → facts taken from a search are linked inline to their sources; the result is coherent, not fragmented.
- [ ] If the reply is cut off → a "Post was cut off" alert with only Get Full Version (⌘↩) and Cancel. Get Full Version retries with the larger limit. If that is cut off too → the sheet shows "The post was too long to finish. Try a shorter description."
- [ ] A cut-off error from a request sent with reasoning on suggests a lower reasoning level. With Reasoning at Off → the message says to try again with less text and does not mention reasoning.
- [ ] Generate a post in French → the space before `?`, `!`, `:` and `;` is kept (`Pourquoi ?`), while a space before `,` or `.` is still closed.

**Selection operations (right-click menu)**
- [ ] Select some text, right-click → Make Longer, Make Shorter, Rephrase, Fix Spelling & Grammar, then Convert to Table and Convert to List after a separator. Each produces a correct result when clicked.
- [ ] Deselect all text, right-click → the AI items are absent. Right-click inside a footnote body → the AI items are absent.
- [ ] The AI menu items are not hidden by macOS AutoFill or Services items that may be injected into the menu.
- [ ] Select a sentence with a link, bold text and a footnote marker, then run each command → the link keeps its URL, the bold stays where its words stay, and the footnote marker and its body survive. Claude never invents a new link.
- [ ] Select a sentence holding an ordinary superscript (`E=mc²` written with Gutenberg's Superscript format) and Rephrase → the superscript is still a superscript after Accept.
- [ ] Fix Spelling & Grammar on a sentence with a typo → only the error changes. On a sentence with no errors → the text comes back unchanged.
- [ ] Rephrase → the same meaning at about the same length, in the author's voice.
- [ ] Select text inside a bullet list, right-click → every command keeps the list: same items, still a list. In a table → same rows and columns.
- [ ] Drag-select in reverse (from bottom to top) → AI menu items still appear for selections ≥ 10 characters.
- [ ] Make Shorter on one sentence in the middle of a paragraph → only that sentence changes; the sentences before and after it stay, and the paragraph is not split.
- [ ] Make Longer on one sentence → the result is a few sentences in the same paragraph, not several new paragraphs. Make Shorter on a long paragraph → it stays one paragraph.
- [ ] A request Claude refuses → the original text is restored and the banner reads "Claude declined this request."

**Result handling**
- [ ] AI-generated content replaces the selected text cleanly — no empty paragraphs appear before or after the inserted content. Save and check the raw HTML for stray `<p></p>` tags.
- [ ] Click Accept → the AI content is kept; click Discard → the original content is restored.
- [ ] With the result showing, click elsewhere in the post (or another paragraph, the toolbar or the sidebar) → the bar goes and the AI content is kept; ⌘Z then removes it and brings the original back.
- [ ] If the AI returns tables, lists, or headings, save and fetch the raw HTML → it has proper WordPress classes (`wp-block-table`, `wp-block-list`, `wp-block-heading`, etc.).
- [ ] If Claude errors or times out → the original text is restored, the editor banner gives the reason (offline, key rejected, rate limit, overloaded), and the editor is not corrupted.
- [ ] Disconnect from the internet and trigger an AI operation → the error message reads as a clear "couldn't reach the Claude API" message, not a raw NSURLError string.
- [ ] Trigger an AI operation via the right-click menu on one selection, then — while "✶ Rewriting…" or the result bar is still showing — right-click a different selection and trigger another AI operation → it is refused with the toast "Finish the current AI rewrite first…", and the first result still lands in its own range. Only one Accept/Discard bar is interactive; pressing Return or Escape does not double-fire.
- [ ] Select a sentence and ask for a rewrite that will contain `&` (e.g. select "Research and development costs are high." and Make Shorter, which usually returns "R&D") → the editor shows `R&D`, not `R&amp;D`. Save and check the raw HTML → `R&amp;D`, never `R&amp;amp;D`.
- [ ] Select a sentence together with the space after it (drag one character past the full stop) and Make Shorter → the result keeps one space before the next sentence. Repeat with the space before the sentence.
- [ ] Start an AI operation, and while "✶ Rewriting…" is showing, click a different post → the new post opens unchanged, no Accept/Discard bar appears, and the reply never lands in it. Go back to the first post and check its content → no "✶ Rewriting…" text was saved (the placeholder is a decoration, never content).
- [ ] If Claude's reply is empty after cleanup (for example only whitespace or an empty code fence) → the original text is restored and the banner reads "Claude couldn't finish that rewrite. Try again."; no Accept/Discard bar is shown over the placeholder.
- [ ] **Edits made while Claude responds are kept.** Start Make Longer on one paragraph and, while "✶ Rewriting…" shows, type in another paragraph → the typing stays after the result arrives, after Accept and after Discard.
- [ ] **Typing next to the pending text in real WebKit.** While "✶ Rewriting…" shows, click at the very start of the dimmed text and type a few words → every keystroke appears (WebKit drops keystrokes next to a widget decoration in some positions; jsdom cannot show this, see the "widget decoration next to the caret" entry in `docs/editor-gotchas.md`).
- [ ] **Discard after deleting the result.** Let a result arrive, select the whole paragraph holding it and delete it, then Discard → nothing comes back (no fragment of the original reappears). Repeat after ⌘A and Delete → the post stays empty. Repeat with exactly the rewritten text selected from the keyboard (Shift+arrows) and Delete, then Esc → the empty paragraph stays empty.
- [ ] **Discard a table at the end of the post.** Select the last paragraph of a post, run To Table, then Discard → the post ends with the original paragraph and no extra empty paragraph below it, and the edited dot is not lit if the post was clean before.

**AI result bar**
- [ ] The Accept/Discard bar floats above the Quill window but does not float above other apps when you switch away from Quill.
- [ ] The bar has no rectangular shadow artifact around it.
- [ ] Both buttons are clearly visible in light mode and dark mode.
- [ ] The bar sits centred at the bottom of the editor, not beside the result, so it never covers the rewritten text or the text around it. Resize the window while it shows → it stays centred at the bottom.
- [ ] Trigger the AI result bar, then type in the sidebar search field → the bar stays visible and correctly positioned (doesn't disappear or duplicate).

**Evaluate**
- [ ] Click the checkmark button → the panel opens on the review, with rows for Fixes, Ideas and Facts to Check below it. While the requests run, the review shows "Reviewing…" and each row shows a small spinner where its count goes; when they finish, each row shows its count, 0 included. Click a row → its list opens with a back arrow and the list's name in the header; the back arrow returns to the review.
- [ ] The checkmark button is highlighted while the panel is open and disabled while an evaluation runs. Re-evaluate is disabled while one runs, and a new run returns to the review.
- [ ] On a near-empty post → "Add more content before evaluating."
- [ ] Click the checkmark on a post under 100 words, then keep the panel open and type past 100 words → the panel shows an Evaluate button, not a stuck "Reviewing…". Click it → the evaluation runs.
- [ ] Click a row in Fixes or Ideas → the matching text is selected and scrolled into view. Each row shows the original struck through, then "→" and the replacement.
- [ ] Apply on a row → the text changes in the editor, the row reads "Applied", and one ⌘Z undoes it. An applied row stays "Applied" after ⌘Z.
- [ ] Open code view (`</>`) and press Apply → a toast reads "Switch out of code view to apply changes." and the row stays unapplied.
- [ ] Apply a suggestion whose original spans a footnote marker → the marker and its footnote stay; the marker sits after the new words.
- [ ] Apply All on Fixes → every correction that still matches is applied; rows already applied or changed are skipped. Ideas has no Apply All.
- [ ] Edit a flagged sentence by hand → its row reads "Text has changed" and Apply is disabled, without leaving the list. Make the flagged text appear twice → the row reads "Appears more than once".
- [ ] With Web Search on, Facts lists "Check These" with "N claims checked"; each row shows the quoted claim, the explanation, the source sentence and its host as a link. A row with a suggested wording has Use Wording, which behaves like Apply. With no claims → "Nothing to check."
- [ ] A fact-check source opens in the browser only for an `http` or `https` URL; any other scheme shows no link.
- [ ] With VoiceOver on, every Fixes, Ideas and Facts row offers the "Show in Post" action, which selects the matching text.
- [ ] With Web Search off → Facts reads "Turn on Web Search in Settings to check facts." With a model that can't search → "This model can't search the web. Choose another model in Settings to check facts." Either way no fact-check request is made.
- [ ] Footnote bodies are evaluated: a typo inside a footnote is flagged.
- [ ] **Tabs, images and alt text.** Evaluate a post with a Tabs block of three tabs ("Day 1", "Day 2", "Day 3", a paragraph in each), a captionless gallery straight under a heading, and a single image with alt text holding `>` ("Before > after") and a caption → no finding reads the labels run together ("Day 1Day 2Day 3"), calls the gallery's section empty, quotes alt text, a `[Tab]` / `[Image: …]` / `[Caption]` marker or a stray `alt=` as the original, and Apply on a finding inside a tab panel changes that panel's text.
- [ ] If a style guide is saved, intentionally conversational tone that matches it is not flagged.
- [ ] If either request fails → that half shows an inline error and the other half's results still show. Re-evaluate runs both again.
- [ ] Click evaluate, then immediately switch to another post → the old evaluation result does not appear for the new post.

### 7.12 Settings panel & preferences

- [ ] Open the settings panel for a **post** → it shows categories, tags, slug, excerpt, and discussion. For a **page** → it shows parent page, slug, and discussion only (no categories, tags, or excerpt).
- [ ] In the category list, checked categories appear first (alphabetical), then unchecked (alphabetical). This ordering holds when filtering by search and after toggling a category on/off.
- [ ] Selected tag chips above the search box are in alphabetical order; unselected tags in the dropdown are also alphabetical.
- [ ] The empty category field reads "Filter or add categories…" and the empty tag field "Filter or add tags…". Typing in either narrows its list, and Return on a name not in it adds that term.
- [ ] The amber accent color is used throughout the settings panel.
- [ ] Preferences opens from both the app menu (⌘,) and any in-app settings button. The sample post picker is populated (not empty).
- [ ] The post settings, media and writing-check inspectors use Finder-style section headings (small, semibold, secondary, normal case, not uppercase), system rounded-border fields (the excerpt included), and the same 16pt margins. Compare against the sidebar in light and dark.
- [ ] In Preferences, the Save button sits on the window background below the form, with no grey section box behind it.

### 7.13 Window / appearance

The hand-painted title bar is gone (native-ui, 2026-09-18). The window toolbar is
now the system toolbar drawing its own Liquid Glass, so the old title-bar colour
matching and its four-way launch-appearance grid no longer apply. What replaced
them is the toolbar-fade guard: see the toolbar-fade gotcha in `docs/gotchas.md`
and the `.toolbarBackgroundVisibility` entry in `Sources/QuillKit/Views/CLAUDE.md`.

- [ ] With the app open, toggle dark mode in System Settings → the editor, toolbar, and sidebar all switch immediately without relaunching.
- [ ] Enter and exit full screen → the window chrome stays stable.
- [ ] Open a post, then toggle the inspector open and closed → the toolbar does not dim or fade. This is what `InspectorTitlebarFix` suppresses; watch the toolbar, do not glance away.
- [ ] Re-expand the inspector after collapsing it → the content pane's titlebar background does not paint over the inspector's first 52pt.
- [ ] Open a long post and open the inspector → the post body never goes blank during the animation, and the editor narrows smoothly, the way closing the inspector widens it.
- [ ] **Loading cover.** Click a long post in the sidebar → the editor area is covered while the post loads (`EditorLoadingCover`), with no half-drawn page, no blank white flash and none of the previous post's text, and the cover lifts once the content is in place. Click through several posts quickly, in light and dark mode → each one ends on its own content, and the cover matches the page colour. The space under the last paragraph is no taller than a few lines.
- [ ] **No blank flash while resizing.** Open a long post and drag the window edge wider and narrower for several seconds, with and without the inspector open → the editor never flashes blank or white (`SplitItemSizePin`), and the text reflows as the window moves.
- [ ] **One selection colour in the editor.** Select an image, an embed, a gallery, an unsupported-block card, a separator and a range of table cells, and focus the settings dropdown → each draws the same editor-accent outline (`#C77700` light, `#F0B450` dark). The find bar, table-size picker and embed menu use the same accent. Filled buttons (embed Insert, inline-image Apply, the find bar's active toggle) match the link picker's native Apply button: white text on `#C77700` light / `#BF801E` dark. Highlighted table-size cells keep their border in dark mode. Washes come in three strengths, all on the fill amber (`--amber-wash-*`, matching `Color.amberWash`): faint for the ⌘ section tint, selection for selected table cells (the same wash as a selected list row), strong for the table-size picker.
- [ ] Launch the app and watch through the post list arriving → no flash in the toolbar at any point, including the first second.
- [ ] **Title-bar double-click.** In Desktop & Dock, set "Double-click a window's title bar to" Minimize. Double-click empty toolbar space over the sidebar, the start page, Media, and a post with Post Settings open (over the panel too) → the window minimizes each time. Double-click Refresh and a word in the editor → no minimize. Set Zoom → the window zooms; set Do Nothing → nothing happens (`TitlebarDoubleClick`).
- [ ] Select a post, edit it, and save/publish to WordPress → no flash when the request completes.
- [ ] Switch sections (Posts → Pages → Drafts → Media) → no flash.
- [ ] Narrow the window to its 900pt minimum with the sidebar open → the editor toolbar keeps every button at full size and scrolls sideways (trackpad or wheel), with a fade on its right edge while more is hidden. Widen it again → the buttons all fit. (There is no overflow menu: the toolbar is `overflow-x: auto` in `editor.html`.)
- [ ] The editor action buttons read as one icon capsule, and the Publish/Update button keeps its colour rather than washing out when the window loses focus.

**Pickers across an appearance switch** — through macOS 26, SwiftUI stamped a fixed `NSAppearance` on the AppKit popup button behind every `Picker` and never refreshed it, so a picker kept drawing its old bezel and label color after a switch (light pill with dark text in a dark panel; pale, near-invisible text in a light one). Quill carried a `.rebuildsOnAppearanceChange()` modifier for this. macOS 27 fixes it: retested 2026-09-18 with the modifier reduced to a true no-op that never reads `colorScheme`, and the sidebar section picker and the inspector's Status picker both repainted correctly in both directions without a relaunch. The modifier is deleted. Keep checking both directions as a regression guard, since each leaves a picker wrong in a different way.

- [ ] Open a post's settings panel in **light**, switch the system to **dark** → the Status picker (and Parent Page picker on a page) turns dark with light text, matching the panel.
- [ ] Open the panel in **dark**, switch the system to **light** → the pickers turn light with dark, readable text.
- [ ] After either switch, click the Status picker → the menu opens and changing the selection still works.
- [ ] Open the gallery sheet, switch appearance while it's open → its Link To and Size pickers follow.
- [ ] The title field and top border spacing look correct (no extra gaps or overlap).
- [ ] The app icon appears in the Dock and in the About window.
- [ ] **About window is centred.** Quill → About Quill, on a few launches and with the window already open and closed → it opens centred horizontally and sits clear of the menu bar, never with its left edge at mid-screen.
- [ ] **Window position survives a reboot.** Move and resize the main window, quit, reboot the Mac and launch Quill → the window opens where it was. `defaults read com.siolon.quill` shows `NSWindow Frame main-AppWindow-1` and no new key containing `SwiftUI.WindowGroup<`.
- [ ] On launch, a "Loading editor…" overlay appears briefly and fades out once the editor is ready. It should never stay visible permanently.
- [ ] In dark mode, links in the editor are visible (light blue on dark background), not unreadable dark blue.
- [ ] Switch to dark mode while the app is running → open a post → editor, toolbar, and editor-wrap all start in dark colors immediately (no white flash).

### 7.14 Context menus

- [ ] Right-click in the editor → the menu shows Cut, Copy, and Paste with correct enabled/disabled states. No macOS AutoFill, Services, or other system-injected items appear.
- [ ] Right-click in the title field → only Cut, Copy, and Paste appear. No AutoFill or Services items.
- [ ] Right-click on a misspelled word in the editor → up to 8 spelling suggestions appear above Cut/Copy/Paste with a separator. Click a suggestion → it correctly replaces the misspelled word.
- [ ] Right-click a misspelled word next to an emoji (e.g. `speling 🎉`) → the suggestion replaces only the word without corrupting the emoji or surrounding text.

### 7.15 Spell check

- [ ] Click the "ABC" toolbar button → the words macOS's spell checker flags are highlighted (the system checker decides; it does not flag every typo). Editing a highlighted word clears that word's highlight; the others stay until the next check or until code view rebuilds the document.
- [ ] Spell check runs without crashing on the current macOS version.

### 7.16 Stats panel

- [ ] The stats area shows word count, character count, and reading time.
- [ ] Counts update as you type.
- [ ] In code view, the counts freeze. Switch back to visual mode → they refresh.
- [ ] A short post shows "1 min" reading time; longer posts round up (e.g. 400 words → 2 min).

### 7.17 Publish status helpers

- [ ] The publish button label (and File menu item) follows the Status picker, not the saved status: Draft → "Save Draft", Published → "Publish" on a draft or "Update" on a published post, future → "Schedule", pending → "Submit for Review", private → "Publish Privately".
- [ ] The toast message after saving reflects what happened (e.g. "Published" vs "Updated" vs "Scheduled").
- [ ] Set a future date → the status changes to "future" and the button changes to "Schedule".
- [ ] Set visibility to Private → the status changes to "private" and the button changes to "Publish Privately".
- [ ] On a published post, switch the status to Scheduled, Pending or Private → the button's icon changes from the up-arrow circle to the paper plane, since the click moves the post out of public view.

### 7.18 Find & replace

- [ ] Press ⌘F (or click the toolbar button) → the find & replace bar appears. Press Escape or the close button → it closes.
- [ ] Type in the Find field → all matches in the editor are highlighted in yellow.
- [ ] The match counter shows "1 of N" and updates as you change the query.
- [ ] Click Next/Previous → the highlight moves between matches and wraps around at the beginning/end.
- [ ] Type a replacement, click Replace → the current match is replaced and the highlight advances to the next match.
- [ ] Click Replace All → every match is replaced in one operation.
- [ ] Toggle case-sensitive mode on → a lowercase query no longer matches uppercase text.
- [ ] In code view, the find bar is hidden and no highlights appear in the textarea.

### 7.19 Embeds

- [ ] Paste a YouTube, Vimeo, or Twitter/X URL into the editor → it displays as an embed card showing the provider name and URL.
- [ ] Insert YouTube, Vimeo, X, SoundCloud and TikTok URLs through the toolbar Embed button → the cards read "YouTube embed", "Vimeo embed", "Twitter embed", "SoundCloud embed" and "TikTok embed"; an address on another site reads "Embed".
- [ ] Save and fetch the raw HTML → the embed is a valid Gutenberg `wp-block-embed` block with correct provider classes (e.g. `is-type-video is-provider-youtube wp-block-embed-youtube`).
- [ ] Close and reopen the post → the embed card still renders correctly.
- [ ] View the post on the live WordPress site → the embed renders as the expected player/widget.
- [ ] Paste an unrecognized URL alone on a line → it stays a plain link paragraph (only known hosts become embeds on paste; `docs/paste.md`). Enter the same URL through the toolbar Embed button → it saves as a generic `wp-block-embed` block without provider-specific classes.
- [ ] An embed card does not show resize handles or get treated as an image.

### 7.20 Footnotes

- [ ] Click the toolbar's `*` (Footnote) button → a superscript `[1]` appears at the cursor and a matching entry appears in the footnotes list at the bottom of the document.
- [ ] Insert a second footnote → it is numbered `[2]`. The numbers follow document order.
- [ ] Delete a footnote marker from the text → its entry is automatically removed from the footnotes list.
- [ ] Press Enter inside a footnote entry → a line break (soft break) is inserted within the entry; the text is not lost or swallowed.
- [ ] Type text in a footnote list entry → the text is preserved on save.
- [ ] Click a footnote number in the list → the cursor jumps to the corresponding marker in the text (just after it).
- [ ] Click the ↩ button at the end of a footnote entry → the cursor jumps to the corresponding marker in the text.
- [ ] Save the post → fetch the raw HTML (`?context=edit`). The content ends with `<!-- wp:footnotes /-->` and **no** list; the bodies are in `meta.footnotes`. Markers are `<sup>` elements carrying core's `<fnId>-link` id, and there is no `↩` back-link anywhere in the content — WordPress renders that itself.
- [ ] **A block after the footnotes.** Click just below the footnotes list (the caret shows as a thin vertical bar), type a paragraph and save → the raw content has a blank line between `<!-- wp:footnotes /-->` and the paragraph's `<!-- wp:paragraph -->`, not the two comments glued together. Open the post in Gutenberg, save without editing, and fetch the raw content again → the spacing is unchanged.
- [ ] Close and reopen the post → footnotes render correctly and are editable; the ↩ button is present in each entry in the editor.
- [ ] **Preview sends the notes.** On a draft with footnotes, edit a note and click Preview → the preview shows the edited note. Undo the edit back to the saved text and Preview again → the preview, and the draft on the server (`?context=edit`), show the saved note, not the edited one.
- [ ] View the post on the live WordPress site → footnote numbers are clickable links to the footnote list, exactly one back-arrow per note, and it jumps back to the inline marker.
- [ ] **Edit only a footnote body** — change nothing else in the post. The window's unsaved-changes dot appears, the autosave fires, and switching to another post and back keeps the edit. (Before this was fixed the post never read dirty and the edit was lost.)
- [ ] **A post that has a footnotes delimiter but no meta behind it** shows a non-editable card when it has no footnote markers. When it has markers, it shows the footnotes list with an empty note for each marker and no card; writing a note and saving stores it in meta. Saving without touching either leaves it alone.
- [ ] **Legacy migration:** open a post whose footnotes were written as an inline list by an older build. Save it without editing → unchanged. Now type one character and save → the bodies move into `meta.footnotes`, the list leaves the content, and no stray backref is stored.
- [ ] Open a post with footnotes in code view → the source shows the delimiter, not the list. Leave code view without editing → the notes are still there.
- [ ] With the cursor inside a footnote entry, toolbar buttons for block operations (headings, blockquote, code block, lists, table, image, embed) are disabled.
- [ ] With the cursor inside a footnote, pressing keyboard shortcuts for block operations (e.g. ⌘⇧7 for ordered list, ⌘⇧8 for bullet list) does nothing.
- [ ] With the cursor inside a footnote entry, Backspace and Delete keys work normally (can delete characters and merge text).
- [ ] Drag an image from Finder onto a footnote entry → an info toast appears ("Images can't be inserted in footnotes") and the image is not inserted.
- [ ] Paste rich content (containing headings, lists, or images) into a footnote → block elements are stripped; only inline text and formatting survive.
- [ ] On a new local draft, open code view and type a paragraph with a footnote marker plus its `<ol class="wp-block-footnotes">` list; leave code view and press ⌘S → `local_drafts.footnotes` holds the body (check with `sqlite3`), the content holds one `<!-- wp:footnotes /-->`, and the note is still there after switching drafts and back. Repeat with a typed `<!-- wp:footnotes /-->` above the list → still one delimiter and no "not editable" card.

### 7.21 Update checker

- [ ] Launch the app → if the latest release at `api.github.com/repos/cpoteet/Quill/releases/latest` has a higher version than the running build, a banner appears in the sidebar with the new version number.
- [ ] Click "View Release" → opens that release's GitHub page in the default browser.
- [ ] The page "View Release" opens is an `https://github.com/…` URL. The checker ignores a release whose `html_url` is anything else, so no banner appears for it.
- [ ] The banner version number has no leading `v`, even though the Git tag does.
- [ ] The banner is the first row in the sidebar list, above the posts — not below them. Check with a site that has enough posts to fill the list.
- [ ] Click the dismiss (×) button → the banner disappears and does not reappear for the same version on subsequent launches.
- [ ] If the remote version equals or is older than the current version, no banner appears.
- [ ] With no internet connection at launch, toggle the sidebar hidden and visible again (or otherwise trigger a remount) once connectivity returns → the update check runs again and a banner appears if applicable (a failed first check should not permanently skip checking for the rest of the session).

### 7.22 Block-risk banner

Run this on a **new local draft**, never a published post.

- [ ] Open a post containing a block Quill cannot model and does not preserve → no banner. Preservation is the normal case; the banner means content actually went missing.
- [ ] Force the failure case: in code view of a new draft, replace everything with `<!-- wp:paragraph --><p>Keep me</p><!-- /wp:paragraph -->` and `<!-- wp:heading --><p>Not a heading</p><!-- /wp:heading -->` (a delimiter around markup Quill cannot read as that block), and leave code view. A banner appears naming the block ("A **Heading** block didn't survive loading into Quill…"), in the singular if it is one block and the plural if it is more, and it says this is Quill's limitation rather than something you did. Pasting a supported-but-unmodeled block and deleting its card does **not** raise it: the check runs only when content loads and when code view exits with an edit.
- [ ] **While the banner is unacknowledged, saving is refused** — ⌘S, Publish/Update, Save Draft and Save Locally all show the "Can't save yet" message.
- [ ] Switching to another post while the banner is up does **not** write the squashed content (check the draft in SQLite, not through the UI — see the root `CLAUDE.md`).
- [ ] Closing the editor while the banner is up does not write it either.
- [ ] Autosave is suspended while the banner is up — no new row appears in the `autosaves` table.
- [ ] Acknowledge the banner → the wording changes, saving is allowed, and the banner stays on screen.
- [ ] Save to WordPress → the banner moves to its past-tense stage and points at WordPress revisions as the way back. Save Locally leaves the acknowledged wording, since a local draft has no revisions.
- [ ] **Repair the post in code view** (paste the missing block back) and leave code view → the banner clears itself and saving works again, without reopening the post.
- [ ] **Undo takes the banner back.** Raise the banner as above, then press ⌘Z → the lost block's markup is back and the banner goes; ⌘⇧Z → it returns. **Two code-view sessions:** with the banner up again, wait a second, open code view, add a paragraph and leave code view (the banner stays); press ⌘Z → the paragraph goes and the banner stays; ⌘Z again → the lost block is back and the banner is gone. Type a word and switch to another post → the word reaches the draft in SQLite (autosave is no longer held back).
- [ ] Reopen a post that was already saved with a block missing → **no** banner. The loss is already in the saved content, so there is nothing left to warn about.
- [ ] **A post you have not edited never raises a blocking banner.** Open a post, do not type, press ⌘S → it saves. An untouched post writes its original bytes back, so there is nothing to lose.
- [ ] Switch to another post and back → the banner state belongs to the post, not the window.
- [ ] **The banner does not crash Quill.** Open a post whose banner appears, then toggle the inspector, resize the window, and switch posts → no crash. Save Settings while that post is open → no crash. A `.fixedSize` on the banner text caused an AppKit constraint loop here.

### 7.23 Container blocks & the insert menu

- [ ] The toolbar has a labelled insert button; opening it lists every container block Quill can insert.
- [ ] With the caret in a heading with text, insert Preformatted and then Pullquote → the heading stays a heading and each new block appears after it.
- [ ] With the caret in the middle of a paragraph's text, insert a Separator, a Table and Custom HTML → the paragraph stays in one piece and each new block appears after it.
- [ ] Insert each of Columns, Details, Buttons, Accordion, Tabs, Pullquote, Preformatted and Separator → each appears, the caret lands somewhere sensible inside it (the first tab panel, the first column, the accordion title, the details summary), and the menu closes.
- [ ] Type into each one, save, reopen → the text is there and the block still renders as a block.
- [ ] Open each in Gutenberg → no validation warning.
- [ ] **Delete gesture:** with the caret inside a container, the ✕ appears at the far right of the contextual toolbar row (its tooltip reads "Delete block"). Press it → the block goes, the caret lands in the block after it (or the one before, if nothing follows), and deleting the only block in the post leaves an empty paragraph to type in.
- [ ] ⌘⇧⌫ does the same thing. Neither offers itself in ordinary body text.
- [ ] Inside nested containers, the gesture removes the innermost block first.
- [ ] **Exit gesture:** Esc leaves a tab panel, a column, a table, a details body, a blockquote, a code block and a preformatted block, landing in the paragraph below — creating one if the block is last, reusing the one already there if not. Nested containers step out one level at a time.
- [ ] Esc with a menu open closes the menu instead of leaving the block.
- [ ] Enter twice does the same as Esc in a tab panel, a column, a details body, an accordion panel and a pullquote. Enter in a table cell still just adds a paragraph, and Enter mid-paragraph still splits it.
- [ ] **Columns:** in a two-column block, press Enter after text in the left column and then in the right → each time the new line stays inside its column, and the dashed separator runs the full height of the taller column. An empty line in the middle of a column takes more Enters without creating a column, and an empty last bullet in a column ends the list without leaving the column.
- [ ] **Buttons:** Enter in a button with text makes a new button; Enter in that empty button removes it and puts the caret in a paragraph below the block. With the caret in an empty button between two others, Enter leaves two Buttons blocks with an empty paragraph between them. Open the post in Gutenberg → no validation warning.
- [ ] **Empty titles:** a freshly inserted accordion or details shows a greyed hint in place of its title. Clicking the row places the caret in the title rather than collapsing the block; typing clears the hint, emptying it brings it back. The hint never appears in the saved content, and the row is no taller for having one.
- [ ] Clicking anywhere on an accordion header row or the details arrow collapses the block; clicking the title text places the caret.
- [ ] **Cite:** inside a pullquote or a blockquote, the toolbar offers a "Cite" control. Adding one puts the caret in it ready to type; Enter leaves the quote; removing it takes the citation away cleanly. It saves inside the blockquote, where core puts it.
- [ ] Collapse state, hints and selection chrome never reach the saved markup — check the raw content after collapsing things and saving.
- [ ] **Inserts from a container title.** With the caret in an accordion heading, a tab title and a button, each both empty and with text, insert Table, Image, Gallery, Tabs, Accordion, Buttons, Details, Separator, Preformatted, Pullquote, Columns, Markdown and Embed → the container stays whole and the new block lands straight after it. Inserting an Accordion puts the caret in its heading. One ⌘Z removes the insert.

**Custom HTML**
- [ ] The insert menu lists Custom HTML after Preformatted. Choose it → the "Custom HTML" sheet opens; type HTML and press Insert (⌘↩) → a "Custom HTML" card appears at the caret. Save → the raw content holds a `<!-- wp:html -->` block, and Gutenberg opens it as a valid Custom HTML block.
- [ ] Insert Custom HTML with the caret inside a column or a quote → the card goes after the whole container.
- [ ] **Inserts from a pullquote or a list.** With the caret in a pullquote's text, insert Preformatted, a Table, Columns and an Image → each lands after the whole pullquote, which stays one valid Pullquote block. With the caret in a list item, a nested one too, insert the same → each lands after the whole list, which stays one list. With the list inside a quote or a column → the block goes after the list and stays in that quote or column. Save, open in Gutenberg → no block is invalid.
- [ ] Click Edit… on the card, or double-click the card → "Edit Custom HTML" opens with the block's HTML. Change it and Save → only that card changes, and one ⌘Z restores the old HTML.
- [ ] Click Edit… and Save without changing anything → the post is not marked edited, and a save leaves the raw content byte-identical.
- [ ] HTML holding `<script>` or an `onerror` handler never runs in the editor.
- [ ] **CSS and JavaScript tabs.** As an Administrator on a single site, the sheet shows HTML, CSS and JavaScript tabs. As a user WordPress would strip code for — an Editor on multisite, a multisite site Administrator who is not a super admin, or anyone on a site with `define('DISALLOW_UNFILTERED_HTML', true)` — only the HTML editor shows, unless the block being edited already holds CSS or JavaScript.

### 7.24 Block settings & style controls

- [ ] With the caret inside a block that has settings, a second toolbar row appears naming only that block's group; it disappears when the caret leaves, and nested containers show both groups at once.
- [ ] One hairline separates the toolbar from the post, under whichever bar is last: under the main toolbar alone, under the second row when it shows, and under the find bar when that is open. No line sits between the two toolbar rows, and none is doubled. Check light and dark.
- [ ] Toggle each style control (button, quote, separator, image, table) → the style applies in the editor, survives a save and a reopen, replaces the previous style rather than stacking, and leaves classes you wrote yourself alone.
- [ ] Open each in Gutenberg → the style shows there too, and the block is valid.
- [ ] **Accordion icons:** change the icon and its position → every heading in the accordion changes with the block, one undo reverses the lot, and an item added afterwards inherits the setting.
- [ ] **Styles read apart in the editor.** A Fill button has a tinted face and no edge; switch it to Outline → an edge and no face. In an accordion's toolbar the icon side is a Left | Right pair with the current side highlighted; click the other → it highlights and every heading's icon moves. Set a quote to Plain → a faint dashed bar stays at its left edge in the editor, and the saved markup has no extra class or style for it. Centre and right-align a quote with a citation → the citation follows the quote's alignment and sits flush with its text, not pinned right. Light and dark.
- [ ] **Open in new tab:** on a button with a link, the control appears and writes `target`/`rel`; on a button with no link it is hidden, and it appears the moment a link is set. The same control exists for a prose link.
- [ ] **Default tab:** with two or more tabs, one is marked as the default and the mark follows the control, not the caret. With a single tab there is no mark. The mark never reaches the saved markup.
- [ ] **Default tab from a tab title.** With the caret in the second tab's title, the default-tab control in the second row is available; press it → the second tab becomes the default and shows the default mark. A tab title whose panel was deleted in code view does not break the row.
- [ ] **Collapsing from the header moves the caret.** Put the caret in an accordion item's panel text, then click that item's header row → the item collapses and the caret sits in its title; expanding it again shows one caret. Do the same with a Details block's arrow.
- [ ] **Details caret.** Insert Details from an empty paragraph → the caret is in the summary. Insert Details again with the caret in a summary → a second Details block appears after the first, not inside it, with the caret in its summary.
- [ ] **Settings a block has that Quill has no control for** — a column's width, a details `name`, `is-not-stacked-on-mobile` — survive an edit untouched.
- [ ] Turning a setting **off** actually removes it; it must not come back on the next load.
- [ ] **Every setting that writes a class has an editor preview.** A class with no rule in `editor.html` saves correctly but looks dead on the canvas. Any `0` in this output is a missing preview:

  ```bash
  cd Sources/QuillKit/Resources && grep -oE "is-style-[a-z-]+|has-[a-z-]+|is-[a-z-]+" block-settings.js | sort -u | while read t; do echo "$t: $(grep -c "\.$t" editor.html)"; done
  ```

- [ ] **Every `#toolbar-row2` group carries `tb-group`** (and icon-only groups `tb-group-icons`). A group without it falls back to the 26px icon metrics and reads tighter than its neighbours. Any `NO CLASS` in this output is a bug:

  ```bash
  python3 - <<'PY'
  import io, re
  s = io.open('Sources/QuillKit/Resources/editor.html', encoding='utf-8').read()
  row2 = s[s.index('<div id="toolbar-row2"'):]
  row2 = row2[:row2.index('\n    </div>')]
  for m in re.finditer(r'<span id="([a-z0-9-]+)"([^>]*)>', row2):
      cls = re.search(r'class="([^"]*)"', m.group(2))
      print(f'{m.group(1):24}{cls.group(1) if cls else "NO CLASS"}')
  PY
  ```

### 7.25 Tables

- [ ] The table toolbar button opens a size grid rather than inserting a fixed table. Hovering reports the size; clicking inserts exactly that, with a header row. Arrow keys resize and Enter inserts; Escape closes it without inserting; pressing the button again closes it. It refuses inside a footnote, and it is legible in dark mode.
- [ ] Header and footer toggles reflect the sections a loaded table has, add and remove `<thead>`/`<tfoot>` rows of the right width, never create a second header row, and never remove the last remaining row.
- [ ] The footer row is tinted and separated from the body in both light and dark mode, and that styling never reaches the saved markup.
- [ ] The stripes style toggle reflects a loaded style and writes both halves — the class and the comment attribute — when turned on, removing both when turned off.
- [ ] A table caption written in Gutenberg stays a caption in Quill rather than becoming a paragraph, and comes back inside the figure on save.
- [ ] A classic bare `<table>` saves as a `core/table` figure and opens cleanly in Gutenberg.
- [ ] **No block Markdown in a cell.** In a table cell type `- `, `> `, `# `, `1. ` and `---` at the start of a line → each stays literal text; no list, quote, heading or rule appears inside the cell. `**bold**` and `` `code` `` still format.
- [ ] **Known limit:** a table with explicit head/foot sections *and* a colspanned body cell gains a phantom empty cell in the header and footer. This is upstream of Quill's save; it is recorded, not fixed.



### 7.26 Media library (gallery, filters, inspector)

Added 2026-09-19 with the native media panel. None of this is automated — the
`NSCollectionView` bridge cannot be unit tested, and background computer-use
clicks do not reach it (see `Views/Media/CLAUDE.md`). Full-screen control or a
human is required.

- [ ] Media opens on a gallery in the content column, not a sidebar grid.
- [ ] The sidebar lists five filters: All Media, Images, Documents, Audio, Video.
- [ ] **Selected filter is amber.** Click Images, then Documents → the selected row draws the pale amber wash, not grey and not a solid fill, and a post being edited keeps keyboard focus when an upload resets the filter in the background.
- [ ] Single-clicking a thumbnail selects it; the inspector shows it if the inspector was already open (with it closed, selecting does not open it).
- [ ] Arrow keys move the selection left, right, up and down.
- [ ] The inspector follows the selection and shows the right filename.
- [ ] The toolbar's Media Info button is disabled when nothing is selected and the inspector is closed. Open the inspector, then deselect → the button stays enabled, so it can still close the inspector.
- [ ] That button closes the inspector without clearing the selection ring.
- [ ] With the inspector closed, selecting another image does NOT reopen it.
- [ ] Pressing the button again reopens it, showing the current selection.
- [ ] Right-clicking offers Show Details above the other items.
- [ ] Show Details opens the panel on the right-clicked image, with the panel closed beforehand.
- [ ] Editing alt text and clicking away saves, and shows "Saving…" then "Saved" at the right end of the field's label line. With the network off, "Not saved: …" with the reason appears under the field instead. Editable rows are spaced like the read-only rows when nothing is showing.
- [ ] In Title, Alt Text or Caption, type a change and press Esc → the field goes back to its last saved text and loses focus, and nothing is saved (the item's `modified` date in the REST API does not change). Pressing Return or clicking away without changing the text sends nothing and shows no status. With the network throttled, change a field, press Return, change it back and click away before "Saving…" ends → once both saves finish, the REST API has the text the field shows. Esc with no field focused still closes the large preview.
- [ ] Editing the Title and pressing Return saves it, shows "Saved", and the grid tile and window title change to the new title. The WordPress Media Library shows the same title. The Filename row and the URL do not change. Clear the Title and save → the grid tile shows the file name.
- [ ] The field under Alt Text is labeled Caption on an image and Short Description on any other file, as in WordPress's attachment details. Editing the Caption and clicking away saves it and shows "Saved". A caption with a link shows the raw HTML, as WordPress's own Caption field does, and saving it leaves the link intact in the WordPress Media Library.
- [ ] On a new local draft, insert an image with a library caption from the media picker (toolbar image button) → the caption appears under the image with its link and formatting, the caret is in a new paragraph below, and code view shows the caption inside `<figcaption class="wp-element-caption">`. An image with no caption inserts with an empty caption, as before.
- [ ] The inspector shows File Size under Dimensions (e.g. "45 KB"), matching the size in the WordPress attachment details. An item without a stored size shows no File Size row.
- [ ] **Esc during a save puts back the submitted text.** Throttle the network, change a field, press Return, then press Esc while "Saving…" shows → the field keeps the text you submitted (not the older saved text), and once the save finishes the REST API has that text.
- [ ] **A Title or Caption save during a search keeps your place.** Search a term that matches 30+ items, scroll to page 2 or later and select an item there, open its inspector and open the large preview. Rename the item (or edit its Caption) so it no longer matches the search → its tile disappears from the grid, the inspector still shows the item, the selection and preview are not closed, and the grid does not jump back to page 1. Scroll to the bottom → the next page continues with nothing skipped or repeated. Edit a Title so it still matches → the tile stays and nothing reloads. Alt Text saves never remove a tile.
- [ ] During a search, rename an item so it stops matching (its tile disappears), then rename it back with the inspector still open → the search reloads and the tile is back in the grid.
- [ ] **Tiles fill the row.** Resize the window and open and close Media Info → the thumbnails grow and shrink to use the full width (no more than a pixel of spare width at the right), never narrower than about 140 pt, and a very narrow window shows one column.
- [ ] **No thumbnail flash.** With 30+ images loaded, open and close Media Info, and drag the window edge wider and narrower → the thumbnails do not return to their gray placeholder, and the inspector slides in without a late pop (`SplitItemCollapseFix`, `InspectorTitlebarFix`, `SplitItemSizePin`).
- [ ] Space opens the large preview. Space closes it. Escape closes it.
- [ ] Double-clicking a thumbnail opens the large preview.
- [ ] Closing the large preview (Space, Esc, Back to Media, or a click outside it) deselects the item, and the open inspector shows "No Selection". Esc with no preview open and nothing focused leaves the selection alone. Clicking another filter in the sidebar deselects the item; clicking the filter that is already selected does not. Uploading a PDF while Images is selected still switches to All Media with the upload selected.
- [ ] Typing a space in the search field does NOT open the preview.
- [ ] Scrolling to the bottom loads the next page.
- [ ] **A first page that fits the window still pages.** Make the window tall enough (or wide enough) that all 30 thumbnails are visible with no scrollbar → page 2 loads anyway. Paging hangs off the last cell being displayed, not off scrolling, so an unscrollable first page must not strand the library at 30 items.
- [ ] Each filter returns the right items; Documents covers PDFs but not `.txt` — a `.txt`/`.csv`/`.vtt` file appears under All Media only (WordPress's `media_type` takes one value; see `docs/gotchas.md`).
- [ ] A filter with no results shows "No media yet"; a search with none shows "No Results" and "Check the spelling or try a new search.".
- [ ] Switch between filters quickly (Images, Documents, Audio, back to All Media) → each shows a spinner while it loads and never flashes "No media yet" before its items arrive. A filter that really has nothing still ends on the empty state.
- [ ] The toolbar Refresh button reloads and keeps the active filter.
- [ ] Toolbar + menu → Upload Media… opens the file picker and does NOT create a post.
- [ ] With Media Info open on a selected item, choose Upload Media… from the + menu, then cancel or finish the upload → the section stays Media and Media Info stays open (the menu does not run the section-switch animation when Media is already showing). From Posts, Upload Media… switches to Media, and Media Info is not open on arrival.
- [ ] File → New Media… (⌘⌥N) opens the same file picker.
- [ ] Right-clicking a thumbnail selects it and offers Copy URL, Open in Browser, Delete.
- [ ] Deleting removes the thumbnail and clears the selection.
- [ ] **Paging survives a local change.** Delete an item, then scroll to the bottom → the next page continues from where the grid ends, with nothing skipped. Upload an item, then scroll to the bottom → nothing appears twice. Paging sends an offset taken from the item count, so both cases self-correct; a page number would not.
- [ ] Uploading adds a thumbnail, selects it, and shows a spinner while it runs.
- [ ] Upload a file the active filter excludes (select Images, upload a PDF) → the sidebar switches to All Media and the new item is visible and selected, rather than vanishing into a view that cannot show it.
- [ ] Start a second upload before the first finishes → the spinner runs until both are done, not until the shorter one is.
- [ ] Change the filter or the search while a page is loading (throttle the network) → the grid shows only the new filter's items; the old page never lands in it.
- [ ] Upload a file while a search is active → the search clears and the new item is shown and selected.
- [ ] Open the media picker (Insert Image) and the gallery sheet on a site whose newest uploads are PDFs or audio → both show images only, with no empty first page. Upload an image from the picker, then scroll to the bottom → no image appears twice (the sheets page by offset).
- [ ] **A failed load does not loop.** Turn off Wi-Fi and open Media → one failed request (watch the network in Console or a proxy), not a stream of about 20 a second, and exactly one Media Info button in the toolbar.
- [ ] On a site with `WP_DEBUG_DISPLAY` on and a plugin that prints a PHP warning, Media still loads. If a warning still reaches the reply, the error says a plugin or theme may be adding text to it.
- [ ] No bottom button strip remains, and there is exactly one Refresh button and one + menu.
- [ ] The gallery renders correctly in light and in dark appearance. Judge colour from a native-resolution screenshot, not a downsampled one.

### 7.27 Menu bar, Help & the public site

Added 2026-09-20 with the open-source release work. The Help items and the About
window's licence link all point at `quill.siolon.com`, which is published from
`site/` by the GitHub Pages workflow — a 404 here means the deploy, not the app.

**Help menu**
- [ ] Help → **User Guide** opens `quill.siolon.com/docs.html` in the default browser, and the page loads (not a 404).
- [ ] Help → **Changelog** opens `quill.siolon.com/changelog.html`, and the newest release at the top matches the running build's version.
- [ ] The Help menu contains only those two items — no leftover "Quill Help" wording, and no macOS-injected Search field behaviour that swallows them.
- [ ] About Quill → the **License** link opens `quill.siolon.com/license.html`. The credit links (Tiptap, ProseMirror, Marked, SQLite.swift) each open their own site.
- [ ] The version shown in About matches the version the update checker compares against.

**Menu commands**
- [ ] File → New Post (⌘N) and New Page (⌘⇧N) each create a local draft in the right section, from any section including Media.
- [ ] File → New Media… (⌘⌥N) opens the file picker and does not create a post.
- [ ] Edit → **Paste as Markdown** (⌘⇧V) converts Markdown on the clipboard into real blocks (a heading stays a heading, a list stays a list). Plain ⌘V in the same spot is unaffected and still pastes normally.
- [ ] Edit → Find… (⌘F) opens the find bar; File → Save (⌘S) and Publish (⌘⇧P) match the buttons in the editor.
- [ ] In Media, and with no post selected, Edit → Paste as Markdown and the Find and Move submenus are greyed out; open a post afterwards → all work at the first try, and Edit → Move lists Block Up and Block Down, a divider, then Section Up and Section Down (greyed out unless a heading is selected in the focused Outline).
- [ ] **Find and Code View from the menus.** On a post with a word used three times: Edit → Find → Find Next (⌘G) with the bar closed opens it, as ⌘F does; type the word, then ⌘G and ⇧⌘G step forward and back through the matches, from the find field and from the editor. While a post is still loading, Show Code View and Edit → Find are greyed out. View → Show Code View switches to the HTML and the item then reads Hide Code View, and Edit → Find is greyed out; Hide Code View switches back. Clicking `</>` instead updates the menu title the same way. Open another post while in code view → the item reads Show Code View. In Media with a post still selected they stay greyed out.
- [ ] File → Revert to Saved and Preview in Browser are enabled on a remote post and disabled on a local draft.
- [ ] View → Refresh (⌘R) reloads the current section — including while the sidebar is collapsed.

**The site itself**
- [ ] `quill.siolon.com` loads over HTTPS, and the download link on it fetches the current release.
- [ ] The docs page (`site/docs.html`) matches the app: spot-check a few sections against the running build, and confirm nothing describes the pre-native-UI interface (a hand-painted title bar, a toolbar section picker, a sidebar media grid).
- [ ] The changelog's newest entry lists this release's changes; older entries are left as they shipped, including the original "Quill Help" wording for v1.7.0.

### 7.28 Paste

On a new local draft, connected to a test site (a pasted image uploads to the connected site's media library). After each paste, Save Locally and read the bytes from SQLite (`docs/gotchas.md`), then check them with `Scripts/wp-validator.js` or paste them into the block editor's code editor: no block may come up as "unexpected or invalid content". The automated side is `Scripts/test-editor-paste-sources.js` and the harness in `Scripts/fixtures/paste/README.md`.

- [ ] A Word document with bulleted and numbered lists (one lettered sub-level), a table with right-aligned numbers, a centered line and an embedded picture: the lists are real nested lists, the lettered level stays lettered, the centered line and the cells stay aligned, and the picture uploads (pill, then one toast) and ends with the site's URL, not a `data:` URL.
- [ ] A Google Doc with bold, italic, a link, a nested list and a table: the formatting survives and nothing else turns bold.
- [ ] A Safari selection of a WordPress post on the live site: headings, paragraphs, images and an embedded YouTube video come through, and no `is-layout-*`/`wp-container-*` class or inline style is saved.
- [ ] Code copied from VS Code is one code block with its indentation; code copied from ChatGPT or Claude has no "Copy code" or language-label line.
- [ ] A screenshot (⌘⇧⌃4) pasted with ⌘V uploads and is inserted at the cursor. A Finder image file copied with ⌘C does the same.
- [ ] A YouTube URL pasted alone on an empty line becomes an embed; pasted into a sentence it stays a link.
- [ ] Copy three blocks inside Quill (a list, an accordion and a table) and paste them into another post: they save exactly as the originals.
- [ ] Paste several paragraphs into a list item: each becomes its own item. Paste a blockquote with a citation, a heading and a nested list into a list item → all of it arrives as items, none dropped. Paste a lone blockquote into a list item → it becomes items too.
- [ ] Paste a heading, a list and a paragraph into an empty paragraph → the first block replaces the empty paragraph and keeps its own attributes (a centred heading stays centred). Paste the same into a paragraph that already has text → the first block joins that paragraph.
- [ ] **Plain-text numbered list.** In TextEdit (Format → Make Plain Text) type `1. one`, `2. two`, `3. three` on three lines, copy, and paste into an empty paragraph → one numbered list that Gutenberg opens as a valid List block. Lines `3. x` / `4. y` → a list that starts at 3; `a.` / `b.` → a lettered list. Paste the same three lines into a code block, a heading, a table cell and a footnote → they stay text, one line each (one line in the footnote), with no list. Into an empty paragraph inside a Group or a quote → the list lands inside it and the Group keeps its layout.
- [ ] **A multi-line paste into a title stays one line.** Copy three lines of plain text and paste them into a tab label, a button, a details summary, an accordion heading, a quote citation and an image caption → each time the lines join with spaces at the caret and the block stays whole. Copy " by " (spaces included) from a web page and paste it between two words in a sentence → both spaces stay. Copy a bulleted list from a web page and paste it with the caret at the start of the first column of a Columns block → the list lands inside that column, and the block keeps both columns and their widths.
- [ ] **A drop from another app follows where it lands.** In TextEdit type two paragraphs, select them, and with the caret in a paragraph of the post drag them onto a tab label → one line in the label, and the Tabs block stays whole. Then click into a tab label and drag the same two paragraphs into the middle of a paragraph → two paragraphs, not one line. Drag them onto a quote citation and an image caption with the caret in the body → one line each. With the caret in the body, drag them into a list item → they become list items; into a table cell → they become lines in the cell; onto an empty line → they replace it. After any of these drops, type `# ` on an empty line in the body → it still becomes a heading.
- [ ] **A paste over a selection stops at the next line.** With `AAA`, `BBB`, a code block holding `**not bold**` below them, drag-select from inside `AAA` to the very start of the code block's line (or ⇧↓ to it) and paste a heading and a list → the code block stays a code block and its stars stay literal. Do the same with a separator between `BBB` and the next line, selected as part of the range, and paste a word → the separator is replaced along with the text, and the line after it is untouched. Repeat with a preserved block's card in place of the separator, and once with Paste as Markdown.
- [ ] **Blocks pasted into a table cell become lines.** Copy a heading, a paragraph and a list from a web page and paste them into a table cell (and a header cell) → one cell with a line per block, no heading or list inside it. Paste a figure with a caption → the caption is its own line, and no image block lands in the cell; an image with alt text becomes that text. Paste a Details block → its summary and body are two lines. Paste a table on its own → it fills the grid from that cell; paste a paragraph and a table together → their text lands as lines in the one cell, with no table nested in it. Save Locally and check the bytes: the cell holds `<br>`, and Gutenberg reads the table as valid.
- [ ] **Paste as Markdown on an empty line inside a container.** Paste Markdown with a heading and a paragraph on an empty line inside a Quote and inside a Group → both land inside the container. On an empty list item → they land after the list. On an empty line after text → the empty line is replaced, not left above the paste. Markdown with raw HTML that leaves `<b>` open (`<div>raw <b>html</div>`) followed by more paragraphs → only the raw block is bold.
- [ ] **Text beside a block stays in the Quote.** On a web page, copy a selection that ends with loose text after a heading (or use the harness's `<p>one</p>tail` in html mode) and paste it into a Quote's paragraph → the text after the block is a paragraph inside the quote; there is no citation and nothing is pushed out below the quote. Paste as Markdown `# H`, a blank line, `<div>raw</div> after`, a blank line and `next` on an empty line in a Quote → a heading and three paragraphs, all inside the quote. Copy a paragraph followed by an image (a `<picture>` on many sites) and paste it → the image still arrives.
- [ ] **A Markdown table fills the grid.** In TextEdit write `| a | b |`, `|---|---|`, `| 1 | 2 |` on three lines, copy, and with the caret in a table's first cell (empty, then again with text) press ⌘⇧V → the rows fill the grid from that cell, as ⌘V of the same table copied from a web page does, with no table nested in the cell.
- [ ] **A multi-line paste into the post title is one line.** Copy three lines from TextEdit and paste them into the title field, at the caret and over a selected word → the lines join with single spaces where the paste landed, and the title stays one line.
- [ ] Copy a passage from another ProseMirror or Tiptap editor (a Confluence page, a Substack draft, GitLab) and paste it → it is cleaned like any outside paste: no inline styles, foreign classes or `data-pm-slice` in the saved HTML. Then copy a passage inside Quill and paste it back → it comes back exactly as saved, and stays exact after a second copy and paste. Quit and relaunch Quill and paste a copy made before the relaunch → it is treated as an outside paste and cleaned, which is expected.
- [ ] Paste a screenshot, switch off the network before the upload finishes so it fails, then paste the same screenshot again with the network on → it uploads this time, rather than staying an inline base64 image. Do the same with an image pasted inside HTML from a web page.
- [ ] Paste an image and wait for the upload to finish, then press ⌘Z once → the whole paste is undone, not just the swap back to the base64 image. Press ⌘⇧Z → the image returns with its uploaded URL, not the base64.

### 7.29 Change bars

On a new local draft, discarded afterwards, unless the step says otherwise. Spec: `docs/superpowers/specs/2026-10-31-change-bars-design.md`.

- [ ] Edit a paragraph and move the mouse → a thin grey bar appears in the right margin beside that paragraph, 8px clear of the text. Delete a paragraph → a short grey dash lies across the bar column in the gap where it was, and next to a bar it stays clearly apart from it. Hover each for a moment → "Changed since the last save" and "Removed since the last save".
- [ ] On a draft whose only block is an image, Save Locally, then select the image and press Backspace → an empty paragraph is left, with a dash above it and no bar. Type in it → a bar and no dash. Undo twice → no marks.
- [ ] Put a Columns block above a Group and Save Locally (on an unsaved draft every block is new), then drag the Columns below the Group with its grip → one bar, beside the Columns, saying "Moved since the last save", and no bar on the Group and no dash. Press ⌃⌘↑ on the Columns → no marks. Press ⌃⌘↓ on a paragraph → its bar says "Moved". Type in it → "Changed", and still no dash. Edit another paragraph first, then move it below the Group → one bar on it, no dash where it was. Undo back to the start → no marks; redo → the same marks again.
- [ ] At the narrowest window with the sidebar and inspector open, the bars stay in the right margin, clear of the text. A wide table, a long code line and a wide or full-width image stay inside the column or scroll within it, and nothing renders past the column into the bars. A 10-column table scrolls sideways inside the column, its right edge fades while there is more to the right, both edges fade partway, and only the left fades at the end. A 2-column table still fills the column's width and has no fade.
- [ ] Click on a bar, and in the margin beside a changed block → the caret lands on that line.
- [ ] Type → the bars fade at once. Pause with the mouse still → they stay hidden. Move the mouse → they fade back in.
- [ ] Save Locally → the bars go. Make an edit and Revert → the bars go. A published post that has just loaded (look only, do not edit) has none.
- [ ] Bars follow their blocks while an image above them finishes loading.
- [ ] Open the insert menu or the find bar, and switch to code view → no bars while they are open.
- [ ] **After a code-view edit.** On a draft with three paragraphs, Save Locally, then in code view delete the first paragraph's block and leave code view → one dash above the first paragraph and no bar. Save Locally, then in code view add a new paragraph block at the top and leave → one bar, on the new paragraph, and none on the others. Save Locally, then in code view edit only the second paragraph's text and leave → one bar, on that paragraph, and none on the others.
- [ ] Light and dark.
- [ ] **Restored unsaved changes** (remote posts only). Send a new local draft to WordPress as a draft, edit two of its paragraphs, switch to another post without saving, switch back → "Unsaved changes restored", and bars sit on exactly those two paragraphs. Delete that draft on WordPress when done.

---

## Non-functional & resilience

- **Offline / flaky network:** Every network action (save, load, upload, search) shows a user-visible error when it fails. No hangs or crashes.
- **Slow network:** While saving, the save button shows a loading state and is disabled. Clicking rapidly does not submit twice.
- **Large media library:** A media grid with 500+ items scrolls smoothly, paginates correctly, and does not consume unbounded memory.
- **File permissions:** Credential and AI settings files are stored with restricted permissions (only the current user can read them).
- **Crash recovery:** Force-quit the app mid-edit → relaunch → local drafts and autosaved edits are recovered.
- **Typing performance:** On a large document, typing remains responsive (content transforms run on a debounce, not on every keystroke).
- **Security:** Pasting or loading HTML with `<script>` tags or `onerror=` attributes does not execute any scripts. AI-generated HTML is inserted as content only.
- **Thumbnail bandwidth:** The media grid loads small thumbnail images (a few KB), not full-resolution originals. Verify with a network proxy on a grid of large images.
- **Taxonomy caching:** On the second app launch with the same site URL, no `/categories` or `/tags` network requests are made (served from a local cache). Changing the site URL triggers a fresh fetch.

---

## Regression matrix — "known gotchas" guards

Each row is a documented gotcha from `CLAUDE.md`. ✅ = automated test, 👁 = manual verify.

| # | Gotcha | Guard |
|---|---|---|
| 1 | Pages omit `categories`/`tags` | ✅ `WPPostDecodingTests.pageOmittingCategoriesAndTagsDefaultsToEmpty` |
| 2 | `WPPost.type` routing posts vs pages | ✅ `WPPostDecodingTests` + 👁 §7.7 |
| 3 | Scheduling uses `date_gmt` not `date` | ✅ `PostPayloadTests.schedulingUsesDateGmtKeyNotDate` + 👁 §7.7 |
| 4 | Media dimensions as floats | ✅ `WPMediaDecodingTests.floatDimensionsDecodeToInt` |
| 5 | `slug` omitted when empty | ✅ `PostPayloadTests.nilSlugOmitsKeyFromJSON` + 👁 §7.7 |
| 6 | Trash `force=false` vs media `force=true` | ✅ `WordPressClientTests` + 👁 §7.10 |
| 7 | Cancellation re-thrown, not wrapped | ✅ `WordPressClientTests.urlErrorCancelledRethrowsAsCancellationError` |
| 8 | `searchLinks` ignores sub-failures | ✅ `WordPressClientTests.searchLinks*` |
| 9 | Web-search response joined across blocks | ✅ `AnthropicClientTests.multipleTextBlocksAreJoinedInOrder` |
| 10 | Generate's reply is JSON, so no web-search preamble can reach the post | ✅ `AIPromptBuilderTests.parseGeneratedReadsTheFields` + `AnthropicClientTests.structuredOutputAcrossPauseTurnParsesLastText` |
| 11 | AI prompt must name HTML elements | ✅ `AIPromptBuilderTests.generatePromptNamesHTMLElementsAndJSONFields` |
| 12 | `toWordPressHTML` transforms (all rows) | ✅ JS editor tests + 👁 §7.3 |
| 12a | Empty blockquote `<cite>` stripped on save | ✅ JS `empty cite is stripped` + 👁 §7.3 |
| 13 | List `<p>` unwrap only single-child | ✅ JS `multi-child <li> is left untouched` |
| 14 | Table thead promotion / figure wrap | ✅ JS table tests |
| 15 | Style-guide regeneration rules | 👁 §7.11 |
| 16 | Curly quotes in Swift strings | ✅ `DraftStoreTests.unicodeAndEmojiRoundTrip` + JS `unicode and emoji in text are preserved` + 👁 §7.3 |
| 17 | Autosave restore toast not spurious | 👁 §7.9 |
| 18 | Conflict baseline refresh (no false positive) | 👁 §7.8 |
| 19 | Selection-anchored link popover + sizing | 👁 §7.5 |
| 20 | `AIResultPanel` child-window / shadow / button style | 👁 §7.11 |
| 21 | AI insert at block boundaries (no empty `<p>`) | 👁 §7.11 |
| 22 | Media grid `Color.clear` layout | 👁 §7.2 |
| 23 | Context-menu AutoFill leakage | 👁 §7.14 |
| 24 | Sidebar toggle hides panel and keeps button visible | 👁 §7.2 |
| 24 | macOS 26 spell-check KVC crash | 👁 §7.15 |
| 25 | Ephemeral session (no keychain prompts) | 👁 §7.1 |
| 26 | Sidebar not `List`; layout not `NavigationSplitView` | 👁 §7.2 |
| 27 | `JSONFileStore` writes chmod 600 + atomic | ✅ `JSONFileStoreTests.savedFileHasChmod600` |
| 28 | `AppSupportDirectory` override isolation | ✅ `CredentialsStoreTests.appSupportOverrideKeepsFilesInTempDir` |
| 29 | AI selection ops via right-click, gated on `hasTextSelection` | 👁 §7.11 + 👁 §7.14 |
| 30 | Accepted AI result is Gutenberg-transformed | 👁 §7.11 |
| 31 | `appState.posts` list has empty content (`_fields` filter) | ✅ `WordPressClientTests.fetchAllPostsRequestIncludesFieldsFilter` + `fetchPostRequestOmitsFieldsFilter` + `WPPostDecodingTests.missingContentAndExcerptDefaultToEmpty` |
| 32 | `thumbnailURL` used in grids, not full-res `sourceURL` | ✅ `WPMediaDecodingTests.thumbnailURL*` + 👁 §7.2 |
| 33 | External link navigation restricted to http/https/mailto | ✅ `EditorCoordinatorTests` (all 7) + 👁 §7.5 |
| 34 | `uploadMedia` streams from file, no RAM buffering | ✅ `WordPressClientTests.uploadMediaStreamsFromFileNotHttpBody` + 👁 §7.4 |
| 35 | Code view entity escaping (< & > " in text/attrs) | ✅ `formatHTML — entity escaping` (5 JS tests) + 👁 §7.6 |
| 36 | Block comments preserved by `formatHTML` (nodeType 8) | ✅ `formatHTML — HTML comments` (5 JS tests) + 👁 §7.6 |
| 37 | Stats freeze in code view; refresh on exit | ✅ `countStats` (8 JS tests) + 👁 §7.16 |
| 38 | Find & replace decorations don't re-fire `update` | ✅ `findMatches` (7 JS tests) + 👁 §7.18 |
| 39 | Embed figure passes through, not treated as image | ✅ JS embed tests + 👁 §7.19 |
| 40 | Footnote markers renumbered by `toWordPressHTML` | ✅ JS footnote tests + 👁 §7.20 |
| 41 | Footnotes list excluded from `wp-block-list` | ✅ JS `footnotes list does not get wp-block-list` |
| 42 | `FootnotesList`/`FootnoteItem`/`FootnoteMarker` parse priority | 👁 §7.20 (load existing post with footnotes) |
| 43 | `FootnoteSync` deletes list entry when marker removed | 👁 §7.20 |
| 44 | Footnote backref: `sup` gets `id="ref-fn-…"`, list item gets `<a class="footnote-backref">` | ✅ `toWordPressHTML — footnote backrefs` (3 JS tests) + 👁 §7.20 |
| 45 | Non-image media shows file icon in sidebar cell and "Preview unavailable" in detail view; alt text hidden | 👁 §7.2 |
| 46 | Evaluate's Apply refuses an `original` that is missing or appears twice | ✅ `test-editor-evaluate.js` `'returns missing …'` + `'returns ambiguous …'` |
| 47 | Classic (pre-Gutenberg) content gets wpautop treatment | ✅ `WPPostDecodingTests.classicContent*` (10 tests) |
| 48 | HTML entities in post/media titles decoded for display | ✅ `WPPostDecodingTests.decodes*` + `.noEntitiesPassthrough` (5 tests) |
| 47 | Style guide paragraph in the review prompt only when a guide exists | ✅ `EvaluationPromptsTests.reviewSystemHasDateAndGuide` + `.reviewSystemOmitsGuideParagraphWithoutGuide` |
| 48 | Evaluate's post text decodes entities to the editor's characters | ✅ `EvaluationPromptsTests.postTextJoinsInlineElementsWithoutPhantomSpaces` + `.postTextMatchesEditorText` |
| 49 | Empty state flash before first load (`hasLoadedList`/`hasLoadedMedia`) | ✅ `AppStateLoadingTests` (2 tests) + 👁 §7.1 |
| 49 | Evaluation task cancelled on post switch — stale result cannot appear for new post | 👁 §7.11 (switch posts mid-evaluation) |
| 50 | Confirmation sheets (Revert / Conflict / Replace / Truncation) have ⌘↩ on primary action | 👁 §7.8 + §7.9 + §7.11 |
| 51 | HR → `wp-block-separator has-alpha-channel-opacity` | ✅ JS `hr gains wp-block-separator class` + `hr class is idempotent` |
| 52 | Tiptap table artifacts stripped (style, colgroup, default colspan/rowspan, p-in-cell) | ✅ JS table cleanup tests (3 tests) |
| 53 | AI Make Longer/Shorter uses list/table-specific prompts when context detected | ✅ `SelectionPromptsTests.listAndTableKeepContainerInstruction` + 👁 §7.11 |
| 54 | AI selection detection uses ProseMirror state (handles reversed/table selections) | 👁 §7.11 (select in table, right-click) |
| 55 | AI result panel clamps to webview bounds, fallback for invalid rects | 👁 §7.11 |
| 56 | Footnote content restricted to inline-only (no images, block elements, keyboard shortcuts) | 👁 §7.20 |
| 57 | Image drops rejected in footnotes with an info toast | 👁 §7.20 |
| 58 | Paste in footnotes strips block elements to inline text | 👁 §7.20 |
| 59 | Update checker version comparison handles all semver cases, and strips the tag's `v` prefix first | ✅ `UpdateCheckerTests` (12 tests) |
| 60 | Draft save failure shows the editor banner | 👁 §7.7 |
| 61 | `syncContentToSwift` fires after AI-generated content set | 👁 §7.11 (generate post, verify autosave captures content) |
| 62 | Backspace/Delete passthrough inside footnotes (`_fnPassthrough`) | 👁 §7.20 (delete chars in footnote entry) |
| 63 | Image caption Enter exits to paragraph below (imageCaptionExit plugin) | 👁 §7.4 (Enter in caption) |
| 64 | Blockquote Enter: splits paragraphs inside, lifts empty paragraph out | 👁 §7.3 (Enter behavior in blockquote) |
| 65 | Cite toggle button adds/removes cite node in blockquote | 👁 §7.3 (cite toggle) |
| 66 | Footnote back-arrow is `contentEditable: false` (not selectable/editable) | 👁 §7.20 (↩ not part of editable text) |
| 67 | Excerpt field does not adopt auto-generated `rendered` excerpt from WordPress | ✅ `WPPostDecodingTests.excerptText*` (4 tests) |
| 68 | `stripHTML` phantom space before punctuation after inline tags | ✅ `EvaluationPromptsTests.postTextJoinsInlineElementsWithoutPhantomSpaces` + `.postTextKeepsTheAuthorsOwnSpaceBeforePunctuation` |
| 69 | Anchor matching tolerates whitespace differences around punctuation | ✅ `findMatchesLoose` (7 JS tests) + `fuzzyAnchorRegex` (3 JS tests) |
| 70 | Footnote Enter inserts soft break (not swallowed) | ✅ `test-editor-keyboard.js` footnote Enter test + 👁 §7.20 |
| 71 | Blockquote Enter with selection deletes selection before split | ✅ `test-editor-keyboard.js` blockquote selection test + 👁 §7.3 |
| 72 | Image toolbar scroll handler cleaned up before reattaching | 👁 §7.4 (select multiple images in sequence) |
| 73 | Image toolbar clamped below main toolbar-wrap | 👁 §7.4 (scroll image near top of viewport) |
| 74 | Cmd+click opens links (scheme-restricted via `isAllowedExternalURL`) | ✅ `EditorCoordinatorTests` + 👁 §7.5 |
| 75 | `WordPressClient` query params escape literal `+` to `%2B` | ✅ `WordPressClientTests.searchQueryPlusCharacterIsPercentEscaped` |
| 76 | AI-generated `<cite>` wrapper stripped but inner citation text kept, even across a nested inline tag | ✅ `AIPromptBuilderTests.parseGeneratedStripsCiteTagsAndNormalizesTables` |
| 77 | `AnthropicClient` transport errors wrapped as `AnthropicError.networkError` with friendly offline message | ✅ `AnthropicClientTests.networkFailureWrapsAsAnthropicNetworkError` + `.networkErrorShowsFriendlyMessageWhenUnderlyingDescriptionMentionsOffline` + `.networkErrorPassesThroughUnrecognizedMessage` |
| 78 | `AnthropicClient` decodes responses with `stop_reason` omitted (Optional) | ✅ `AnthropicClientTests.missingStopReasonFieldDoesNotThrowAndIsNotTruncated` |
| 79 | MIME type lookups consolidated into `MimeType.forFile`/`forExtension` (no per-call-site drift) | ✅ `MimeTypeTests` (12 tests) |
| 80 | `SidebarView.loadAllSections`/`UpdateChecker.check` don't rerun on sidebar remount when credentials unchanged | 👁 §7.2 (toggle sidebar visibility, confirm no refetch) |
| 81 | `PostEditorView` refuses to save when the full-post load failed (`contentLoadFailed`) | 👁 §7.7 (simulate load failure, attempt save) |
| 82 | Taxonomy creation retry doesn't resubmit already-created pending names | 👁 §7.7 (create post with 2+ new tags, force one to fail, retry save) |
| 83 | `AIResultPanel` event monitor not double-registered across repeated `show()` calls | 👁 §7.11 (trigger AI op twice via right-click without dismissing) |
| 84 | Toast dismiss timer restarts on every `presentToast()` call via a bumped `toastToken`, even when two consecutive toasts share identical text (keying `.task(id:)` on the message string alone couldn't detect that case) | 👁 §7.9 (trigger two consecutive same-text toasts — e.g. save twice with no changes — and confirm the second shows for a full 2s. Note: a multi-image drop now raises one summary toast, so it no longer exercises this) |
| 85 | `PostEditorView.loadItem()` bails out of its catch block on a stale/cancelled load instead of writing `contentLoadFailed`/`bannerError` for whichever post is now displayed | 👁 §7.7 (switch away from a post before its full-content fetch fails) |
| 86 | `bannerError` is reset at the start of every `loadItem()` call so a stale error banner from a previous failed load doesn't persist over a subsequently-opened post or draft | 👁 §7.7 (fail a post load, then open a different post/draft that loads fine) |
| 87 | `UpdateChecker.check()` throws on transport/decode failure so `hasCheckedForUpdate` only latches on success, matching `lastLoadedCredentials`'s retry-on-failure semantics | 👁 §7.21 (simulate a network failure on first check, confirm a later remount retries) |
| 88 | `APIError`/`AnthropicError` share one `NetworkFailure.isConnectivity` check instead of two independently-maintained copies | ✅ `NetworkFailureTests` + `AnthropicClientTests.networkErrorPassesThroughUnrecognizedMessage` |
| 89 | Existing galleries loaded from a post survive as an atomic `galleryBlock` node (not the `_rawHTML` verbatim safety net) — an unrelated visual edit elsewhere no longer silently drops the gallery on save | ✅ `WPPostDecodingTests.blockGalleryContentSurvivesEditorHTML` + JS `toWordPressHTML — gallery` (16 tests) + `galleryBlock` load/round-trip tests (13 tests) + 👁 §7.4 |
| 90 | `galleryBlock.parseHTML` never returns `false`/degrades to standalone images for a gallery it can partially handle (e.g. captions) — only for zero-image-figure input | ✅ `galleryBlock` — verbatim re-render tests (2 tests, caption preserved via `sourceHTML`) |
| 91 | `toWordPressHTML`'s upfront strip of pre-existing `wp:embed`/`wp:gallery`/`wp:image` comments uses a non-greedy attrs match (`[\s\S]*?-->`) so it can't span past the first comment's close and delete image figures between two adjacent comments with no newline separator (a loaded gallery's `sourceHTML` has no such guarantee, unlike this function's own freshly-wrapped output), and stays immune to a stray `\r` before a comment's own `-->` (JS `.` excludes all line terminators, not just `\n`, so a `.*?` group — unlike `[\s\S]*?` — would fail to match at all in that case) | ✅ `toWordPressHTML — gallery.'stripping pre-existing wp:image comments does not consume the images between them'` + `.'stripping a pre-existing wp:gallery comment works even with a CR before its closing -->'` |
| 92 | Tiptap's default gap-cursor widget (black horizontal bar) is restyled via CSS to the app's blue vertical caret wherever the caret sits next to an atomic `galleryBlock`/`embedBlock` node — fixed at the CSS layer, not by inserting/stripping a synthetic trailing paragraph in the doc model | ✅ `gap-cursor styling` (1 test) + `window.insertGallery bridge function.'inserting at the end of the doc does not synthesize a trailing paragraph'` + 👁 §7.4 |
| 93 | Gallery `linkTo: 'media'` links to the image's `fullUrl` (true full-resolution original), not its display-size `url` — a non-full Size selection no longer silently links thumbnails to themselves instead of the original file | ✅ `galleryBlock — insert and render.'linkTo media links to fullUrl (true original), not the display-size url'` + `.'linkTo media falls back to url when fullUrl is absent'` + 👁 §7.4 |
| 94 | `WPMedia.sizedURL(for:)` falls back to `sourceURL` when the matched size entry's `source_url` decoded to an empty string (not just when the entry is absent) — matches the existing `thumbnailURL` guard for the same WordPress API quirk | ✅ `WPMediaDecodingTests.sizedURLFallsBackToSourceURLWhenMatchedSizeHasBlankURL` |
| 95 | `GallerySheet`'s Upload button adds the newly-uploaded image directly to the gallery's `selected` list, not just the media grid — matches the evident purpose of an inline upload button inside a gallery-building flow | 👁 §7.4 (click Upload, confirm the new image is already checkmarked/listed in Selected without an extra click) |
| 96 | Single (non-gallery) image's "Link to Full Image" toggle: `ResizableImage.linkTo`/`linkHref` attrs parse from a pre-existing `<a>` wrapper on load (figure-wrapped **and** bare `img[src]`/classic-content markup), require a non-empty `href` to count as linked, round-trip through `toWordPressHTML` on save, and coexist with alignment/custom class/`mediaId` | ✅ `test-editor-keyboard.js` `image link-to-full-size` (7 tests) + 👁 §7.4 |
| 97 | Image toolbar's "Link to Full Image" button is always available (not hidden for images with no `mediaId` or whose media sizes lack a `"full"` entry) — toggling on falls back to the image's current `src` when no media-library size data is known, so an already-linked externally-sourced image is never stuck with an unreachable toggle; toggling off also clears the stale `linkHref` | 👁 §7.4 (select a drag-dropped/external image with no media ID, confirm the Link to Full Image button is visible and toggles correctly) |
| 98 | `EditorCoordinator.mediaSizesDict(for:)` synthesizes a `"full"` size entry from `media.sourceURL` when WordPress's `media_details.sizes` omits one (a common API shape) — mirrors the existing `WPMedia.sizedURL(for:)` fallback for the same quirk, so the Full-size preset button and Link to Full Image toggle aren't silently disabled for images that have other sizes but no explicit `"full"` entry | ✅ `EditorCoordinatorTests.mediaSizesDictAddsFullFallbackWhenSizesOmitsIt` + `.mediaSizesDictPreservesExistingFullEntry` + `.mediaSizesDictFallsBackToSourceURLWhenNoSizesAtAll` + `.mediaSizesDictReturnsNilWhenSourceURLIsEmpty` |
| 99 | Unmodeled Gutenberg blocks (Accordion, Columns, Group, etc.) no longer get silently flattened/merged when a post is loaded or code view is exited — a `gutenbergPassthrough` atomic node captures the element's `outerHTML` verbatim and survives unrelated edits elsewhere in the doc, instead of ProseMirror's default "no rule matched, recurse into children" behavior destroying the wrapper structure | ✅ `test-editor-passthrough.js` class-only + comment-wrapped suites (6 tests) + `parsePassthroughBlock` (5 JS tests) + 👁 §7.3 |
| 100 | `gutenbergPassthrough`'s catch-all parse rule (`[class*="wp-block-"]:not(figure)`, priority 1) never claims an element another node already owns — headings, lists, footnote lists, quotes, code blocks and separators keep winning despite their `wp-block-*` class, and `figure.wp-block-table` (which has no dedicated parse rule of its own and relies on transparent pass-through to the bare `<table>`) still reaches the table node via the figure rule's `QUILL_MODELED_FIGURE_CLASSES` exemption | ✅ `test-editor-passthrough.js` `'does not steal elements other rules already claim'` (11 tests) + `'modeled figures still go to their own nodes'` (4 tests) |
| 101 | `toWordPressHTML`'s unconditional whole-tree passes (comment-strip regex, plus heading/cite/figure/list/table/footnote normalization) can't distinguish Quill's own content from a `gutenbergPassthrough` subtree's nested content — passthrough elements are stashed out via placeholder divs *before any pass runs* and spliced back in verbatim only after every pass has completed, so a `wp:group` wrapping a real `wp:image` keeps its nested comment, and a nested `<h3>`/`<cite>`/`<figcaption>` is never mutated by the heading-class/empty-cite/empty-figcaption passes. Splicing back too early (right after the comment-strip alone) was an initial-implementation regression caught in code review — only the comment regex was shielded, not the other passes | ✅ `toWordPressHTML — passthrough blocks` (8 JS tests, incl. nested `wp:image`/`wp:gallery` regressions and the byte-for-byte heading/cite/figcaption guard) + `test-editor-passthrough.js` `'nested media blocks survive save'` (2 tests) |
| 102 | `RenderedString.editorHTML`'s classic-vs-block content heuristic checks for a `wp-block-` class substring, not just `<!-- wp:` comments and `<p>` tags — without it, a post consisting entirely of class-only Gutenberg block markup (`gutenbergPassthrough`'s target case: no comment, no paragraph) was misclassified as classic content and corrupted by `wpautop()` before the JS-side parser ever saw it, defeating the passthrough feature's byte-for-byte round-trip on the very next load | ✅ `WPPostDecodingTests.classOnlyGutenbergBlockContentUnchanged` |
| 103 | `formatHTML`'s `BLOCK` set gained `div` so `gutenbergPassthrough`'s nested divs indent correctly in code view, but this also reformats the pre-existing `EmbedBlock` wrapper div (whose only child is a text node with literal `'\n'+url+'\n'`) — without trimming, the URL and closing `</div>` land on unindented lines below the opening tag. Fixed by trimming a block tag's text content when it has no element children at all | ✅ `formatHTML — nested block elements.'a div with only raw-newline text content...'` |
| 104 | The greedy-comment-strip regression class (row 91) re-exercised **with captions present**: a `<figcaption>` puts another element between two adjacent `wp:image` comments inside a loaded gallery's verbatim `sourceHTML`, which every debounced save re-runs `toWordPressHTML` over. A caption must not be hoisted onto the gallery wrapper, attached to the wrong image, duplicated, or consumed along with its image figure by an unrelated edit elsewhere in the doc | ✅ `galleryBlock — captions survive load → edit → save` (2 tests) + `toWordPressHTML — gallery.'a gallery caption stays the last child of its own nested image figure'` + `.'each gallery caption is wrapped inside its own wp:image comment pair'` + `.'wrapping a captioned gallery is idempotent'` + 👁 §7.4 |
| 105 | Per-image gallery alt text and captions come straight from `TextField`s in `GallerySheet`, so both are serialized as data, never markup: the caption is written with `textContent` (never `innerHTML`) and the alt attribute value can't be broken out of by embedded quotes or tags. Alts also stay bound to their own image in payload order, and an omitted alt still emits `alt=""` rather than dropping the attribute (an accessibility regression, not a cosmetic diff) | ✅ `galleryBlock — per-image captions.'caption text containing markup is escaped, not injected'` + `.'alt text containing quotes and markup is escaped, not injected'` + `.'each per-image alt lands on its own img, in order'` + `.'an omitted alt still emits an empty alt attribute'` + 👁 §7.4 |
| 106 | `WPMedia.captionText` reads `caption.raw` only (via `RenderedString.excerptText`) and returns `""` for a rendered-only payload — the gallery sheet's Caption field prefills with plain text or nothing, never with the `<p>`-wrapped `rendered` HTML WordPress returns outside `context=edit` | ✅ `WPMediaDecodingTests.captionDecodesPlainTextFromRaw` + `.captionRawHasHTMLStrippedAndEntitiesDecoded` + `.captionWithOnlyRenderedYieldsEmptyText` + `.missingCaptionIsNilAndTextIsEmpty` + 👁 §7.4 |
| 107 | `GallerySheet.toggle(_:)` removes the image's id from `expandedIDs` when deselecting, so expanded state can't leak: re-selecting the same image previously brought its row back already expanded — and therefore already `moveDisabled`, silently unable to be drag-reordered. An expanded row is `moveDisabled(true)` because a `List` row's drag gesture otherwise steals mouse-down from the inline `TextField`s; hovering the drag grip collapses the row to restore dragging. No SwiftUI test harness exists for any of this | 👁 §7.4 (expand a row, deselect it in the grid, re-select it → collapsed and draggable; and: expand a row, confirm dragging is disabled, hover the grip, confirm it collapses and drags) |
| 108 | `gutenbergPassthrough` gained a second, figure-only parse rule (`figure[class*="wp-block-"]`, priority 1). The original catch-all excluded every `<figure>` on the assumption Quill modeled them all — it models four. Every other `wp-block-*` figure was destroyed on save: `figure.wp-block-audio` collapsed to a bare `<p>` holding only its caption text, `figure.wp-block-video` to an empty `<p>`, `figure.wp-block-pullquote` was silently rewritten as `blockquote.wp-block-quote`, and WordPress 7.1's `figure.wp-block-playlist` lost its wrapper, block comments and `<figcaption>`. All four are now preserved byte-for-byte as passthrough cards, keep their position among modeled blocks, and are stable across repeated load/save cycles | ✅ `test-editor-passthrough.js` `'figure-rooted blocks Quill does not model'` (5 tests) + `'figure blocks and the rest of the document'` (4 tests) + 👁 §7.3 |
| 109 | `isModeledFigure(el)`/`QUILL_MODELED_FIGURE_CLASSES` is the sole exemption list for the figure rule, and the two sides use different matching: the parse selector is substring-based (`[class*="wp-block-"]`) while the exemption is exact `classList` membership. A third-party `wp-block-image-slider` or `wp-block-tableau` must therefore reach passthrough rather than be handed to the image/table rule, and the set itself is drift-guarded — adding a class without also giving that figure a real parse rule sends the block to the generic parser, removing one freezes a working block into a static card | ✅ `isModeledFigure` (8 JS tests) |
| 110 | WordPress 7.1's "Mark as decorative" image toggle writes `role="none"` on the `<img>`; the `imgRole` attr parses it and round-trips it through `toWordPressHTML` under both the `figure.wp-block-image` rule and the bare `img[src]` classic-markup fallback, stays on the `<img>` rather than the `<a>` when the image also links to full size, emits nothing when the source had no role, and treats `role=""` as absent | ✅ `test-editor-keyboard.js` `'image marked as decorative (WP 7.1)'` (7 tests) + 👁 §7.4 |
| 111 | WordPress 7.1 accepts HEIC over the REST API but cannot generate sub-sizes for it, so the attachment lands with no dimensions and no sizes. `ImageConversion.prepareForUpload` converts HEIC/HEIF to JPEG locally first (quality 0.9), preserving EXIF orientation and pixel dimensions, writing to a per-upload UUID temp directory that `cleanup()` removes whole; JPEG/PNG/PDF pass through untouched, a file ImageIO cannot decode falls back to the original rather than blocking the upload, and two same-named files converted in one drop don't collide | ✅ `ImageConversionTests` (17 tests) + 👁 §7.4 |
| 112 | `ImageConversion.prepareForUpload` is a synchronous decode + re-encode, so the two MainActor-isolated callers (`PostEditorView.handleDroppedImages`, `MediaSidebarSection.uploadFromDisk`) run it inside `await Task.detached(priority: .userInitiated) { … }.value` rather than inline — calling it directly froze the UI for the length of the conversion. `uploadPickedImage` was already off the main thread | 👁 §7.4 (drop a large HEIC photo, confirm the editor stays responsive and does not beachball while it converts) |
| 114 | `window.insertImage` leaves the cursor in an empty paragraph *after* the new figure instead of inside its empty `<figcaption>` — typing straight after an insert used to silently write caption text. The caption is untouched and still clickable, so captioning is opt-in; consecutive inserts reuse the previous trailing paragraph rather than stacking blank ones; and the insert stays scoped to its container (list item, blockquote, table cell) or is refused outright (footnotes). Intended consequence: saved content gains an empty `<p></p>` after the image block. All three insert paths (toolbar, post-upload, Finder drop) share the function | ✅ `test-editor-keyboard.js` `'window.insertImage cursor placement'` (14 tests) + 👁 §7.4 |
| 115 | A Finder drop shows an `UploadStatusPill` before HEIC conversion even starts, and a multi-file drop ends in **one** summary toast rather than one toast per file — per-file toasts overwrote each other so a 3-image drop effectively reported nothing. The message builders are pure statics so the wording (singular vs plural, the "Converted to JPEG" note, partial-failure counts) is pinned by tests even though the pill itself is untestable SwiftUI state | ✅ `PostEditorHelpersTests` "Dropped-image upload feedback" (10 tests) + 👁 §7.4 |
| 116 | `UploadStatusPill` and the toast share one bottom slot, so overlapping Finder drops raced on `uploadStatus`: a second batch dropped mid-upload cleared the pill early and let a toast and the pill render on top of each other. `PostEditorView` holds a `@State private var dropTask: Task<Void, Never>?` and the `onImageFilesDropped` callback chains each batch onto the previous one (`await previous?.value`), so drop batches never interleave. Any future code that writes `uploadStatus` must go through the same queue. Pure SwiftUI view plumbing with no extractable helper — manual only | 👁 §7.4 (drop a batch, drop a second batch while the pill is still counting, confirm pill and toast never overlap) |
| 113 | Standalone (non-gallery) images saved without `<!-- wp:image -->` comments, so WordPress parsed them as classic HTML rather than core/image blocks and offered no image controls; `data-media-id`, an editor-internal attribute, also shipped in post content. `toWordPressHTML` now wraps every standalone `figure.wp-block-image` in a `wp:image` pair with the attributes it can derive, skips gallery-nested figures so the gallery pass keeps owning those, and removes `data-media-id` once the `wp-image-{id}` class is emitted | ✅ `test-editor.js` `'standalone image block comments'` (9 tests) |
| 117 | ProseMirror renders a `style` attribute by assigning `element.style.cssText`, which parses the declaration into the CSSOM and writes it back normalized — `color:#cf2e2e` became `color:rgb(207, 46, 46)` in both engines, and WebKit also moved the attribute to the end of the tag. Gutenberg compares the stored `style` against what `save()` regenerates from the comment attributes, so every coloured paragraph, heading, list and button was invalidated on the first edit. A style WordPress wrote now rides as `data-quill-style` and `toWordPressHTML` rebuilds the element's attribute list to rename it back, keeping both the value and its position verbatim | ✅ `test-editor-block-settings.js` `'inline styles and delimiter attributes are written the way core writes them'` + `settings-paragraph-color.html`, `settings-list.html` + 👁 `--check-fixtures` |
| 118 | Delimiter attributes went out through `JSON.stringify` at five save sites instead of core's `serializeAttributes`, so `--` (invalid inside an HTML comment), `<`, `>`, `&` and `\` were left unescaped. Carried keys were also spread rather than overlaid, which moved every key the node recomputes to the end of the comment and diffed every post | ✅ same describe block + `settings-embed.html` |
| 119 | A node that renders a child element from a fixed template discarded everything core wrote on that child: a button's `<a>` lost its colour classes and border radius, an image's `<a>` lost `target`/`rel`/`class` and had its `linkDestination` rewritten from `custom` to `media`, and an accordion heading lost its colour classes. `RAW_CHILD_ATTRS` snapshots those children by tag and `replayClassList` replays every class the node cannot write itself, in the source's own order | ✅ `test-editor-block-settings.js` `"attributes on a node's child elements survive"` + `settings-button-color.html`, `settings-accordion-color.html`, `settings-image.html`, `settings-image-custom-link.html` |
| 120 | A quote's non-paragraph inner blocks lost their delimiters — a heading or list inside a `core/quote` came back as bare markup, which fails core's validation. `blockquote`'s descriptor is now `shape: 'container'` and recurses like any other, skipping `<cite>` | ✅ `test-editor-block-settings.js` `'a quote holds inner blocks, not bare markup'` + `settings-quote-inner.html` |
| 121 | A table's `has-fixed-layout` class was dropped, because the parse rule matches the `<figure>` and never saw the `<table>`'s own class. Gutenberg then accepted the block through a *deprecation* whose default is `false` and silently migrated the setting off, so every WordPress-made table lost fixed layout after any Quill edit with no error anywhere. The `hasFixedLayout` attribute now reads the class first and the comment second, and a Quill-inserted table gets the class so it matches the current `save()` | ✅ `test-editor-block-settings.js` `'a table carries its own fixed-layout setting'` + `settings-table-fixed.html` |
| 122 | `<img>` and `<hr>` were written bare where core self-closes them, so every edited post diffed on every image and separator in WordPress revision history. The void-element pass steps over quoted attribute values (`(?:"[^"]*"|'[^']*'|[^>"'])*`) — a naive `<img[^>]*>` ends the match at the `>` inside an `alt="a <b> tag"`, because HTML escaped `&` and `"` in an attribute value but not `<` or `>`. WebKit on macOS 27 (and jsdom 31) now escape `<` and `>` too, so the quoted-value step is a guard rather than a live path | ✅ `test-editor-block-settings.js` `'void elements are written the way core writes them'` + the gallery suite's hostile alt strings |
| 123 | `blockSourceSlices` had no byte offsets, so it walked a cursor and resynced on `'<!-- /wp:'` — which for a self-closing block is the *next* block's close comment. One non-canonical block cost byte-exactness for every block after it. `topLevelBlockRanges` now scans WordPress's own delimiter pattern with a nesting depth counter and returns real offsets, falling back to the reconstruction walk only when the delimiters do not nest. Since 2026-09-26 the offsets come from `parseBlocks` itself and `topLevelBlockRanges` is gone | ✅ `test-block-serializer.js` `'blockSourceSlices'` (incl. the non-canonical, nested and unclosed cases) |
| 124 | Two preservation mechanisms with different fidelity: top-level unmodeled blocks were routed to the class-based `gutenbergPassthrough` card whenever their markup carried a `wp-block-*` class, and that card is not byte-exact — Tiptap's `elementFromString` strips inter-element whitespace before any parse rule runs, so Group, Cover and Media & Text lost the newlines between their inner blocks on every edit. A `wp:html` block holding one `wp-block-*` classed element also lost its identity entirely. `blockNeedsWrapping` is now `!!blockName && !modelsBlockName(blockName)` (plus the no-markup guard), so every unmodeled top-level block takes the exact-slice path and the class rule is left to hold nested blocks only | ✅ `test-block-serializer.js` `'blockNeedsWrapping'` + `'wrapUnsupportedBlocks'` + `settings-group.html`, `settings-media-text.html`, `settings-spacer.html` + 👁 `--check-fixtures` |
| 125 | The data-loss tripwire compared *sets of names* over top-level blocks only, so a post with two `wp:html` blocks stayed silent when one went missing (the survivor accounted for the name) and never looked inside a modeled container at all. It now counts every block name at every depth on both sides and reports any name the document holds fewer of, and it runs after a code-view edit as well as a load | ✅ `test-editor-preservation.js` `'the alarm reports only genuine loss'` + `test-block-serializer.js` `'countBlockNames and unrepresentedBlockNames'` |
| 126 | `EditorCoordinator.setContent` deduped on the HTML alone, so a footnote-only difference — an autosave restore, or two drafts sharing a body — never reached JS. `EditorPushState` holds both halves and each message handler records its own | ✅ `EditorPushDecisionTests` (4 tests) |
| 127 | The Link mark modelled only `href`/`target`/`rel`, so core's `title` and its own `data-*` on an anchor were dropped on the first edit | ✅ `test-editor-inline-formats.js` `'a link keeps the attributes the mark does not model'` |
| 128 | Every heading emitted `{"level":2}`, which core omits because 2 is the default — harmless to Gutenberg, noise in every post's diff. An h2 Quill authored now writes no level, while an h2 whose comment explicitly carried one keeps it | ✅ `test-block-serializer.js` `'block descriptors'` + `test-editor-block-settings.js` `'a heading omits the level core treats as the default'` |
| 129 | A classic (undelimited) post is **converted** to blocks on the first edit. A wrapper element the conversion has no block for — `<div class="custom-box">` — used to be dropped with its class, silently, because freeform content is not a block. `wrapUnsupportedBlocks` now keeps an element with attributes (or a tag that carries meaning, like `iframe`) as a `wp:html` block, the way Gutenberg's Convert to Blocks does; a bare `<div>` is still unwrapped and its prose becomes paragraph blocks | ✅ `test-editor-preservation.js` `'styled HTML outside any block becomes a Custom HTML block'` (4 tests) + `test-block-serializer.js` `wrapUnsupportedBlocks` + 👁 §7.3 |
| 130 | The raw-attribute carrier replayed **every** attribute of a loaded element onto the live contenteditable, `on*` handlers from post content included, which then ran inside the privileged web view. `isCarryableAttr` now filters at all three snapshot points | ✅ `test-editor-preservation.js` `'an attribute that could run script is not carried'` (7 tests) |
| 131 | The placeholder left where a preserved block sat was the fixed string `QUILLUNSUPPORTED<n>QUILLEND`; an author could type it into a post and the first-occurrence replace then moved the preserved bytes to that text — silently, because the block count never changed. It is a per-save random nonce now, substituted with one global pass | ✅ `test-editor-preservation.js` `'preserved block bytes cannot be relocated by post text'` |
| 132 | The trailing-paragraph strip removed the last child whenever it was an empty `<p>`, which also deleted an empty `core/paragraph` an author wrote at the end of a post. Scoped to the shapes `TRAILING_PARAGRAPH_AFTER` actually follows | ✅ `test-editor.js` `'trailing paragraph'` (5 tests) |
| 133 | The leading-whitespace strip on top-level paragraphs used `/^\s+/`, which in JavaScript also matches U+00A0, so deliberate `&nbsp;` indentation was deleted. Now `/^[\n\r\t ]+/` | 👁 §7.3 — **no automated guard**; an `&nbsp;` test would be worth adding |
| 134 | A passthrough card's markup was shielded from the comment-strip regex but not from the style-compaction and void-element passes, so `style="color: red"` became `style="color:red"` and `<img src="x">` became `<img src="x"/>`. Its content is stashed behind the nonce now, like an unsupported wrapper | ✅ `test-editor.js` `'inner image markup survives exactly as authored'` |
| 135 | `normalizeAITables`'s `table\b` matched the `table` in `<table-of-contents style="…">` and rewrote it into `<table class="has-fixed-layout"-of-contents>`. The match now ends at `(?![-\w])` | ✅ `AIPromptBuilderTests` `cleanOperationResult` & `normalizeAITables` (13 tests) |
| 136 | The block-risk guard was on `save(status:)` and `performAutosave` only, so switching posts, closing the editor, or ⌘S on a local draft still wrote the squashed content. `flushToDB` and `saveLocalOnly` check `alarmBlocksSaving` too | 👁 §7.22 — `alarmBlocksSaving` is view state with no test harness; the banner stages it reads *are* unit-tested |
| 137 | Editing only a footnote *body* changes no content HTML, so the post never read dirty: no dot, no autosave, and the post-switch flush was skipped, losing the edit. `isDirty` compares the footnotes as well | ✅ `DraftStoreTests.footnotesSurviveAnEditThatOnlyChangesTheContent`, `AutosaveStoreTests.replacingAnAutosaveKeepsTitleContentAndFootnotesInStep` + 👁 §7.20 |
| 138 | The banner blocked saving even on an untouched post, which saves `_rawHTML` back byte-for-byte and cannot lose anything — the user had to click through a content-deletion warning for a lossless save. `alarmBlocksSaving` adds `htmlContent != cleanContent` | 👁 §7.22 — same view-state limit |
| 139 | Repairing a post in code view left saving blocked until it was reopened, because the editor only reported a non-empty at-risk list. It reports on every load and code-view edit now, empty included, and `nextAlarm` clears or preserves the stage | ✅ `BlockRiskAlarmTests.anEmptyReportClearsTheAlarm` + 3 more, `test-editor-preservation.js` `'a code-view edit that loses a block is reported'` + 👁 §7.22 |
| 140 | `--check-fixtures` with no path silently launched the GUI instead of running the fixture check | ✅ manual: `./Quill.app/Contents/MacOS/Quill --check-fixtures` prints a usage line and exits 2 |
| 141 | Media paging ran off a page cursor, so a local upload or delete shifted the server's rows under it — the next page repeated an item or skipped one. `MediaLibraryView.loadMoreMedia` sends `offset: appState.mediaItems.count` instead, because the local count *is* the window into the server's filtered list | ✅ `WordPressClientTests.fetchMediaOmitsOffsetUnlessAsked` + `fetchMediaSendsTheRequestedPageAndPageSize` + 👁 §7.x |
| 142 | An upload made under a filter that excludes it was inserted into `mediaItems` anyway, so it was invisible and it desynced the paging offset. `MediaFilter.matches(_:)` now mirrors `mediaTypeParameter`, and a non-matching upload switches the filter to All Media | ✅ `MediaFilterTests.matchesAcceptsOnlyWhatTheServerFilterWouldReturn` + 👁 §7.x |
| 143 | `DocumentEditedMarker.dismantleNSView` cleared the dot through `nsView.window`, which is already nil whenever SwiftUI detached the view first — the window's unsaved-changes dot stayed lit with no editor open. `MarkerView` holds a `weak var markedWindow` and clears through that | 👁 §7.9 — `NSViewRepresentable` teardown has no test harness |
| 144 | The heading indicator kept the last post's level after a load, because `_clearToolbarContext` — the reset that runs in place of `updateToolbar` while `_toolbarIdle` is set — is the only path that touches it | ✅ `test-editor-containers.js` `'a load leaves the heading indicator neutral even when the post opens on a heading'` + `'placing the caret in that heading restores the indicator'` |
| 145 | Two overlapping uploads shared `isUploading`, so the second's completion cleared the spinner while the first was still running. `MediaLibraryView` chains them through a `uploadTask` awaiting the previous one, the same pattern as `PostEditorView`'s `dropTask` | 👁 §7.x — SwiftUI view state with no harness |
| 146 | Check Spelling crashed Quill: the NSSpellChecker completion closure inherited main-actor isolation and trapped when called on the text-checking queue. It is `@Sendable` now and hops to the main queue with plain strings | ✅ `EditorCoordinatorTests.misspelledWordsReturnsOnMainActorWithoutTrapping` |
| 147 | A post with two galleries raised a false Gallery-at-risk banner, which blocks saving after an edit: `_accountedBlockCounts` added a source-backed node's own name only if the whole post's count lacked it | ✅ `test-editor-preservation.js` `'a second gallery in the same post is not reported'` |
| 148 | Make Shorter / Make Longer (and the convert operations) on part of a paragraph replaced the whole paragraph, deleting unselected sentences. `showAIResult` now replaces exactly the selection, inserting a lone `<p>` result inline, and restores the pre-operation document itself rather than round-tripping HTML, which shifted positions after a split | ✅ `test-ai-output-validity.js` `'a right-click AI result replaces only the selection'` |
| 149 | After publishing a remote draft the toolbar kept saying Publish until the post was reselected: `isPublishedRemote` read the post as selected, not the cached copy `save()` updates | 👁 §7 publish checks — SwiftUI view state with no harness |
| 150 | The Media panel looped ~20 requests a second whenever a load failed, and flashed a second Media Info button: `.inspector` was attached outside `MediaLibraryView`, so its `.task` was rebuilt on every branch switch | 👁 manual — see `Views/Media/CLAUDE.md` |
| 151 | On a site with `WP_DEBUG_DISPLAY` on, one PHP warning made every Media listing unreadable, because Quill's GET requests did not send `Accept: application/json`, the signal WordPress uses to turn `display_errors` off | ✅ `WordPressClientTests.requestsAcceptJSONSoWordPressHidesPHPWarnings` |
| 152 | A plugin or theme printing a PHP warning ahead of the JSON made every request fail with a generic decoding error. `APIError.decodingError` now says a plugin or theme may be adding text to the reply | ✅ `WordPressClientTests.phpWarningAheadOfJSONExplainsThePluginCause` |
| 153 | Make Longer / Make Shorter gave Claude no length target, so the result did not scale with the selection. The prompt now names a word target tiered at 40 and 150 words, never 0, and none for list or table context | ✅ `AIPromptBuilderTests.lengthTiersSwitchAtFortyAndAfterOneHundredFiftyWords`, `makeShorterNeverTargetsZeroWords`, `wordTargetCountsWordsAcrossParagraphBreaks`, `listAndTableContextsGetNoWordTarget` |
| 154 | A plain-text AI result inserted inline went in through Tiptap's `insertContentAt` as an HTML string, which Tiptap inserts verbatim when it has no marks: `R&amp;D` appeared literally and saved as `R&amp;amp;D`. It goes in as a text node built from the decoded text now | ✅ `test-ai-output-validity.js` `'a plain-text result holding … goes in as text, not markup'` (3 tests) + 👁 §7.11 |
| 155 | A selection that included the space before or after a sentence lost that space, gluing the result to its neighbour. The inline range now shrinks off an edge space | ✅ `test-ai-output-validity.js` `'a selection with a {trailing, leading} space keeps the space'` (2 tests) + 👁 §7.11 |
| 156 | A reply that was empty after cleanup left Accept/Discard showing over the "✶ Rewriting…" placeholder. `showAIResult` returns `true` or `null`, and Swift discards and shows the error toast on `null` | ✅ `test-ai-output-validity.js` `'showAIResult reports whether it inserted anything'` (JS half) + 👁 §7.11 (Swift half) |
| 157 | Switching posts while an AI operation was in flight let the reply land in the newly opened post. `setContent` clears the AI state, `showAIResult` refuses with no operation in progress, and `PostEditorView` cancels `aiTask` and dismisses the result panel in `loadItem()`. Still open: the old post's flush can save the placeholder (`Views/Editor/CLAUDE.md`) | ✅ `test-ai-output-validity.js` `'a result that arrives after the post changed leaves the new post alone'` + 👁 §7.11 |
| 158 | With the original kept as HTML, Discard went through `getHTML`/`setContent`, which trims a paragraph's trailing space. `_aiOriginalDoc` keeps the ProseMirror doc itself, and Discard posts the restored HTML to Swift | ✅ `test-ai-output-validity.js` `'discarding keeps a space the author just typed at the end of a paragraph, and tells Swift'` |
| 159 | The highlight after `showAIResult` and the caret after Accept are computed from the inserted range, not the original selection | ✅ `test-ai-output-validity.js` `'the highlighted result is exactly the inserted text, and accepting puts the caret after it'` |
| 160 | Offline, Local Drafts showed the network load's "Couldn't load…" error in the sidebar, the empty state and the detail placeholder, though drafts are local. `AppState.sectionListError` hides `listError` on Local Drafts | ✅ `AppStateStatusFilterTests.listErrorIsHiddenOnlyForLocalDrafts` + 👁 §7.2 |
| 161 | The update banner offered and opened whatever `html_url` the releases API returned. It must now be `https` on `github.com` | 👁 §7.21 — the URL check has no unit test |
| 162 | Quill saved pixel heights core never writes, so `style="width:650px;height:480px"` squashed the image wherever `max-width` narrowed it. Now, as in core: a proportional drag saves the width with `height:auto` (a drag off the natural ratio, or a typed H, still saves a height); `window.insertImage` takes no dimensions, so an inserted image saves none; a size button swaps the URL and `size-*` class and keeps any width; Reset clears both dimensions | ✅ `test-editor-keyboard.js` `'image dimensions round-trip'` drag, size-button, Reset and insert tests |
| 163 | Editing an image's alt text, size or link left the image toolbar open after the caret moved elsewhere: `setNodeMarkup` dropped the NodeSelection while focus was in the toolbar, so `deselectNode` never hid it | ✅ `test-editor-keyboard.js` `'image toolbar visibility'` |
| 164 | An alignment button dropped the image's NodeSelection, so row 2's alignment group vanished and the caret landed in the caption | ✅ `test-editor-keyboard.js` `'image toolbar visibility'` alignment test |
| 165 | Copying blocks inside Quill saved ProseMirror's `data-pm-slice` marker on the first pasted block, which Gutenberg then reported as invalid; a copied table came back as classic HTML | ✅ `test-editor-paste.js` `'copy and paste inside Quill'` (27 tests) |
| 166 | Paste from outside Quill saved WebKit's computed inline styles and every source's own attributes and classes, so 14 of 21 sampled sources produced invalid blocks; Word lists arrived as paragraphs with "·" markers, VS Code as paragraphs of spans, chat-app code split around its UI | ✅ `test-editor-paste-sources.js` (41 tests) + the real-WebKit harness |
| 167 | A post with footnotes lost the self-closing slash on every `<hr/>` and `<img/>`, and its footnotes delimiter was glued to the block before it, because `extractFootnotes` re-serialized the whole post | ✅ `test-editor.js` `'extractFootnotes leaves the rest of the saved markup byte for byte'` |
| 168 | A link or bold around inline code was dropped on the first edit, because Tiptap's code mark excludes every other mark | ✅ `test-editor-inline-formats.js` `'inline code keeps the marks around it'` |
| 169 | Editing any post rewrote every loaded gallery's block comments from its HTML: attachment-page and custom links became `media`, the gallery's size and each image's unmodelled attributes were dropped, and `ids` was added. The result still validated, so no test saw it | ✅ `test-editor-block-settings.js` `'settings-gallery.html saves byte-identically once edited'`; `test-fixture-validity.js` `'settings-gallery.html keeps every block's comment attributes'` |
| 170 | A pasted image's token was never released once Swift finished with it, so pasting the same image again after a failed upload stayed base64 for good. Swift now releases every token when done (success, failure, no credentials, temp-write failure and entries `PastedImage.decode` rejects) through `PastedImage.forgetScript` → `window.forgetPastedImage` | ✅ `EditorCoordinatorTests.pastedImageForgetScript` + `test-editor-paste-sources.js` `'an image Swift gave up on is sent again when it is pasted again'` + 👁 §7.28 (the Swift call sites) |
| 171 | The swap from base64 to the uploaded URL was its own undo step, so one ⌘Z after an upload restored the base64. `window.resolvePastedImage` dispatches with `addToHistory: false` | ✅ `test-editor-paste-sources.js` `'one undo after the upload lands takes back the paste…'` and `'a redo after that brings back the uploaded file…'` |
| 172 | Pasting a quote into a list item dropped its citation, bare text, headings and nested lists, and a lone quote pasted into an item was not converted at all. `pastedBlocksAsListItems` turns each into items | ✅ `test-editor-paste-sources.js` `pasting into a list item` (4 tests) |
| 173 | The first block pasted into an empty paragraph was merged into it and lost its attributes, unlike the block editor. `transformPasted` closes the slice start for an empty top-level paragraph, but not for a plain-text paste, which would otherwise wipe the empty paragraph's own alignment; a paragraph with text still joins | ✅ `test-editor-paste-sources.js` `'the first block pasted into an empty paragraph…'` and `'…into a paragraph with text still joins it'` |
| 174 | A paste was treated as Quill's own on `data-pm-slice` alone and skipped cleanup, but every ProseMirror or Tiptap app writes that marker (Confluence, Substack, GitLab) and WebKit keeps it. `_rememberCopy` records the text of Quill's last copy or cut, and a paste is Quill's only with the marker and matching `text/plain`. The listeners sit on `document` in the capture phase because WebKit ran ProseMirror's handler first | ✅ `test-editor-paste.js` `'where a paste came from'` (4 tests); the copy round-trip in real WebKit is the paste harness's `quill` mode (`docs/paste.md`) |
| 175 | A save that finished after the user switched posts could write its results (clean state, toast, created terms) into the view of whichever post was open, and left the saved post's autosave stash to raise a false conflict or restore stale edits. `save()` captures its inputs up front, writes view state only while `stillOnPost()`, and settles the stash with `stashAfterSave`. `stillOnPost()` checks `appState.selectedItem` as well as `loadedItem`, because a section switch rebuilds `PostEditorView` and never changes the old view's `loadedItem`; without that a local-draft publish pulled the selection back | ✅ `PostEditorHelpersTests` `stashMatchingTheSaveIsDeleted`, `stashWithLaterEditsIsKeptOnTheSavedVersion`, `stashDifferingOnlyInFootnotesIsKept` + 👁 §7.7 (the switching itself is SwiftUI view state) |
| 176 | "Use Server" in the conflict alert left the autosave stash, so the rejected edits came back on the next open and the conflict repeated. It now calls `discardChanges()`, which deletes the stash first; `loadFromServer` also resets `footnotesMeta` and checks `loadedItem` after its fetch | 👁 §7.8 — no test drives the alert |
| 177 | Updating a gallery without changing Size rewrote every existing image to the gallery-wide size URL, replacing edited and rotated copies. An existing image keeps its own `src` unless Size differs from `initialSizeSlug` | ✅ `GalleryEditTests.galleryPayloadUnchangedSizeKeepsEachImagesOwnURL` and `galleryPayloadUnchangedSharedSizeGivesNewImagesThatSize` + 👁 §7.4 |
| 178 | Switching Media filters flashed "No media yet": the cancelled load's `CancellationError` branch cleared `isLoadingMedia` while the replacing load was starting. The branch now leaves the flag to the replacing load | 👁 §7.26 — `MediaLibraryView.loadMedia` has no harness |
| 179 | The evaluation text ran table cells, `<summary>` and `<dt>`/`<dd>` into the next block, because `stripHTML` only broke on other closing tags | ✅ `EvaluationPromptsTests.postTextMarksStructure` + `.postTextHeadingLevelsAndTableRows` |
| 180 | The image toolbar's H field must show the height a width-only image implies, and a typed H must keep its ratio (or scale from natural size when the image has no dimensions) | ✅ `test-editor-keyboard.js` `'image dimensions round-trip'` height-field tests (3) |
| 181 | A link to a rotated copy of the same upload, even with `?ver=`, must record `linkDestination` `media` (a different upload records `custom`), and `align` follows `linkDestination` in the `wp:image` comment as in core | ✅ `test-editor.js` `'standalone image block comments'` (rotated copy, different upload, key order) |
| 182 | An event-handler attribute on a gallery image, its link or its figure must never run in the editor, through load, save, code view, copy, a gallery rebuild or paste | ✅ `--check-fixtures` script handler probe `Scripts/fixtures/script-sinks/gallery-img-handler.html` (real WebKit) |
| 183 | An AI operation kept the whole document and put it back on Discard (and silently before inserting the result), so every edit made while Claude responded was lost, and the "✶ Rewriting…" placeholder was real content an autosave or post switch could save. The pending range is now plugin state mapped through later edits, the placeholder a decoration, and Discard inverts only the insertion step | ✅ `test-ai-output-validity.js` `'editing while Claude responds'` (16 tests) |
| 184 | Typing inside the editor's 500ms `contentChanged` debounce was lost on a save, preview, post switch or quit, and quitting lost everything since the last autosave. Swift now awaits `flushPendingContent()` (→ `window.flushContent()`) before each of them, quit waits on `persistOpenPost`, and `contentChanged`/`footnotesChanged` from a document `setContent` has replaced are dropped until it answers | ✅ `test-editor-bridge.js` (8 tests) + `EditorCoordinatorBridgeTests` (5 tests) + 👁 §7.8, §7.9 (the quit and the call sites are SwiftUI) |
| 185 | Preview skipped Save's guards, so a draft preview (which WordPress writes into the post) could publish a failed load's empty content or a post the block-risk banner was holding back. `openPreview()` checks `writeBlockedReason` like Save | 👁 §7.8 — `PostEditorView` is private view state |
| 186 | A draft preview writes the post and WordPress drops its meta, so the post held new markers against old notes. `openPreview()` sends the notes with `updateFootnotes` on every preview that overwrites the post; it sent them only when they differed from the clean state, which left the notes of an earlier preview on the server after an undo | ✅ `WordPressClientTests.updateFootnotesSendsOnlyMetaToTheRightEndpoint` (the request) + 👁 §7.20 (the call) |
| 187 | Typing while a local draft published was written to the draft row the publish deletes. It is stashed as the new post's autosave and restored on open; a failed draft delete after a successful create is a warning, so a retry cannot publish twice | 👁 §7.7 |
| 188 | A slow drop or paste landed in whichever post was open when the upload finished. The placement closures insert only while `loadedItem` and `appState.selectedItem` still hold the dropped-on post and the editor web view is still in a window (a section round-trip keeps the selection but tears the view down). Otherwise the toast says it was not inserted; after a section switch that toast draws on the dead view and does not show | ✅ `PostEditorHelpersTests.uploadNotInsertedMessageNamesTheMediaLibrary` (the message) + 👁 §7.4 (the closures) |
| 189 | Changing the site kept the old site's open post, lists and media, and site A's autosave could restore into site B's post with the same ID. `AppState.connect` flushes the open post under the old credentials and then clears the old site's state; autosaves are keyed by site, and unsited rows are adopted once | ✅ `SiteSwitchTests` (3 tests), `AutosaveStoreTests.samePostIDOnTwoSitesIsTwoStashes`, `unsitedStashesBelongToTheFirstSiteThatAdoptsThem`, `adoptionKeepsTheSitedStashWhenBothExist`, `AppDatabaseTests.autosavesTableRebuiltWithASiteKey` + 👁 §7.1 |
| 190 | An alt-text save that returned after a site switch could overwrite the new site's item with the same media ID. `AppState.updateMedia(id:fromSite:_:)` ignores a result from a site other than the connected one; the save also reports failure, and finds the item by ID rather than an index held across the request | ✅ `MediaUpdateTests` + 👁 §7.1, §7.26 |
| 191 | A second right-click AI operation overwrote the first's range, so the first reply landed in the wrong place and its Accept/Discard was orphaned. `beginAIOperation` returns `{ busy: true }` while one is held, and Swift shows `aiBusyMessage` | ✅ `test-ai-output-validity.js` `'a second operation is refused …'` (2 tests) + 👁 §7.11 (the toast) |
| 192 | Discard after the author deleted across the AI result put the original back as a fragment where the paragraph had been. `_mapAIOperation` marks the record `deleted` when both ends are `deletedAcross` or the range is emptied (deleting exactly the result text left an empty paragraph that Discard refilled; run-log issue 14), and `discardAIResult` then restores nothing | ✅ `test-ai-output-validity.js` `'discarding after the paragraph holding the result was deleted brings none of it back'`, `'discarding after exactly the result text was deleted brings none of it back'` and `'discarding after the whole document was deleted leaves it empty'` |
| 193 | Discarding a table or rule result that ends the post left `TrailingParagraph`'s empty `<p>` behind and marked the post dirty. `_trailingAfterResult` records that appended paragraph, and Discard deletes it while it is still empty and last | ✅ `test-ai-output-validity.js` `'discarding a table result that ends the post leaves no empty paragraph behind'` + 👁 §7.11 |
| 194 | WebKit can drop keystrokes next to a widget decoration, and the AI operation's "✶ Rewriting…" label is one beside the caret's likely position; jsdom and Chromium never show it | 👁 §7.11 (typing at the start of the dimmed text) |
| 195 | Settings-only changes did not read as unsaved, so they showed no dot or Revert, and Revert left changed settings in place. `cleanSettings` sits beside `cleanTitle`/`cleanContent`, `isDirty` compares it, and Revert applies the fetched post through `applyRemotePost` | ✅ `PostEditorHelpersTests` `Settings from a WordPress post` (5 tests: the `PostSettings(post:)` that the settings baseline and Revert are built from) + 👁 §7.9 (the dot, Revert and the stash are view state) |
| 196 | A media page that returned after the filter, search or site changed was added to the new view; the picker and gallery sheets asked for every type and could show an empty first page, and paged by page number so a page after an upload repeated an image | 👁 §7.26 — the media views have no harness |
| 197 | `inlineFootnotes` rebuilt the whole post through `innerHTML`, so an unsupported block in a post with footnotes was no longer saved byte for byte. The list is spliced in at the delimiter's place in the string | ✅ `test-editor-footnotes.js` `'an unsupported block beside footnotes is saved byte for byte after an edit'` (whole output compared) + `test-editor.js` `'only the delimiter is replaced; …'` and `'a delimiter nested inside a block is left alone; …'` |
| 198 | Delimiter text inside an attribute could stand in for a real delimiter the string pattern misses (`/--!>`), so the list replaced attribute text. `liesOutsideTags` drops matches inside a tag, another comment, or a raw-text element (a tag-like string in a script otherwise hid the real delimiter and re-serialized the post) | ✅ `test-editor.js` `'delimiter text in an attribute cannot stand in for a delimiter the pattern misses'`, `'delimiter text inside an attribute is not mistaken for the delimiter'` and `'a tag-like string inside a script does not hide the delimiter after it'` |
| 199 | A plugin's PHP warning ahead of the REST index made discovery report "not WordPress". `SiteDiscovery` sends `Accept: application/json`, as `WordPressClient` does (QA #151), so WordPress hides the warning | ✅ `SiteDiscoveryTests.discoverAsksForJSONSoWordPressHidesPHPWarnings` + 👁 §7.1 |
| 200 | The REST index's site name holds HTML entities, which the onboarding panels showed raw | ✅ `SiteDiscoveryTests.discoverDecodesEntitiesInTheSiteName` + 👁 §7.1 |
| 201 | Discovery adopted any address the index redirected to, so an http downgrade or another host or port became the address Quill sends credentials to. `sameSite` adopts only HTTPS (or loopback http) on the same scheme and port, on the typed host or its `www`/bare twin | ✅ `SiteDiscoveryTests.discoverKeepsTheTypedAddressWhenTheIndexRedirectsOffSite` (4 cases) |
| 202 | WordPress refuses a duplicate application-password name, so a retry after a failed check dead-ended on the Authorize page. `approvalURL` names each attempt with the date and time to the second | ✅ `AppAuthorizationTests.approvalURLNamesEachAttemptUniquelyForWordPress` + 👁 §7.1 |
| 203 | A stale or replayed approval callback must not verify or save credentials, a decline must return to Welcome with a notice, and the onboarding panel must stay up through the AI step after the site connects | ✅ `OnboardingModelTests` (29 tests) + 👁 §7.1 |
| 204 | A button's `href`, the editor web view's `file:` loads and Preview/Open in Browser accepted script or local URLs; the credentials file was written before it was made owner-only | ✅ `test-editor-containers.js` `'a button link with a script URL loses the URL but keeps its label'`, `EditorCoordinatorTests.onlyTheEditorsOwnFileMayLoad`, `PostEditorHelpersTests.previewURLRefusesANonWebScheme`, `JSONFileStoreTests.savingLeavesOnlyTheOwnerOnlyFileBehind` |
| 205 | Connectivity errors were recognised by English phrases in `localizedDescription`, so they were missed on every non-English system and "not found" matched unrelated errors. `NetworkFailure.isConnectivity` checks `URLError` codes, and `APIError` tells a Mac with no connection that it is offline instead of telling it to check the site URL | ✅ `NetworkFailureTests` (8 tests) |
| 206 | Errors about the open post appeared in toasts that vanished after 2 seconds, an AI rewrite failure never said why, and the sidebar's load error always pointed at Settings. Errors about the open post go to the banner, error toasts stay 6 seconds and are announced, AI failures show Anthropic's reason, and the sidebar row offers Retry, with Settings only for sign-in or address problems | ✅ `ErrorMessageTests` (15 tests) + 👁 §7.7 |
| 207 | The Posts/Pages status filter must stay per section and follow the list it filters: a Pending or Private filter falls back to All when none are left and returns when one comes back, Pages count and filter `pages`, and Media and Local Drafts ignore it | ✅ `AppStateStatusFilterTests` (16 tests) + 👁 §7.2 |
| 208 | After a failed launch load, Retry (or ⌘R, or the toolbar Refresh) on Posts reloaded only Posts and cleared the shared error, so Pages then showed "No pages yet" with nothing loaded. `SidebarView.refresh()` re-runs `loadAllSections()` while `credentials != lastLoadedCredentials` | 👁 §7.2 — `SidebarView` has no harness |
| 209 | A wrong domain (host not found, timed out) or an HTTP 400 said to check the URL or re-enter the Application Password but offered only Retry. `APIError.isFixedInSettings` covers exactly the errors whose message points at Settings; a Mac with no internet connection still gets only Retry | ✅ `ErrorMessageTests.settingsFixableErrors` and `errorsSettingsCannotFix` + 👁 §7.2 |
| 210 | A featured image dropped from Finder was uploaded as "PNG image.png", because `loadFileRepresentation(for: .image)` names its copy after the type. `copyDroppedImage` reads the file's own name through `loadObject(ofClass: URL.self)` | ✅ `FeaturedImageSectionTests.droppedImageIsCopiedAloneIntoAFreshTempFolder` + 👁 §7.7 |
| 211 | A featured-image upload that finished after a section round-trip set the image on a torn-down editor. `uploadFeaturedImage` sets it only when `isOpen(itemID)` and the editor web view captured at the start is still in a window — the guard dropped and pasted images use (#188); the image stays in the Media Library and the info toast draws on the dead view | 👁 §7.7 — the upload task has no harness |
| 212 | An upload started while a 6-second error toast was showing drew the progress pill on top of the toast. `uploadImages` clears the toast when a batch starts | 👁 §7.4 |
| 213 | A live post moved to Scheduled, Pending or Private must show the paperplane, not Update's `arrow.up.circle` — the click changes where the post goes | ✅ `PostEditorHelpersTests.publishButtonIconPerStatus` + 👁 §7.17 |
| 214 | A block inserted with the caret in an accordion heading, tab title or button split the container (an extra empty accordion, Tabs cut in two, a Table from an empty button deleting the Buttons block). Every block insert starts with `_blockInsertChain()`, which moves the caret to a new paragraph after the container in the same undo step. The Embed insert had its own path and still split the container until `_insertEmbedFromMenu` used the chain too | ✅ `test-editor-containers.js` `'block inserts from a container title'` (75 tests, 6 of them Embed) + 👁 §7.23 |
| 215 | A right-click AI rewrite stripped every ordinary superscript (`E=mc<sup>2</sup>`), because `_restoreAIStubs` treated any `<sup>` as a footnote stub. It now leaves a `<sup>` with no attributes alone and still unwraps an invented footnote marker that has no stub id | ✅ `test-ai-output-validity.js` `'a plain superscript survives the rewrite'`, `'an invented footnote marker without a stub id is unwrapped'` + 👁 §7.11 |
| 216 | Custom HTML Edit… then Save with no change rewrote the block and marked the post edited. `insertCustomHTML` returns early when the HTML sent back equals the block's current HTML | ✅ `test-editor-preservation.js` `'saving the editor unchanged leaves the post byte-exact and unedited'` + 👁 §7.23 |
| 217 | `<big>` and `<strike>` in classic content were kept as Custom HTML cards instead of editable text | ✅ `test-block-serializer.js` `'big and strike are inline prose, not Custom HTML'` + 👁 §7.3 |
| 218 | The "Finish the current AI rewrite first" toast drew under the Accept/Discard bar, a child window, which cut its text in two. While the bar is up the toast sits above it (`AIResultPanel.topInset`) | 👁 §7.11 — the position of a child window has no test harness |
| 219 | A click anywhere outside the Accept/Discard bar silently discarded the AI result. A click away now accepts it; Escape and Discard still discard, and ⌘Z removes an accepted rewrite | 👁 §7.11 — `NSEvent` monitor in `AIResultPanel` |
| 220 | Deleting exactly the AI result text left an empty paragraph that Discard refilled with the original. An emptied result range counts as deleted | ✅ `test-ai-output-validity.js` `'discarding after exactly the result text was deleted brings none of it back'` |
| 221 | The embed card titled a YouTube embed "Youtube embed". Each provider has a `name` with WordPress's spelling | ✅ `test-editor.js` `'each provider carries the name WordPress spells it with'` + 👁 §7.19 |
| 222 | After a draft was published the Slug field stayed empty until the post was reopened, because only status and date were taken from the save response | ✅ `PostEditorHelpersTests` `publishingShowsTheSlugWordPressAssigned`, `aSlugTypedDuringTheSaveIsKept` + 👁 §7.7 |
| 223 | The sidebar showed the site's date while the inspector showed local time, so a scheduled post could show different days in each. The row uses `date_gmt` in local time | ✅ `PostListRowSubtitleTests` `theDateShownIsTheUTCDateInLocalTime`, `aPostWithoutAUTCDateShowsItsSiteDate` + 👁 §7.7 |
| 224 | Link search with the site unreachable showed an empty popover. The failure is shown as an `InlineError`, replaces the earlier results, and is cleared by a later successful search or by typing a URL | ✅ `LinkPickerModelTests` (5 tests) |
| 225 | The "in the Media Library but wasn't set as the featured image" toast vanished after 2 seconds. It is an error toast now (6 seconds) | 👁 §7.7 |
| 226 | An emptied tab title collapsed to a stub with no placeholder. Tab titles get the same `is-untitled` hint as accordion and details titles | ✅ `test-editor-containers.js` `'an emptied tab title is marked as untitled'` + 👁 §7.23 |
| 227 | After a tab title was emptied and retyped, WebKit left a second, stale caret above the text. The editor renders tab titles as spans; saved markup keeps the buttons | ✅ `test-editor-containers.js` `'a tab title is edited as a span and still saved as a button'` (structure) + 👁 §7.23 (the caret) |
| 228 | A gallery or embed inserted with the caret in a table cell was saved inside the cell, where core reads its block comment as a nested block the table cannot hold and deletes it on its next save; other block inserts became plain HTML in the cell. With the caret in a cell, `_blockInsertChain` puts every block insert after the table, as the block editor's inserter does (Image stays an inline image, Markdown stays at the caret) | ✅ `test-editor-containers.js` `'block inserts from a table cell'` (21 tests) + 👁 §7.4 |
| 229 | A styled `<div>` wrapped around block markup became an empty Custom HTML card: the parser splits it across freeform slices, so its opener parses as an empty element. `isSlicedWrapperOpener` skips an empty grouping element whose closing tag is not in its slice | ✅ `test-block-serializer.js` `'a styled wrapper around blocks is not kept as an empty Custom HTML block'` and `'an empty styled div that closes in its own slice is still kept'` + 👁 §7.3 |
| 230 | The Custom HTML sheet offered CSS and JavaScript tabs to users whose code WordPress strips on save: `capabilities.unfiltered_html` is the role's capability, which a multisite non-super-admin or a site with `DISALLOW_UNFILTERED_HTML` still reports. `canPostUnfilteredHTML` also requires the `action-unfiltered-html` link on a post fetched with `context=edit`, and falls back to the capability when the site has no posts (`Sources/QuillKit/API/CLAUDE.md`) | ✅ `WordPressClientTests` `canPostUnfilteredHTML` (5 tests) + 👁 §7.23 |
| 231 | A cut-off AI reply always suggested a lower reasoning level, even when the request sent no thinking. `AnthropicError.cutOff` carries `reasoned`, and the message offers that advice only when it is true | ✅ `AnthropicClientTests.cutOffMessageSuggestsLowerReasoningOnlyWhenThinkingWasSent` + 👁 §7.11 |
| 232 | Generate removed the space before `; : ! ?`, which French typography requires. `parseGenerated` always closes a space before `,` and `.`, and before `; : ! ?` only where a stripped citation tag left one | ✅ `AIPromptBuilderTests.parseGeneratedKeepsFrenchSpacingBeforeHighPunctuation` and `.parseGeneratedClosesSpaceBeforePunctuation` + 👁 §7.11 |
| 233 | Saving Settings wrote its own copy of the AI settings over the model list and web-search tool versions the app stored while Settings was open. `keepStateStoredElsewhere` merges both from the stored file (same API key only) before each save (`Sources/QuillKit/Views/Settings/CLAUDE.md`) | 👁 §7.11 — `PreferencesView` has no harness |
| 234 | Evaluate clicked on a post under 100 words, then typed past 100 words, showed "Reviewing…" with nothing running. The panel's new `.ready` state shows an Evaluate button when there is no evaluation yet | 👁 §7.11 — `evaluationPanelState` is private view state |
| 235 | A fact-check source opened any URL scheme Claude returned. The link shows only for `http` and `https`; fact-check rows also gained VoiceOver's "Show in Post" action, which Fixes and Ideas rows already had | 👁 §7.11 — `EvaluationPanel` has no harness |
| 236 | Web search tool versions: a remembered version Quill does not list is tried first and then the list from the newest; a rejected remembered version moves only to older ones; when every version is rejected, the API's last 400 is shown after one try each | ✅ `AnthropicClientTests` `knownToolOutsideTheListIsTriedFirstThenTheList`, `rejectedKnownVersionFallsBackOnlyToOlderOnes`, `oldestVersionRejectedSurfacesTheAPIError` |
| 237 | A reasoning level the chosen model does not offer must not be sent: an adaptive model gets adaptive thinking with no `effort`, and `xhigh`/`max` on an enabled-thinking-only model send no thinking. A fetched model list without the pinned model clears the pin and fits the reasoning to the new default | ✅ `AnthropicClientTests` `adaptiveLevelTheModelDoesNotOfferSendsNoEffort`, `enabledOnlyLevelWithoutABudgetSendsNoThinking`; `AIModelLoadingTests.aFetchDropsAPinnedModelThatIsGoneAndFitsTheReasoningToTheNewDefault` + 👁 §7.11 |
| 238 | Choosing Published on a scheduled post left it `future`, and the status and date shown after a save were the ones sent rather than the ones WordPress stored. `adoptSavedSettings` takes both from the reply unless the user changed them during the save, and `payloadDate` sends the current time only when publishing over a future server date (a chosen date still wins; Private and Pending send none) | ✅ `PostEditorHelpersTests` `theStatusAndDateWordPressStoredReplaceTheOnesSent`, `aStatusPickedDuringTheSaveIsKeptButTheBaselineMovesToWhatWasStored`, `aDateChosenDuringTheSaveKeepsBothItAndTheStatus`, `publishingOverAFutureDateClearsTheDateOnceWordPressStoresNone`, `aChosenDateWinsOverTheServerDateWhenPublishing`, `updatingAPublishedPostWhoseServerDateIsInTheFutureOnlyResetsItWhenPublishing` + 👁 §7.7 |
| 239 | A draft's `date_gmt` can be WordPress's zero date (`0000-00-00T00:00:00`), which does not parse. The sidebar row then shows the site `date` instead of dropping the date | ✅ `PostListRowSubtitleTests.aDraftWithWordPressesZeroDateShowsItsSiteDate` |
| 240 | The section picker button slid up after leaving an open inspector, because the inspector tore down in the same layout pass as the section change. `switchSection` closes inspectors first and switches 10 ms later, and a switch to the section already showing only runs the follow-up, so Upload Media… from Media no longer closes Media Info | ✅ `AppStateFilteredItemsTests` `switchingSectionClosesTheInspectorNowAndSwitchesAfterwards`, `switchingSectionWithoutAFollowUpStillSwitches`, `switchingToTheCurrentSectionRunsTheFollowUpAndLeavesTheInspectorOpen` + 👁 §7.2 (the slide itself), §7.26 |
| 241 | An inline image inside a pullquote's paragraph turned the pullquote into a `wp-block-image` / `wp:image`, because the image-figure pass took the first `img` in any figure. The pass skips `img[data-quill-inline-image]` | ✅ `test-editor.js` `'an inline image in a pullquote leaves the pullquote a pullquote'` + 👁 §7.4 |
| 242 | The inline image popover read Width as every digit in `style`, so `width:150px;height:100px` showed 150100, and Apply dropped the other declarations. Width comes from the `width:` declaration only and Apply keeps the rest; a core-written style (width only) is unchanged | ✅ `test-editor-keyboard.js` `'a style with more than a width shows only the width and keeps the rest on Apply'`, `'Apply writes what the block editor writes for a new width and alt text'` + 👁 §7.4 |
| 243 | An inline image has to keep core's bytes: no self-closing slash, no `data-quill-inline-image`, a link kept, no `wp-image` class when there is no media id, `javascript:` sources and `on*` handlers dropped, and a paragraph holding only a linked image still an image block | ✅ `test-editor.js` `'an inline image keeps core\'s open tag and loses its marker'`, `'an inline image does not stop a separator or a block image closing themselves'`; `test-editor-keyboard.js` `'insertImage in a table cell without a media id or width writes a 150px image and no wp-image class'`, `'a linked one in a paragraph of text keeps its link'`, `'a linked image alone in a paragraph still becomes an image block'`, `'one in a list item of text and one in a heading stay inline'`, `'a javascript: source is dropped with the script handlers'` + 👁 §7.4 |
| 244 | The inline image popover has to close when its image goes away (deleted, or code view opened), Escape has to close it without moving the caret out of the table cell, and after Apply the fields must show the applied values with Apply disabled | ✅ `test-editor-keyboard.js` `'Escape in the editor closes it and leaves the table the image is in'`, `'deleting the image closes it'`, `'opening code view closes it'`, `'after Apply the popover shows the applied values and Apply is off again'`, `'the help link opens through Swift and does not navigate'`, `'alt text with quotes and an ampersand is written as core writes it'` + 👁 §7.4 |
| 245 | A pasted `data:` image kept inline in a heading that already carries a `wp-image-N` class gets the upload's id: `resolvePastedImage` replaces the old `wp-image-N` and keeps the other classes | ✅ `test-editor-paste-sources.js` `'a data: image kept inline in a heading is swapped, and an earlier wp-image class is replaced'` |
| 246 | Footnote markers with no `footnotes` meta load as editable empty notes: `inlineFootnotes` makes one note per distinct marker in document order, and only where the `<!-- wp:footnotes /-->` delimiter is | ✅ `test-editor.js` `'empty meta gives one empty note per distinct marker, in document order'`, `'empty meta and markers but no delimiter changes nothing'` |
| 247 | A text colour's carried `data-quill-style` replaces the drawn `style` at the drawn style's own position (after `class`), so Gutenberg's stored `<mark>` still validates | ✅ `test-editor.js` `'replaces the drawn style at the carried style\'s own position'` (the rest of this guard is row 117) |
| 248 | The embed card names each provider the way WordPress spells it (row 221 covers YouTube) and reads `Embed` for a host Quill has no provider for | ✅ `test-editor-containers.js` `'the embed card names its provider'` (6 tests) + 👁 §7.19 |
| 249 | The title badge and its tooltip followed the Status menu, so choosing Published turned it green before anything was saved; a first save of a local draft said "Draft saved" rather than "Saved to WordPress" | 👁 §7.7 — view state in `PostEditorView` has no harness |
| 250 | After any edit, the save dropped the blank lines on both sides of a class-only card (a `wp-block-*` element with no block comment), because `separateSiblingBlocks` only recognised a block boundary by its comment or the unsupported wrapper. A passthrough element with no `data-quill-passthrough-name` now counts as a whole block, and that attribute is stripped after the separator pass instead of before it (issue 22) | ✅ `test-editor-preservation.js` `'a class-only card is separated like any other block'` (3 tests) |
| 251 | A copy of a class-only Group Quill cannot open (a `<video>` inside it, no block comments) pasted back as a `groupBlock`, which would have rewritten it. Quill's own copy stays one `gutenbergPassthrough` card, byte for byte, and an outside div Group pasted earlier does not make the next comment-less Group load as an open one | ✅ `test-editor-containers.js` `'pasting Quill\'s own copy of a locked group keeps it a card'`, `'a paste does not make the next load open a group that has no comments'` + 👁 §7.3 |
| 252 | A Group that cannot open, nested in Columns or in a Group inside Columns, was rewritten through its container's node. `blockNeedsWrapping` also asks `holdsUnsupportedGroup` (now `holdsBlockItCannotOpen`), so any top-level block holding such a Group at any depth is wrapped whole, and a Group that opens, or one that sits among siblings, is left alone | ✅ `test-block-serializer.js` `'blockNeedsWrapping'` (7 added tests) + `settings-group*.html`, `group-unsupported-children.html` + 👁 `--check-fixtures` |
| 253 | A Group opens for editing only when `groupFullySupported`; one that should open falling back to a card, or a locked one opening, is invisible to the byte-identity tests. `__runFixtureCorpus` reports `cards` per fixture: 0 for every `settings-group*`, above 0 for `group-unsupported-children` | ✅ `test-editor-containers.js` `'the corpus runner reports a card count, zero for every group that opens and non-zero for a locked one'` + 👁 `--check-fixtures` |
| 254 | A code view edit that produced a Group with comments must open it as a `groupBlock`, and the Group's label (drawn by the node view, outside the content) must not enter the saved markup when its text is edited: `ignoreMutation` on the label | ✅ `test-editor-containers.js` `'a group whose comments are present opens even when its markup came from a code view edit'`, `'editing the label text outside the content does not touch the saved group'` |
| 255 | The Group label was `#999` light / `#777` dark, below WCAG AA contrast on the page colour. It is `#737373` / `#8f8f8f`, the same as `.passthrough-card-hint` | 👁 §7.3 (CSS colour; no automated test) |
| 256 | A synced pattern added in code view has to ask for its title, and a result from the load before the edit must not title a card. Leaving code view after an edit posts `requestSyncedPatterns` and bumps the generation, so earlier results are ignored; leaving without an edit posts nothing | ✅ `test-editor-passthrough.js` `'a code view edit that adds a synced pattern asks for it and shows it loading'`, `'a code view edit retires the results of the load before it'`, `'opening and closing code view without an edit asks for nothing'` + 👁 §7.3 |
| 257 | A synced pattern card shows none of the pattern's content. Only Custom HTML and shortcode cards get `has-peek` and a text preview; a synced pattern card does not | ✅ `test-editor-passthrough.js` `'a shortcode card shows its text as a preview and a synced pattern card does not'` |
| 258 | The `requestSyncedPatterns` and `openSyncedPattern` messages come from the page, so Swift checks their shape: a missing or non-integer `generation` or ref sends nothing, no handler sends nothing, each ref is answered under the request's generation, and only an `Int` ref reaches the open handler | ✅ `EditorCoordinatorBridgeTests` `aSyncedPatternRequestAnswersEachRefWithItsOwnGeneration`, `aSyncedPatternRequestWithoutAHandlerSendsNothing`, `aMalformedSyncedPatternRequestIsIgnored`, `openingASyncedPatternHandsTheRefToTheHandler` |
| 259 | The blocks REST response for a pattern can omit `title.raw` or `content.protected`. They decode as an empty title and no password instead of throwing, so the card falls back to the ref rather than reading as a failed fetch | ✅ `WordPressClientTests.fetchSyncedPatternsToleratesMissingTitleAndContent` |
| 260 | An empty paragraph the author wrote just before the footnotes list must survive `toWordPressHTML`. Only the paragraph the editor adds after a table or image is stripped on save | ✅ `test-editor-keyboard.js` `'an empty paragraph the author wrote before the footnotes list is kept on save'` |
| 261 | Refresh left a post open in the editor stale after it changed on the server. `reloadIfClean` fetches the post and applies it only if nothing is unsaved, no save is running, `lastSavedServerModified` did not move during the fetch, and the fetched post differs from the loaded one; a dirty, saving or unchanged post is left alone | 👁 §7.2 (the guards have no automated test) |
| 262 | The editor flashed blank while the window resized (`SplitItemSizePin`) and showed a half-built page while a post loaded (`EditorLoadingCover`) | 👁 §7.13 (AppKit and view state, no harness) |
| 263 | A draft, private or password-protected synced pattern showed a normal card, though WordPress renders nothing for it (`render_block_core_block` needs `publish` and no password); only a trashed one read as not found. Patterns are now fetched as published only, one request per 100, in view context (edit context drops another user's pattern for an Author, which would read as not found), and a missing or protected one is not found | ✅ `WordPressClientTests.fetchSyncedPatternsAsksForPublishedPatternsInViewContext`, `SyncedPatternResultTests.aRefWordPressLeftOutIsNotFound` / `aPasswordProtectedPatternIsNotFound` |
| 264 | A Title or Caption save during a media search reloaded the whole search: the grid went back to page 1, a selection on page 2 or later was dropped and the preview closed. `MediaLibraryView.saveField(of:recheckingSearch:…)` now asks `WordPressClient.mediaMatchesSearch(id:search:)` whether the item still matches and removes only that tile when it does not (so offset paging stays aligned); a failed check falls back to the reload, and a site, filter or search change during the check discards the result | ✅ `WordPressClientTests.mediaMatchesSearchSendsIncludeAndSearch` + `.mediaMatchesSearchIsFalseForNoResults` + 👁 §7.26 (the view logic has no harness) |
| 265 | Esc while a media field's save was in flight put back the older `lastSaved` text, reverting a value the user had already submitted with Return. `SavingTextFieldRow` puts back `savingText` while a save runs | 👁 §7.26 (SwiftUI view state) |
| 266 | Inserting a single image from the media picker dropped its library caption. `window.insertImage`'s fifth argument builds the figcaption: the image keeps `src`, `mediaId` and `alt`, two block paragraphs flatten into one caption, an empty, whitespace or script-only caption inserts a plain image, and a table cell drops the caption and takes an `inlineImage`. `WPMedia.captionHTML` supplies the markup and is `""` for a blank raw caption | ✅ `test-editor-bridge.js` `'insertImage with a library caption'` (10 tests) + `WPMediaDecodingTests.captionHTMLIsEmptyForABlankRawCaption` + 👁 §7.26 |
| 267 | The inspector's File Size row decodes `media_details.filesize` from an integer or a float and survives a malformed value without losing width and height | ✅ `WPMediaDecodingTests.filesizeDecodesFromAFloat` + `.aMalformedFilesizeIsNilAndKeepsTheOtherDetails` + 👁 §7.26 |
| 268 | With the inspector open, the spare width of the Media grid collected in the gaps between tiles. `StretchingFlowLayout.tileSize` sizes tiles to the pane width: a minimum of 140 pt, under one point of leftover per column, one column when narrow, and the layout's `itemSize` when there is no scroll view | ✅ `StretchingFlowLayoutTests` (3 tests) + 👁 §7.26 |
| 269 | Opening the Media inspector grew the split view past the window, so every visible cell was recycled (thumbnails flashed their placeholder) and the panel popped in late; resizing the window did the same through a 50x50 first layout. The inspector carries `SplitItemCollapseFix` and `InspectorTitlebarFix`, and the library pins its split item with `SplitItemSizePin` | 👁 §7.26 (AppKit layout, no harness) |
| 270 | Enter on an empty line in the middle of a column split the column in two, and a third Enter split the columns block; in a tab panel it made a panel with no tab. `_containerEnter` adds a plain paragraph there (`UNSPLITTABLE_PARTS`), as Gutenberg does | ✅ `test-editor-containers.js` `'Enter on an empty line mid-column adds a line, never a column'`, `'…mid-panel adds a line, never a tab panel'` |
| 271 | Enter on an empty last bullet inside a column or quote left the whole container and kept the empty bullet. `_containerEnter` now leaves a paragraph in a list item to the list keymap, which ends the list | ✅ `test-editor-containers.js` `'Enter on an empty last bullet in a column ends the list, not the column'`, `'…in a quote ends the list, not the quote'` |
| 272 | A new line in the left column of a Columns block looked like it had left the block: columns were top-aligned, so the separator (the right column's left border) stopped at the right column's last line. Columns now stretch to the tallest one | 👁 §7.23 (layout; jsdom has none). Checked in the browser pane: both columns 68 px after Enter in the left, against 68/27 before |
| 273 | Enter in a button added another empty button on every press and never left the Buttons block. As in core, Enter in an empty button now removes it and puts a paragraph in its place: after the block for the last button, between two Buttons blocks for a middle one (`_leaveButtons`) | ✅ `test-editor-containers.js` `'Enter twice leaves a Buttons block, dropping the empty button'`, `'Enter in an empty middle button splits the Buttons block around a paragraph'`, `'Enter in the only button, empty, turns the Buttons block into a paragraph'` |
| 274 | A block drag must move only whole top-level blocks to a gap, leave the saved HTML as it was apart from order (footnotes reordered with it) and be one undo step. A drop after the document changed mid-drag, or with the find bar open, moves nothing; a press in the text hides the grip | ✅ `test-editor-block-move.js` `'a move saves exactly what loading the post in that order saves'`, `'the blocks end up in the order the gap names, and the result points at the first moved block'`, `'one undo puts any move back'`, `'a grip drop after the document changed mid-drag moves nothing'`, `'a drop with the find bar open ends the drag and moves nothing'` + 👁 §7.3 |
| 275 | The dragged block (or a heading's whole section) is dimmed with `.block-drag-source` from `dragstart` to `dragend`, and an edit mid-drag or the drop clears it. Left on, the dim stays on a block that is no longer being dragged | ✅ `test-editor-block-move.js` `'only the dragged block is marked, and only until the drag ends'`, `'a section marks every block in it'`, `'an edit mid-drag clears the mark'`, `'a drop clears the mark'` + 👁 §7.3 |
| 276 | After a drop the selection must land where the author can keep working: a caret at the start of a moved paragraph, a node selection on an embed, the caret in a Group's first text block or a section's heading, and typing afterwards is its own undo step, so one ⌘Z removes the typing and not the move | ✅ `test-editor-block-move.js` `'where a drop leaves the selection'` (6 tests) |
| 277 | The amber drop line sits on the gap nearest the pointer, is hidden over a gap that would not move the block, goes when the pointer leaves the editor or the drag ends, and only a grip drag draws it. The editor autoscrolls near its top and bottom edges and stops when the drag stops | ✅ `test-editor-block-move.js` `'the drop line and the gaps'` (6 tests), `'autoscroll and the grip tooltip'` (3 tests) + 👁 §7.3 (where the line lands needs layout) |
| 278 | A change bar marks a changed block, and a dash marks where a block was removed, in the right place: above everything for the first block, below for the last, one dash per separate removal, a replaced block a bar and no dash, but a body emptied of every block (one empty paragraph left) a dash and no bar. Two identical paragraphs must not hide a deletion. A move marks the block the author moved (grip or Move Block) with a "Moved" bar and leaves no dash; a block never moved is never marked as moved; moved and edited, in either order, is a plain bar with no dash; undo and redo give the same marks back; a dash means a saved block is gone, and a move or an edited neighbour never hides one (cpoteet/Quill#28) | ✅ `test-editor-change-bars.js` `'changedBlocks, where the marks fall'` (20 tests), `'moves through the editor'` (27 tests) + 👁 §7.29 |
| 279 | The marks draw to the right of the text column, name themselves after a delay on hover, stay quiet during a press-and-drag and on scroll, and are held while faded during typing. Under the insert and embed menus, the find bar, the table size menu and the inline image popover they are hidden and Move Block does nothing | ✅ `test-editor-change-bars.js` `'overlay behaviour'` (12 tests), `'every overlay hides the marks and blocks moves'` (5 tests) + 👁 §7.29 (placement needs layout) |
| 280 | The Continue Writing page must not lead with a WordPress draft whose `modified_gmt` is empty (it has no edit time to rank by) unless a stash gives it one, and a time ahead of the device clock reads as now, not as a future time | ✅ `MastheadLeadTests` `aDraftWithoutAModifiedTimeLeadsOnlyThroughItsStash`, `aClockAheadOfTheDeviceReadsAsNow` + 👁 §7.2 |
| 281 | A missed schedule is confirmed against WordPress once per schedule, and only for a post still `future`; a published or draft post is never a candidate. A fetch that fails (offline) must not be remembered as done, or the post is never marked missed until the schedule changes | ✅ `MastheadScheduledTests.onlyScheduledPostsCanBeMissed`, `MissedScheduleTests.eachPostIsFetchedOnce`, `aFailedFetchIsRetriedOnTheNextCall` + 👁 §7.2 |
| 282 | `currentUser()` must not fail because the second request (one post, for the `unfiltered_html` link) failed. It returns the user's ID with `canPostUnfilteredHTML` `nil`, so `currentUserID` is set and the masthead tells the user's drafts from other authors'. Before, the throw left the ID `nil` and every author's drafts counted as the user's. `nil` is unknown: `AppState.loadUnfilteredHTMLCapability` asks again on its next call | ✅ `WordPressClientTests.currentUserKeepsTheIDWhenThePostsCheckFails` |
| 283 | The reason WordPress gives for a rejected 400 is shown as plain text: tags removed, entities decoded, cut to 200 characters plus "…". A message with markup or a page of text must not reach the banner raw | ✅ `ErrorMessageTests.aRejectedRequestStripsMarkupAndShortensALongMessage`, `aRejectedRequestQuotesWordPresssOwnMessageAndDoesNotPointAtSettings` + 👁 §7.7 |
| 284 | A tag or category created elsewhere since the lists were cached comes back as `term_exists`. Creating it adopts the existing term (`GET` on its `term_id`) instead of failing the save; a `term_exists` without a `term_id` is thrown, not looked up | ✅ `WordPressClientTests` `createTagUsesTheExistingTermWhenWordPressSaysItExists`, `createCategoryUsesTheExistingTermWhenWordPressSaysItExists`, `createTagRethrowsTermExistsWithoutATermID` + 👁 §7.7 |
| 285 | Preview on a published, scheduled, pending or private post must not post an autosave: WordPress renders the permalink from the saved post, so the edits never showed and wp-admin later flagged the autosave as newer. Only a draft preview autosaves; the autosave request carries the authorized JSON payload and its failure is thrown | ✅ `PostEditorHelpersTests.previewOverwritesOnlyADraft`, `WordPressClientTests` `autosaveSendsTheAuthorizedJSONPayloadAndIgnoresTheReplyBody`, `autosaveFailureIsThrown` + 👁 §7.7 |
| 286 | Loading a post recorded the empty-to-loaded change as an undo step, so Undo was enabled on open and clicking it emptied the editor, and a switch kept the previous post's history. `window.setContent` resets the history; AI results pass `keepHistory` and stay undoable | ✅ `test-editor-bridge.js` `'a freshly loaded post has nothing to undo'`, `'loading another post drops the previous post's undo history'`, `'keepHistory lets a replacement inside the open post be undone'` + 👁 §7.3 |
| 287 | A click outside every text line is seated by `mousedown` and the click that follows must use that seat once: not twice, not after the document changed, and not for a press that landed on a line (WebKit's own click). The page gutter beside the column seats the caret at the nearest line, with Shift extending and a right-click left alone | ✅ `test-click-seat.js` `'the seat taken on mousedown is used by the click that follows'` (4 tests), `test-editor-keyboard.js` `'a press in the page gutter'` (7 tests) + 👁 §7.3 |
| 288 | ⌃⌘F is the system's full-screen shortcut on macOS 27 and must not open the find bar; ⌘F still does | ✅ `test-editor-keyboard.js` `'⌃⌘F is left to the system and does not open it'`, `'⌘F opens the find bar'` + 👁 §7.3 |
| 289 | The second toolbar row sits in the page flow, so showing or hiding it under a pressed pointer moved the post 34 px and WebKit's next mousemove turned a click into a drag or a cell selection. Row 2 now waits for the mouse button to come up (or the `dragend`, or 100 ms after a buttonless move) | ✅ `test-editor-block-settings.js` `'the second toolbar row waits for the mouse button to come up'` (4 tests) + 👁 §7.3 |
| 290 | A second Reset on an image changes no attribute and loads nothing, so W and H must not be blanked by the handler: the node view's `update()` and load listener fill them | ✅ `test-editor-keyboard.js` `'pressing Reset twice leaves the natural size in the W and H fields'` + 👁 §7.4 |
| 291 | The Paragraph/Heading menu opens on `mousedown`, so the click after choosing a style is not lost; the `click` that ends a mouse press must not toggle it back, a keyboard click (detail 0) still toggles, and the press is cancelled so the editor keeps focus | ✅ `test-editor-keyboard.js` `'the heading menu button'` (4 tests) + 👁 §7.3 (jsdom cannot press a real button) |
| 292 | Collapsing an accordion or Details from its header moved nothing out of the hidden panel, leaving a second caret bar; the caret now goes to the title. The default-tab control works with the caret in a tab title, and tolerates a title with no panel. Details seats the caret in its summary, and from a summary adds a sibling | ✅ `test-editor-containers.js` `'collapsing an item from its header moves a caret in its panel up to the title'`, `'the caret lands in the empty summary'`, `'inserting Details from a summary adds a sibling block and seats the caret in its summary'`; `test-editor-block-settings.js` `'the control is on in a tab title, for the tab the title belongs to'`, `'pressing it with the caret in the second tab title writes that index'`, `'a tab title with no panel behind it neither throws nor offers the control'` + 👁 §7.23 |
| 293 | Changing an image style (Rounded) deselected the image, closing its handles and size popover | ✅ `test-editor-block-settings.js` `'the image stays selected through a style change, so its toolbar and popover stay'` + 👁 §7.4 |
| 294 | Find… , Paste as Markdown and Move Block Up/Down are disabled while no editor is mounted (Media, or no selection); a command left enabled has a trigger only the editor resets, which then sticks | ✅ `AppStateEditorMountedTests` (3 tests) + 👁 §7.27 |
| 295 | The main window's position and the sidebar width must survive a reboot (`id: "main"` on the `WindowGroup`), and the About window must open centred, sized to its content before `center()` | 👁 §7.13 (needs a reboot and a real window; see `docs/platform-workarounds.md`) |
| 296 | The selected media filter draws amber, not grey: choosing a filter gives the sidebar list first responder, only while Media is showing, so a background upload that resets the filter cannot pull focus from the editor | 👁 §7.26 |
| 297 | A connected site's `site_icon_url` was fetched from any scheme and host at any size and stored whole in `site_profiles.json`. `loadIconData` now takes https (or loopback http) only, up to 2 MB | ✅ `SiteDiscoveryTests.loadIconDataRefusesPlainHTTPExceptOnALocalHost` + `loadIconDataRefusesAnOversizedIcon` |
| 298 | A class in a block comment's `className` but not on the element came back on every save, because the comment won on parse: deleting `callout` from an `<h2>` in code view (or a comment an outside tool wrote) put it back on the heading. `classNameFromMarkup` keeps only the classes the element still carries | ✅ `test-editor-block-settings.js` `'the markup decides which classes a block keeps'` (7 tests) |
| 299 | A save made after a code-view edit sent the textarea itself: `formatHTML`'s blank lines, and no `className` in the comment for a class added to an element, which Gutenberg flags as invalid. `flushContent` now parses a code-view edit into the document and returns `toWordPressHTML`'s output, exit does the same, and `_rawHTML` is cleared so later saves serialize the document | ✅ `test-editor-bridge.js` `'a code-view edit saves what Quill writes'` (6 tests) |
| 300 | A class added to an element whose comment already had a `className` stayed out of the comment (`supportAttrs` writes one only when the comment has none). `classNameFromMarkup` adds the element's custom classes too, except on the four figure blocks that rebuild their root (`RAW_ATTRS_EXEMPT`), whose `size-*` and theme classes are not `className` | ✅ `test-editor-block-settings.js` `'a class added beside an existing className joins it in the comment'` |
| 301 | A list pasted at the start of the first column replaced that column, and Backspace or Delete at a column edge merged two columns or turned the next paragraph into a column. `columnBlock` and `columnsBlock` are `isolating` | ✅ `test-editor-containers.js` `'column boundaries'` (3 tests) |
| 302 | Multi-line plain text or HTML blocks pasted into a tab label, button, details summary, accordion heading, quote citation or image caption split the block holding it (a tabs block became two around a stray paragraph). `_pasteMustBeInline()` makes both clipboard hooks flatten the paste to one line there, as in a footnote | ✅ `test-editor-paste.js` `'paste into a title, label or caption stays on one line'` (13 tests) |
| 303 | Backspace or Delete at a Group's edge unwrapped it (losing its layout and settings), merged two Groups or pulled the next paragraph in, and a list pasted into a Group holding only an empty paragraph replaced it. `groupBlock` is `isolating` | ✅ `test-editor-containers.js` `'group boundaries'` (3 tests), `test-editor-paste.js` `'a Group holding only an empty paragraph gets the list inside it'` |
| 304 | One Backspace or Delete next to an image deleted it and moved its caption into the neighbouring text (a paragraph, heading or button), even with an empty caption. The image node is `isolating`, so the key selects the image from outside and does nothing from the caption (cpoteet/Quill#24, bug 2) | ✅ `test-editor-containers.js` `'one Backspace or Delete beside an image never deletes it or moves its caption'` + 👁 WebKit |
| 305 | Backspace at the start of a lone button, or Delete before it, joined its label into the block before (a hidden tab panel, a paragraph) and dropped its link. `buttonsBlock` is `isolating`; an empty button still gives way on Backspace (cpoteet/Quill#24, bug 3) | ✅ `test-editor-containers.js` `'a button keeps its label and link at either edge, whatever sits beside it'`, `'Backspace in an empty button still removes it, and the Buttons block with the last one'` + 👁 WebKit |
| 306 | Enter in a tab title added a title with no panel, and Backspace or Delete at a title or panel edge merged two titles or two panels, or selected the whole title list or panels for the next keystroke to replace. Enter in a title does nothing, `tabPanel` and `accordionPanel` are `isolating`, and `TextblockEdges` stops joins at title, summary and heading edges (cpoteet/Quill#24, bug 4) | ✅ `test-editor-containers.js` `'no key at a tab title or tab panel edge changes how many titles and panels there are'`, `'an accordion heading and a details summary keep their text at either edge'` + 👁 WebKit |
| 307 | A key at an isolating edge that nothing handles falls through to WebKit's own Backspace or Delete, which edits the DOM across the boundary. `IsolatedEdgeKeys` (priority 1) consumes it | ✅ `test-editor-containers.js` edge tests assert `defaultPrevented` |
| 308 | Backspace at the start of an image caption lost the caret and the next keystrokes, and the second toolbar row showed button controls with the caret in a caption: each caption was its own editing host (`-webkit-user-modify`), so ProseMirror lost focus tracking (cpoteet/Quill#24, bugs 8 and 9) | ✅ `test-editor-keyboard.js` `'a caption is part of the editor, not an editing host of its own'` + 👁 WebKit (selection readout, 2026-11-13) |
| 309 | Clicking a footnote's number did nothing; it now puts the caret after its marker, as the ↩ does (cpoteet/Quill#24, bug 7) | ✅ `test-editor-footnotes.js` `'a press on a footnote number puts the caret after its marker, a press on the note does not'` + 👁 §7.20 |
| 310 | With several table cells selected, the context menu greyed out Cut and Copy. Cancelling `beforecopy`/`beforecut` while a cell selection has focus tells WebKit the page handles them (cpoteet/Quill#24, bug 15) | ✅ `test-editor-containers.js` `'a cell selection enables Cut and Copy; a caret leaves them alone'` + 👁 WebKit (menu Copy, then paste) |
| 311 | ⌘⌥0–⌘⌥6 in a footnote emptied the note (cpoteet/Quill#24, bug 1) | ✅ `test-editor-keyboard.js` `'⌘⌥0 to ⌘⌥6 in a footnote leave the note alone'` + 👁 §7.20 |
| 312 | Block Markdown rules fired in one-line blocks: `---` split the footnotes list (bug 11), Tabs, Buttons, Accordion and Details blocks around a rule, `![a](b.png)` split them around an image, and `# `, `> ` or three backticks in a caption replaced the image | ✅ `test-editor-keyboard.js` `'block Markdown rules never fire in a title, button, caption or citation'`, `'markdown input rules give the same document in every context'` + 👁 WebKit |
| 313 | Enter on an empty last line of a quote (and any container) put the caret at the start of the next block, so typing went into a heading or code block. It lands in a new empty line after the container (cpoteet/Quill#24, bug 5) | ✅ `test-editor-containers.js` `'Enter on an empty last line leaves the container for a new line, never the block after it'` + 👁 §7.3 |
| 314 | Backspace in an empty cite removed it and left the caret after the quote (cpoteet/Quill#24, bug 6) | ✅ `test-editor-keyboard.js` `'Backspace in an empty cite removes it and leaves the caret at the end of the quote'` + 👁 §7.3 |
| 315 | Backspace at the start of a paragraph after a quote with a cite joined it into the cite, and the cite's own edges joined the quote text or the next paragraph (cpoteet/Quill#24, bug 10) | ✅ `test-editor-keyboard.js` `'Backspace at the start of a paragraph after a quote with a citation, then typing'`, `'a citation keeps its text at either edge'` + 👁 §7.3 |
| 316 | Once the caption stopped being its own editing host, → or ↓ into an image could leave WebKit's caret beside the frame, where typed text was drawn but never saved. The caret is moved into the caption | ✅ `test-editor-keyboard.js` `'a caret WebKit leaves beside the image frame is moved into the caption'` + 👁 WebKit |
| 317 | A copied marker pasted into the same post kept its id: two markers, two `-link` anchors and two meta entries shared one id, and both links went to one note (cpoteet/Quill#25). `FootnoteSync` renames each marker a paste or drop brought in whose id is taken, and copies the note. The same pass now keeps one footnotes list when a paste brings a second (⌘A, ⌘C, ⌘V), drops a marker pasted into a note, and gives a cut marker its note back when it is pasted (`_removedFootnotes`) | ✅ `test-editor-footnotes.js` `'copying and pasting a footnote marker'` (11 tests) + the paste harness's `quill` mode in real WebKit |
| 318 | Paste as Markdown with the caret in a quote citation split the quote, and in an image caption split or replaced the image (cpoteet/Quill#27, item 1). `_blockInsertDepth` puts every block insert from a citation after its quote or pullquote, and from a caption after the image | ✅ `test-editor-containers.js` `'block inserts from a container title'` (citation, pullquote citation and caption hosts) |
| 319 | One line of HTML pasted into a title, citation, caption or footnote lost its edge spaces: ` by ` went in as `by`, `&nbsp;` included (cpoteet/Quill#27, item 2). `cleanPastedHTML`'s trim, the flatten's trim and ProseMirror's parser each dropped them; `_pastedEdgeSpaces` records them before the parse and `_withEdgeSpaces` puts them back | ✅ `test-editor-paste.js` `'paste into a title, label or caption stays on one line'` (8 tests), `test-editor.js` `'cleanPastedHTML edges'` (3 tests, the `keepEdges` trim) + real WebKit via the paste harness |
| 320 | The same edge spaces were lost in a body paste of one line of HTML, and in real WebKit the leading space of `<span> by </span>` never reached the page. Inline-only body pastes now get their edges put back too, and a one-line paste whose plain text matches the HTML takes its edge spaces from the plain text as well (cpoteet/Quill#27) | ✅ `test-editor-paste.js` `'one line of HTML pasted mid-paragraph keeps its edge spaces'` (3 tests) and `'a leading space WebKit dropped from the HTML comes back from the plain text'` + real WebKit via the paste harness |
| 321 | Plain-text lettered and roman lists pasted as paragraphs. They now paste as core writes them: `list-style-type` plus the delimiter's `type` (cpoteet/Quill#27, item 3) | ✅ `test-editor-paste.js` `'a lettered or roman list pastes as core writes one, and passes WordPress\'s validator'` + real WebKit via the paste harness |
| 322 | The real-WebKit paste harness lost its first case: WebKit had not yet registered the web view as focused, so the editor's `focus()` did nothing and the paste went to the body (cpoteet/Quill#27, item 5). The harness waits for `view.hasFocus()` before the first case | ✅ a harness run whose first case is `hello` saves it |
| 323 | A lettered or roman list, loaded or pasted, showed 1, 2, 3 in the editor while it saved correctly: its `style` rides as `data-quill-style`, which is never drawn. CSS on `ol[data-quill-style*="lower-alpha"]` and the other three types draws it | ✅ `test-editor-paste.js` `'a lettered or roman list pastes as core writes one, …'` (computed `list-style-type`) + checked in the app |
| 324 | A block after the footnotes list saved with the delimiter glued to its opening comment (`<!-- wp:footnotes /--><!-- wp:paragraph -->`), so Gutenberg's first save of the post rewrote the spacing. `extractFootnotes` writes core's blank line after the delimiter when a block follows | ✅ `test-editor.js` `'a block after the list is separated from the delimiter like any block'` |
| 325 | Preformatted and Pullquote in the + menu converted the block under the caret, so an H2 became a pre or was wrapped into a pullquote, where the block editor's inserter adds a new block. Both go through `_insertContainer` now (`window.insertPreformatted`, `window.insertPullquote`) | ✅ `test-editor-containers.js` `'insert menu'` (6 tests) and both added to `'block inserts from a container title'` / `'from a table cell'` + 👁 §7.23 |
| 326 | A block inserted from the + menu or toolbar with the caret in the middle of a paragraph, heading or preformatted block split it in two around the new block, and from the start of a line put the block before it. `_blockInsertDepth` now returns the textblock holding the caret whenever it has text, so `_blockInsertChain` adds the block after it; Custom HTML's own insert does the same. Paste as Markdown still lands at the caret | ✅ `test-editor-containers.js` `'block inserts from the middle of text'` (52 tests), `test-editor-preservation.js` `'inserted from the middle of a paragraph, the card goes after it …'` + 👁 §7.23 |
| 327 | A block inserted with the caret in a pullquote's text (Preformatted, Table, Columns, …) landed inside the pullquote, which core/pullquote cannot hold (one rich-text value and a citation, no inner blocks). `_blockInsertDepth` treats the whole pullquote as the container, as it already did from its citation, and the schema is `paragraph+ cite?`. A pullquote saved with a block inside before this loads as a card (`holdsBlockItCannotOpen`), since the narrower node would push the block out and turn its citation into a paragraph | ✅ `test-editor-containers.js` `'block inserts from a container title'` (26 `pullquoteText` tests), `'a pullquote holds only paragraphs and an optional cite'`, `'a pullquote an older Quill saved with a block inside keeps its bytes through an edit'`; `test-block-serializer.js` `'blockNeedsWrapping'` (4 pullquote tests) |
| 328 | A block inserted from a list item (Image, Table, Preformatted, Columns, …) landed inside the `<li>`. WordPress's validator accepts that, but core/list-item allows only a nested list, so its inserter never puts a block there, and anything but an image became part of the item's rich text. `_blockInsertDepth` now returns the outermost list (`_outerListDepth`); Paste as Markdown that is only lists still nests in the item | ✅ `test-editor-containers.js` `'block inserts from a list item'` (76 tests), `test-editor-keyboard.js` `'from a list item the image and its paragraph go after the list'` |
| 329 | The Quote button did nothing with the caret in a pullquote's text or a list item, and wrapped a pullquote whole in a quote from its citation: it is a `wrapIn`, and neither a `paragraph+ cite?` pullquote nor a list item can hold a quote. It now does WordPress's Transform to Quote: a pullquote converts to a quote keeping its paragraphs, citation, `align`, `anchor`, `fontSize` and `style`; a list goes inside a new quote. Toggling a quote off lifts the whole quote, so a quoted list comes back out | ✅ `test-editor-containers.js` `'the Quote button transforms the way WordPress does'` (25 tests, against core's own transform) + 👁 §7.3 |
| 330 | Backspace at the start of a heading, Preformatted or code block right after a pullquote with a citation split the pullquote in two around the line: `_intoQuoteBeforeCite` inserted the line whole before the `cite`, and a `paragraph+ cite?` pullquote cannot hold it, so ProseMirror closed the pullquote around it. The line now joins as a paragraph whenever `canReplaceWith` refuses its type (`_asParagraph`; a code block's newlines become `<br>`), as it does with no citation | ✅ `test-editor-keyboard.js` `'Backspace at the start of a heading, preformatted or code block after a pullquote with a citation'`, `'Backspace at the start of a paragraph after a pullquote with a citation, then typing'` + 👁 §7.3 |
| 331 | An edit in code view marked the wrong blocks: the reparse is one whole-document `setContent`, which the `movedBlocks` plugin mapped as the first block edited in place, and no new baseline follows a code-view edit, so the new first block kept the old first block's origin and the marks fell on blocks the edit never touched. `mapMovedBlocks` does not map a step that replaces the whole document: each block takes the entry its node last had, and a new one is paired by HTML, so the reparse and its undo both land right | ✅ `test-editor-change-bars.js` `'an edit in code view marks only what it changed'`, `'undoing a code-view edit marks only the edit made before it'` + 👁 §7.29 |
| 332 | Text dropped from another app was shaped by the caret, not the drop point: ProseMirror runs the clipboard hooks for a drop, but Quill's hooks read the selection, which a drop leaves where it was. With the caret in the body, a drop into a tab title split the Tabs block; with the caret in a title, a drop into the body was flattened to one line. `_recordDropContext` records the drop point before ProseMirror's handler runs, and the hooks read it through `_pasteContext()`; the empty-line replace, list-item, table-cell and footnote checks follow the drop point too, and the point is forgotten once the drop is over | ✅ `test-editor-paste.js` `'a drop is shaped by where it lands, not by the caret'` (10 tests) + real-WebKit drop probe (the first four cases) + 👁 §7.28 |
| 333 | One block that leaves an `<a>` or `<b>` open passed it to every block after it: the post is one HTML parse, so a paragraph with an unclosed link made the next heading, paragraph and list item links, and the first edit saved them that way on WordPress (code view the same). `closeLeakingTags` closes the tag at the end of each modeled block's own markup before `_wrapIncoming` (containers too since row 344); preserved blocks keep their bytes, and an unedited post saves byte for byte | ✅ `test-editor-bridge.js` `'an unclosed inline tag stays inside its own block'`, `'leakingTagClosers and closeLeakingTags, exactly'` + `settings-unclosed-tag.html` / `.saved` in both corpora + 👁 `--check-fixtures` |
| 334 | Undoing a code-view parse that lost a block left its "Saving this post would delete content" banner up, and Swift then held every later edit back from autosave and the flush on a post switch or quit. The documents on either side of the parse remember their own alarm (`_riskSides`, every such parse since the load: row 343), so undo clears it and redo raises it again. The banner now says "from the post", not "from the published post" | ✅ `test-editor-preservation.js` `'undoing a code-view parse takes its alarm back'`, `BlockRiskAlarmTests` + 👁 WebKit (typing after the undo reached SQLite on a switch) |
| 335 | Backspace at the start of a line after a separator, embed or preserved block, or Delete at the end of a line before one, deleted the whole block in one keystroke (ProseMirror's join deletes an atom outright). It now selects the block, and a second key deletes it; on Backspace a nested first line (list item, quote) still lifts out, and on Delete the block is selected from a container's last line too (row 351). Typing with a preserved block selected replaced it; it now starts a paragraph after it | ✅ `test-editor-keyboard.js` `'Backspace and Delete beside a block with no text select it first'` + 👁 WebKit |
| 336 | A selection dragged or ⇧↓-extended to the start of the next line ends inside the next block; a paste over it joined that block into the last pasted one (a code block became list text, and Tiptap's paste rules bolded its literal `**stars**`). `_trimSelectionOffNextBlock` pulls the selection back to the end of the line before, or to just after a separator or preserved block selected before it (row 347), for ⌘V and Paste as Markdown | ✅ `test-editor-paste.js` `'a paste over a selection that ends at the start of the next block'` + 👁 real-WebKit paste harness |
| 337 | Blocks pasted into a table cell went in as blocks (a heading, paragraphs and a list inside `<td>`, or a nested table). HTML paste and Paste as Markdown into a cell now write lines with `<br>`, through the same `flattenPastedCells` a pasted table's own cells use (with captions, summaries and images as lines since row 348); a table on its own (copied cells) still fills the grid (from Paste as Markdown too since row 350), and a table with text around it becomes text | ✅ `test-editor-paste.js` `'blocks pasted into a table cell become lines'` + 👁 real-WebKit paste harness |
| 338 | Paste as Markdown: a raw HTML block that left a `<b>` open bolded every block after it, and Markdown landing on an empty line after text left that line empty above the paste. Each block of raw HTML is closed off on its own (`walkTokens`), and the empty line is replaced | ✅ `test-editor-paste.js` `'raw HTML with an unclosed tag replaces the empty line and bolds nothing after it'` + 👁 WebKit |
| 339 | Pasting several lines into the title kept them, newlines and all (a whole article became a 394 KB title). `TitleTextField` joins pasted lines with one space, as the editor does for its own titles and captions | ✅ `TitleTextFieldTests` (`singleLine`), `TitleTextFieldCoordinatorTests` (the delegate check, through a real text view) + 👁 WebKit + §7.28 |
| 340 | A Details block's "closed on the site" label ran over a long summary in a narrow column; the summary keeps room for it | 👁 WebKit |
| 341 | A block Markdown rule typed in a table cell (`- `, `> `, `# `, `1. `, ```` ``` ````, `---`, `![]()`) put a list, quote, heading, code block, rule or image inside the cell, a shape core's rich-text cells cannot hold. `_noBlockRulesInLines` now also stands down in a cell; inline rules (`**bold**`, `` `code` ``) still apply | ✅ `test-editor-keyboard.js` `'block Markdown rules never fire in a table cell, and inline ones still do'` + 👁 WebKit + §7.25 |
| 342 | Deleting a post that was already trashed outside Quill (still listed until a refresh) showed "Delete Failed — The request didn't go through (HTTP 410)" and left the row. WordPress's 410 `rest_already_trashed` means the post is already where the delete sends it, so `trashPost`/`trashPage` treat it as done and the row goes | ✅ `WordPressClientTests` `trashPostTreatsAlreadyTrashedAsDone` + 👁 §7.10 |
| 343 | Row 334's fix kept only the last code-view parse's two sides: a second code-view session that raised the same alarm recorded nothing and forgot the first, so undoing past both left the banner up and Swift again held back autosave. `_riskSides` keeps the (doc, names) records of every code-view parse since the load: the document each parse leaves, and the one before it when the two differ (newest record of a document wins, so a parse that changes nothing visible supersedes an older clean record of that document; capped at `RISK_SIDES_KEPT`, cleared when a post loads), and `_followingRisk` keeps `_followRiskStep` out of the parse's own `setContent` | ✅ `test-editor-preservation.js` `'two code-view sessions with the same alarm, both undone, clear it'`, `'a later parse that changes nothing visible is not cleared by an earlier clean record'`, `'an edit after the parse, undone along with the parse, clears the alarm'` + 👁 §7.22 |
| 344 | Row 333's fix closed only modeled leaf blocks, so a tag left open in a container's own markup (a quote citation, a Details summary, a list item's text around its nested list) still leaked into every block after the container, and an unmodeled block nested in a modeled container was skipped. `closeLeakingTags` now closes a container's own leak at the container's own end, after its inner blocks are closed at theirs, and closes a nested unmodeled block's leak just after its closing delimiter, never inside its bytes | ✅ `test-editor-bridge.js` `'leakingTagClosers and closeLeakingTags, exactly'` (12 tests, exact strings), `'a block Quill preserves inside a container keeps its inner markup untouched'` + 👁 §7.3 |
| 345 | Row 335's select-first must not change the keys around it: Backspace or Delete on an *empty* line beside a separator still removes the line and selects the separator (selecting first would leave the empty line behind), the second Delete before a separator does not join the lines either side, and typing over a selected separator still replaces it (only a preserved block is protected) | ✅ `test-editor-keyboard.js` `'Backspace or Delete on an empty line beside a separator removes the line and selects the separator'`, `'typing over a selected separator still replaces it, as before'`, `'Delete before a separator selects it, and a second Delete deletes it without joining the lines'` + 👁 §7.3 |
| 346 | Row 338's empty-line replace for Paste as Markdown must happen in place: on an empty line inside a Quote or Group the blocks stay inside it, from an empty list item they go after the list, and in a table cell they become lines | ✅ `test-editor-paste.js` `'an empty line inside a Quote or Group is replaced inside it'`, `'Markdown on an empty line in a list item goes after the list, and in a table cell becomes lines'` + 👁 §7.28 |
| 347 | Row 336's trim pulled the selection back to the last line wholly inside it, so a separator or preserved block selected just before the next line was left out of what the paste replaced and survived it. `_trimSelectionOffNextBlock` now ends after any block atom inside the selection | ✅ `test-editor-paste.js` `'a separator inside the selection is replaced, and the next block still left alone'`, `'a preserved block inside the selection is replaced too'`, `'a separator before the selection starts is not reached'` + 👁 §7.28 |
| 348 | Row 337's cell flatten treated only block tags as lines: a pasted figure's caption joined the line before it and its image went into the cell as an image block, and a Details summary ran into its body. `CELL_LINE_TAGS` (`PASTE_BLOCK_TAGS` plus `FIGCAPTION`, `SUMMARY`, `DT`, `DD`) makes each a line, and `_asCellLines` turns each image into its alt text before flattening, as `cleanPastedHTML` does for an image already in a pasted cell | ✅ `test-editor-paste.js` `'a figure with a caption becomes its caption line, with no image block in the cell'`, `'an image with alt text in a pasted figure keeps the alt as text'`, `'a Details block becomes its summary line and its body'` + 👁 §7.28 |
| 349 | Text beside a block in a paste became a Quote's citation: a root-level inline run after a block was left bare for ProseMirror to wrap, and inside a Quote the first textblock it fits after a block is `cite`, so the text became the citation and every block after it was pushed out of the quote. Hit ⌘V (`<p>one</p>tail` into a quote) and Paste as Markdown (`<div>raw</div> after`, which marked leaves beside the raw block). `wrapLooseRootRuns` in `cleanPastedHTML` (after `flattenPastedDivs`, before `hoistBlockImages`) wraps each root-level run after a block (`PASTE_ROOT_BLOCK_TAGS`) that holds text in a `<p>`; text before the first block, a paste with no block, and a run with no text (a lone `<picture>`) are left alone. Such a run loses its leading space, which save trims anyway. Two follow-ups from review: a `<picture>` is itself a boundary, or a run holding a picture, an image and text was wrapped and the picture dropped; and the pass does not run for a destination the paste is flattened into (title, citation, caption, footnote: `cleanPastedHTML`'s `inline` option), where the wrapped run's trailing space was read as layout and lost. A third, the root of both image losses: `hoistBlockImages` dropped any piece of a paragraph with no text, so an image inside `<b>` or `<picture>` beside a hoisted image went with it (on HEAD too, for a pasted `<p>`); such a piece's images are now hoisted out on their own, each with its link. A fourth: a comment ends a run, so text after a pasted player (`<p>a</p><video>tail`) becomes a `<p>` after the player's `<!-- /wp:video -->`, not one that swallows the closing delimiter and leaves the saved post's delimiters unpaired | ✅ `test-editor-paste.js` `'text beside a block in a paste is a paragraph of its own'` (12 tests, among them `'an image hoisted out of a piece with no text keeps the link around it'` and `'text after a pasted player becomes a paragraph after the player\'s closing delimiter'`), `'text beside raw HTML in a Quote is a paragraph in the quote, not its citation'`, `'an empty line inside a Quote or Group is replaced inside it'`; `test-editor-paste-sources.js` `web-images` capture (the `<picture>` case) + 👁 real-WebKit paste harness + §7.28 |
| 350 | A Markdown table pasted with Paste as Markdown into a table cell nested a table in the cell: `insertMarkdown` inserts with `insertContent`, and only ProseMirror's paste path (the tables plugin's `handlePaste`) fills the grid from the caret's cell, so row 337's "a table on its own fills the grid" held for ⌘V only. In a cell, when the cleaned HTML is only tables, `insertMarkdown` sets `_pasteIsOwnHTML` and sends it through `view.pasteHTML(clean, new Event('paste'))`, an event with no clipboard, so Quill's `handlePaste` returns false and the table plugin fills the grid, as an HTML paste of the same table does | ✅ `test-editor-paste.js` `'a Markdown table pasted into a cell fills the grid, as the same table pasted as HTML does'` (empty and non-empty cell, compared with the HTML paste) + 👁 §7.28 |
| 351 | Delete at the end of a quote's or list item's last line before a separator pulled the separator into the container: row 335's depth guard was meant for Backspace, where a first quote line or list item after a separator lifts out, but on Delete there is nothing to lift, so the guard let ProseMirror's join move the separator in. The guard is now in `_edgeBackspace` only; Delete selects the separator from the last line of a quote or list item, and a second Delete removes it, outside the container. A Group is isolating, so Delete never crosses its edge and the separator after it is left alone. Delete at the end of a quote line that is not its last still joins the next line | ✅ `test-editor-keyboard.js` `'Delete at the end of a quote or list item before a separator selects it, and the second deletes it, outside'`, `'Delete at the end of a quote line that is not its last still joins the next line'`, `'Delete at the end of a Group’s last line leaves the separator after it alone'` + 👁 §7.3 |
| 352 | Link search never listed a category or tag: the term request asked for subtype `tag`, which WordPress rejects with a 400 (term subtypes are taxonomy names), and the 400 was swallowed as a partial result; a term result also carries its taxonomy in `type` with no `subtype`, which the search item required, so every term failed to decode too. `searchLinks` now asks for `category,post_tag` and maps a term by its `type` | ✅ `WordPressClientTests` `searchLinksReturnsMergedResults` (its mock rejects any term subtype but `category`/`post_tag`, as WordPress does), `searchLinksPostTagTaxonomyMapsToTagType`, `searchLinksUnknownTermTypeFallsToCategory` + 👁 §7.5 |
| 353 | An image had no ✕ and no ⇧⌘⌫, and Esc landed on whatever textblock followed the block it left: from one image's caption into the next image's caption, from an image in a quote into the citation, and from a container into an image's caption after it. The image is in `DELETABLE_BLOCKS` (reached selected, or from its caption), and Esc reuses only an ordinary textblock, putting a new paragraph in front of anything in `_LINE_TEXTBLOCKS` | ✅ `test-editor-containers.js` `'an image'` (8 tests) + 👁 §7.4 |
| 354 | A message the page posts (`messageHandlers.<name>`) but `EditorView` never registers, or `EditorCoordinator` has no `case` for, silently goes nowhere while every jsdom suite passes, because the suites stub every handler (`outlineChanged`, say) | ✅ `EditorCoordinatorTests.everyHandlerThePagePostsToIsRegisteredAndHandled` (reads `Resources/*.html` and `*.js`, `EditorView.swift` and `EditorCoordinator.swift`) |
| 355 | The grip's drop (`_dropGripDrag`) is a third move path beside ⌃⌘↑/↓ and the Outline's own moves: without `_outlineFlush` an insertion still inside the 250ms throttle reaches Swift after the move, and without `_outlineMoved` the drop posts no `moved`, so the selected Outline row's ID follows the wrong block | ✅ `test-editor-outline.js` `'a grip drop posts the pending edit first, then the move with moved'` + 👁 §7.3 |
| 356 | `moveFromOutline` takes indexes from Swift, so anything outside the page's own list must be refused with a repost and no change: the unlisted generated paragraph after a final table, a gap past `movableCount`, a negative or past-the-end index, a non-integer | ✅ `test-editor-outline.js` `'moveFromOutline refuses the unlisted generated paragraph and indexes outside the post'` |
| 357 | A drop below the Outline's last row must land past the generated paragraph after a final table, which the Outline does not list: Swift sends gap `movableCount`, not the row count, and the editor puts the block after the table with no stray empty paragraph between | ✅ `OutlineModelTests.aDropBelowTheLastRowGoesPastTheUnlistedGeneratedParagraph` (the gap Swift sends) + `test-editor-outline.js` `'a drop below the last row lands past a final table and leaves no stray paragraph'` (what the editor does with it) + 👁 §7.3 |
| 358 | The Outline's current-row bar must come back after a post loads: Swift resets its current row and calls `setOutlineActive(true)` on the open pane, and `setContent` clears `_outlineCurrentSent`, so the caret's row is sent again even when its index is the one already sent | ✅ `test-editor-outline.js` `'reopening the feed sends the caret\'s row again, even when it has not changed'`, `'setContent while active posts even when the new post looks the same'` |
| 359 | ⌃⌘O to open, close and reopen the Outline left the reopened pane without list focus: the View menu still read Show Outline and the next ⌃⌘O focused the list instead of closing it. `OutlinePanel` read the focus request against the rows left from the close, then `onChange(of: inspectorPane)`'s `resetOutline()` removed that `List`. `toggleOutline`'s `.open` now calls `resetOutline()` before raising `outlineFocusRequested` | 👁 §7.3 (SwiftUI focus; no unit seam) |
| 360 | `revealTopLevel` (a click or Return on an Outline row) takes an index from Swift, so one outside the movable blocks (-1, `movableCount`, 1.5, a string) must leave the caret alone; `focusEditor: true` places the caret and focuses the editor | ✅ `test-editor-outline.js` `'revealTopLevel ignores an index outside the movable blocks, and focusEditor focuses'` + 👁 §7.3 |
| 361 | When the Outline matches rows by (kind, level, title), with no move to follow, two rows that read the same (two separators) must each take a different previous row, or the `List` gets a duplicate ID | ✅ `OutlineModelTests.repeatedRowsEachKeepTheirOwnIDWhenMatchedByTitle` |
| 362 | ⌘Z and Edit → Undo did nothing with keyboard focus in the Outline list (the menu item was greyed out): Undo is the editor page's own history, and the list is not in the web view's responder chain. The list now answers `undo:` / `redo:` with `.onCommand`, calling `window.undoFromOutline`, enabled from the page's `historyChanged` message (run log 2026-12-06, issue 1) | ✅ `test-editor-outline.js` `'undoFromOutline undoes and redoes a move without focusing the editor'`, `'undoFromOutline returns false with nothing to undo, and refuses in code view'`, `'undoFromOutline still undoes with the find bar open'`, `'historyChanged posts whether undo and redo can run, only when that changes'` + `EditorCoordinatorBridgeTests.historyChangedMessageReachesTheCallback` + 👁 §7.3 |
| 363 | Undoing a move of a section past a same-shaped one (H2 and a paragraph each) moved the Outline's selection to the other heading: an undo sends no `moved`, and `OutlineGeometry.rows` kept IDs by position whenever the (kind, level) sequence matched. Position is now used only when at most one title changed (typing); otherwise rows match by title | ✅ `OutlineModelTests.undoingASwapOfSameShapedSectionsKeepsEachRowOnItsBlock` (and `rowIDsSurviveATextEdit` for typing) |
| 364 | A selected Outline row is cleared once the caret is in another block with the list unfocused (2026-12-06). `outlineCurrent` was posted at once but the rows only after the 250 ms throttle, so Return at a paragraph's start paired the paragraph's new index with its old row and cleared a selection the caret had never left. An index into a document Swift has no rows for now waits for that post | ✅ `test-editor-outline.js` `'an index into an edited document waits for the post with its rows'` + `OutlineModelTests.aCaretMoveInTheEditorClearsAStaleSelection` (found by Codex review) |
| 365 | Undoing a swap of two same-looking blocks (two captionless images) posted no snapshot, since the rows read the same, so a delete or move computed before the undo kept its rev and landed on the other image; and undoing a pane delete gave the restored image the surviving one's row ID, and its selection, by title (Codex review, 2026-12-06). The editor now records each move and pane delete by the documents on either side, and an undo or redo that lands on one posts a new rev with the reverse `moved` or `inserted` (`_outlineReplayed`) | ✅ `test-editor-outline.js` `'undoing a swap of two same-looking blocks posts the reverse move and refuses the pre-undo rev'`, `'undoing a pane delete posts the rows it brings back, and redoing it posts the delete'` + `OutlineModelTests.undoingADeleteKeepsTheSelectionOnTheSurvivingRow` |
| 366 | An empty paragraph with attributes (an anchor) straight after a final table, gallery, embed, passthrough or separator was taken for the generated trailing paragraph: left out of the Outline, and stripped on save with its anchor (cpoteet/Quill#35). `generatedTrailingIndex` and the save strip both require a bare paragraph now | ✅ `test-editor.js` `'keeps an empty paragraph with an anchor after a table (#35)'`, `test-editor-block-move.js` `'an anchored empty paragraph after a final table is not treated as generated (#35)'`, `test-editor-outline.js` `'blocksSnapshot lists an anchored empty paragraph left after a final table by Delete Block (#35)'` |
| 367 | Row 365's fix posted an undo from the pane only through the 250 ms throttle, so a ⌫ or ⌃⌘↑ pressed in the list within that window, after undoing a swap of two same-looking blocks, was accepted against the pre-undo rows and rev and acted on the other block (and the delete's own post cancelled the pending timer, so the undo's mapping was never sent). `window.undoFromOutline` now posts the snapshot, with the undo's `moved`/`inserted` and a new rev, straight after a successful undo or redo, through a direct `_outlinePost(false)`: `_outlineFlush()` would find no timer, since Tiptap's `update` has not fired when the command returns (wrap-up review, 2026-12-08) | ✅ `test-editor-outline.js` `'an undo from the pane posts its mapping at once, so a delete sent straight after it at the old rev is refused'` + 👁 §7.3 (Outline: undo and redo from the list) |
| 368 | Evaluate's post text ended an `<img>` tag at the first `>`, so an alt text holding `>` or `<` was cut short and the rest of the tag leaked into the text Claude reads. `EvaluationPrompts.postText`'s tag pattern now consumes a quoted attribute value whole (wrap-up review, 2026-12-08) | ✅ `EvaluationPromptsTests.postTextReadsAnAltHoldingAngleBrackets` (and `postTextReadsAltInAnyCaseAndUnquoted` for upper-case and unquoted attributes) |
| 369 | Evaluate read a Tabs block's labels run together ("Day 1Day 2Day 3") as a stray line, and a captionless gallery under a heading as an empty section. `postText` writes each label as a `[Tab]` line before its panel and each block image as `[Image: alt]`, only for the exact `wp-block-tabs` class (a look-alike class marks its labels where they stand), and leaves an image inside a tab label or a caption unmarked; the review and fact-check prompts name every marker `postText` writes and say alt text is not the post's text | ✅ `EvaluationPromptsTests` `postTextMarksEachTabLabelBeforeItsPanel`, `postTextLeavesImagesInATabLabelOrACaptionUnmarked`, `postTextQueuesLabelsOnlyForTheExactTabsClass`, `postTextMarksATabLabelOutsideATabsBlockWhereItStands`, `reviewAndFactCheckPromptsNameEveryMarkerPostTextWrites` + 👁 §7.11 |
| 370 | Row 366's rule must hold for every attribute and on both sides: the Outline's listing (`generatedTrailingIndex`) and the save strip agree that only a bare empty paragraph after a final table is generated, for an anchor, a class alone or an alignment; an anchored one saves byte for byte and is stable on reload, is kept before the footnotes list, and survives a move to the top and back | ✅ `test-editor-block-move.js` `the generated trailing paragraph is a bare one` (7 tests) + `test-editor.js` `'keeps an empty paragraph with only a class after a table, as the last block'`, `'drops a bare empty paragraph after a table but keeps one with any attribute before the footnotes list'` + 👁 §7.3 |
| 371 | `deleteTopLevelBlocks` takes its range from Swift: a range outside the movable blocks, empty, reversed or not integers must return null; a delete is exactly the range and one closed undo step; deleting the post's one bare empty paragraph is null (it would replace itself), but an anchored one is deleted and replaced by a bare one; deleting an only-block table leaves one paragraph | ✅ `test-editor-block-move.js` `deleteTopLevelBlocks` (4 tests) |
| 372 | A delete from the Outline must be refused wherever a move is: with the find bar open (where `undoFromOutline` still works, as the editor's own ⌘Z does) and, for both a delete and an undo from the pane, while an AI operation is pending | ✅ `test-editor-outline.js` `'deleteFromOutline refuses with the find bar open, where undoFromOutline does not'`, `'a delete and an undo from the pane are refused while an AI operation is pending'` + 👁 §7.3 |
| 373 | Row 365's mapping must reach every move path and nothing else: undoing a `moveBlock` move or a grip drop posts the reverse move, redoing a section move posts it again and undoing it the reverse of all its blocks, undoing two pane edits in turn posts each one's own mapping newest first, and undoing typing made after a pane delete posts no mapping | ✅ `test-editor-outline.js` `undo, redo and refusals from the pane` (`'undoing a move made with moveBlock posts the reverse move'`, `'undoing a grip drop posts the reverse move'`, `'redoing a section move posts the move again, …'`, `'undoing two pane edits in turn posts each one\'s own mapping, newest first'`, `'undoing typing made after a pane delete carries no mapping'`) |
| 374 | Row 362's Edit → Undo / Redo enabling depends on `historyChanged`: the page must post whether it can undo and redo as the pane moves and undoes with the editor unfocused, and on every load (ending on nothing to undo or redo), including a `keepHistory` load whose pair has not changed. Row 364's held caret index must still be sent once the throttle runs when the rows do not show the edit | ✅ `test-editor-outline.js` `'the editor posts whether it can undo and redo as the pane moves and undoes, with the editor unfocused'`, `'a caret index waiting on an edit the rows do not show is sent once the throttle runs'` + `test-editor-bridge.js` `historyChanged on load` (2 tests) + 👁 §7.3 |
| 375 | Edit → Find → Find Next / Find Previous (⌘G / ⇧⌘G) with the bar closed must open it on the first match without stepping past it, step in order and wrap with it open, and do nothing in code view; View → Show / Hide Code View reads its title from `codeViewChanged`, which must be posted on entering and leaving from the menu (`toggleCodeView`) and from the toolbar's `</>`, and as `false` when a post loads with code view open | ✅ `test-editor-bridge.js` `findNext and findPrevious from the Edit menu` (4 tests), `toggleCodeView and codeViewChanged` (3 tests) + `EditorCoordinatorBridgeTests` (`codeViewChanged`) + 👁 §7.27 |
| 376 | An Outline delete computed from rows Swift no longer has must not reach another block, and the selection after a delete must never land on a row the list never had: `deleteTarget` is nil for a row the snapshot no longer lists, an unknown selection is dropped, and deleting every block selects the empty paragraph left in their place, which takes no deleted row's ID | ✅ `OutlineModelTests` `deleteTargetIsNilForARowTheSnapshotNoLongerLists`, `aSelectionTheListNeverHadIsDroppedAfterADelete`, `deletingEveryBlockSelectsTheEmptyParagraphLeftInTheirPlace`; the same three in `test-live-demo-outline.js` for the live demo's `outline-model.js` |
| 377 | The amber washes are one value in two files: `Color.AmberWash`'s three opacities must equal `--amber-wash-*` in `editor.html` for light and dark, stay ordered, and resolve to those opacities in each appearance; `Color.accentLine` in dark must be the editor's dark `--accent` | ✅ `ListSelectionTests` `amberWashOpacitiesMatchTheEditorsCSS`, `amberWashStrengthsAreOrderedInBothAppearances`, `amberWashResolvesToEachAppearancesOpacity`, `accentLineInDarkIsTheEditorsDarkAccent` + 👁 §7.2 |
| 378 | A post clicked while typing in the editor, with the Outline open, left the new sidebar row grey: `focusSidebarList` searched the window for a table and found the Outline's first. It now asks `NearestTableAnchor`, which sits in the sidebar's own hosting view and finds the nearest table above it (found 2026-12-06) | ✅ `ListSelectionTests` `nearestTableIsTheSidebarsOwnNotAnEarlierTableInTheWindow`, `nearestTableIsNilWithoutAViewOrATable`, `theNearestTableWinsOverAFartherOne` + 👁 §7.2 (Sidebar focus: Outline open) |
| 379 | Each toolbar pane button switches to its own pane: Post Settings from the Outline or Evaluate showed nothing new and closed the inspector instead | ✅ `PostEditorHelpersTests` `paneButtonOpensAClosedInspectorOnItsPane`, `paneButtonSwitchesFromAnotherPane`, `paneButtonClosesItsOwnPane` + 👁 §7.3 (Toolbar pane buttons) |
| 380 | A table's line height and padding, which core draws as a `style` on its `<figure>`, were dropped on the first save after an edit, and WordPress then marked the block invalid: the table is exempt from the carrier and the figure was rebuilt from classes alone. The `figureStyle` attr carries it as `data-quill-figure-style` and the save writes it back on the figure (cpoteet/Quill#37) | ✅ `test-editor-block-settings.js` `'a table keeps the style on its figure'` + `settings-table-line-height.html`, `settings-table-padding.html` + 👁 `--check-fixtures` |
| 381 | An accordion heading's padding, which core draws on its toggle `<button>`, was dropped the same way, because the carrier took a snapshot of the heading only. The button is now a `RAW_CHILD_ATTRS` child; `isCarryableAttr` still drops a handler or a script URL on it (cpoteet/Quill#38) | ✅ `test-editor-block-settings.js` `"attributes on a node's child elements survive"` (3 accordion tests) + `settings-accordion-heading-padding.html` + 👁 `--check-fixtures` |
| 382 | An image aligned wide or full lost `align` from its comment while keeping the class, so core read it as unaligned with a stray class, and Align Left in Quill then wrote `alignwide alignleft`. Wide and full are now `alignment` values like the other three. An `<img>` with a `style` and a `title` also wrote them in the wrong order (cpoteet/Quill#39) | ✅ `test-editor-block-settings.js` `'an image keeps wide and full alignment'` + `test-editor.js` `extractAlignment` + `settings-image-wide.html`, `settings-image-full.html`, `settings-image-shadow.html` + 👁 `--check-fixtures` |

---

## What's not yet automated

The automatable Swift and JS layers are covered. The remaining gaps require a live WordPress site or SwiftUI UI test infrastructure and cannot be run headlessly:

- **onDisappear flush (§7.9):** The `onDisappear` closure fires in the SwiftUI view lifecycle, which can't be triggered from Swift Testing. Manual steps cover local-draft-to-Media and remote-post-to-Media scenarios.
- **Preview URL on plain-permalink sites (§7.8):** `previewURL` logic is fully unit-tested; the manual step verifies the resulting URL actually loads in the browser on a real site.
- **Insert-image picker file filter (§7.4):** `NSOpenPanel.allowedContentTypes` is an AppKit call; the panel itself can only be verified by running the app.
- **`GallerySheet`'s expandable alt/caption rows (§7.4):** the chevron expand/collapse, `moveDisabled` while expanded, the grip-hover collapse, and expanded state clearing on deselect are all SwiftUI `List` row behavior with no test harness. The values those fields produce *are* covered end-to-end on the JS side; only the interaction is manual.
- **Dropped-image progress pill and drop-batch serialization (§7.4):** `UploadStatusPill`, the shared bottom slot it occupies with the toast, and the `dropTask` chaining that keeps overlapping Finder drops from interleaving are all SwiftUI view state with no test harness. The *messages* the pill and toast display are unit-tested; only the timing and layering are manual.
- **Container row hit geometry (JS container tests):** jsdom reports a zeroed `getBoundingClientRect` for every element and gives Ranges no client rects, so how big a toggle's hit box renders and which character a pointer lands on can only be checked in a real browser. The CSS rules and the `mousedown` behavior behind those affordances *are* asserted.
- **The save paths' block-risk guard (§7.22):** `alarmBlocksSaving` and the four call sites that read it (`save(status:)`, `performAutosave`, `flushToDB`, `saveLocalOnly`) are SwiftUI view state with no test harness. The banner stages it reads, and `nextAlarm`'s clear/preserve/raise decision, *are* unit-tested; only the wiring into the save paths is manual.
- **Menu commands and the Help links (§7.27):** `CommandGroup` items in `QuillApp.swift` only exist once AppKit builds the menu bar, and the Help/About links leave the app entirely. Nothing here has a harness — the destinations must be clicked.
- **Saves that finish off-post (§7.7):** `save()`'s `stillOnPost()` check, the toast naming the post and the `appState`-only category and tag writes are SwiftUI view state. `stashAfterSave`, the stash decision, is unit-tested; the switching is manual.
- **Refresh reloading a clean post, the loading cover and the resize pin (§7.2, §7.13):** `PostEditorView.reloadIfClean` (its `isDirty`, `isSaving`, `lastSavedServerModified` and `fresh != serverPost` guards), `EditorLoadingCover` and `SplitItemSizePin` are SwiftUI/AppKit view state with no harness. The guards are checked by hand in §7.2; the cover and the resize pin only show in the running app.
- **Flushes, Preview and upload placement in `PostEditorView` (§7.4, §7.8, §7.9, §7.20):** the quit wait, the `flushPendingContent` call sites, Preview's `writeBlockedReason` check and its `updateFootnotes` call, and the upload placement closures' post and window checks are private view state. `window.flushContent`, `EditorCoordinator.flushPendingContent`, `updateFootnotes`'s request and the not-inserted message are tested; the wiring is manual.
- **The Outline's ⌃⌘O focus hand-off (§7.3):** `toggleOutline`, `resetOutline()` and `outlineFocusRequested` are private view state, and whether the list takes focus depends on the `List` being mounted when `OutlinePanel` reads the request. `OutlinePanel.focusRequestOutcome` is unit-tested; the open → close → reopen sequence (regression row 359) is manual.
- **A pasted image's real upload (§7.28):** the editor's `uploadPastedImages` message is checked in jsdom and in real WebKit (the harness answers each token itself), `PastedImage.decode`, `PastedImage.forgetScript` and the extension sniffing are unit-tested, the undo and redo of the source swap are checked in jsdom, and the upload loop is the one drops use. The round trip to a live media library, the pill and the source swap after it are manual, and need a test site: pasting an image uploads it.
- **The homepage's live demo in a browser:** its build, model and Outline geometry are tested in Node; everything a visitor does with it (typing, switching, the picker, pasting, publishing, the Outline, Esc and the skip link, the threshold and the appearance flip) is the manual list under "The live demo in real browsers".
- **UI flows, SwiftUI/AppKit rendering, WKWebView bridge interactions, conflict detection, autosave restoration, AI result panel visual correctness:** Documented in §7, run before each release.

## Test suite gotchas


- **Each network test suite needs its own `URLProtocol` subclass** — `@Suite(.serialized)` only serializes within a suite; two serialized suites sharing `MockURLProtocol.requestHandler` (a global static) race against each other. Solution: give each suite its own subclass with its own `static var requestHandler` (e.g. `AnthropicMockURLProtocol` in `Tests/QuillTests/Support/`).
- **`httpBody` is always nil in `URLProtocol.startLoading()`** — URLSession moves the body to `httpBodyStream`. To inspect request bodies in mock tests, reconstruct from the stream. See `AnthropicMockURLProtocol.startLoading()` for the pattern.
- **DOM-wrap + string-strip round-trips can leave orphaned whitespace text nodes** — when a transform inserts a separator (e.g. `\n\n`) *between* two wrapped elements rather than adjacent to either one's own delimiter, a later strip-by-regex pass can't fully remove it (each strip regex only consumes whitespace touching its own comment tag), so the separator survives as a stray whitespace-only text node between the bare elements. Re-wrapping then stacks a new separator on top instead of replacing it, and the output grows on every save. Fix at the DOM level, scoped to the exact container being re-wrapped: strip whitespace-only child text nodes immediately before re-inserting separators, rather than adding more regex. Discovered in the gallery block-comment wrapper (`toWordPressHTML`'s `figure.wp-block-gallery` handling); relevant to any future block that wraps a repeated list of sibling elements with per-item comments.
- **Greedy `[^\n]*` in comment-stripping regexes can span multiple comments and delete the content between them** — `toWordPressHTML`'s upfront strip of pre-existing `wp:embed`/`wp:gallery`/`wp:image` comments used `<!-- wp:X [^\n]*-->` to match one comment's attrs. This assumes each comment is followed by a `\n` before the next one starts, which holds for freshly-wrapped content (the wrap step itself always inserts a `\n`) but not for a *loaded* gallery's `sourceHTML` (`galleryBlock`'s verbatim-re-render attr, captured from the original WordPress figure) — DOM whitespace-node collapsing during Tiptap's parse can leave zero characters between one image figure's closing `<!-- /wp:image -->` and the next image's opening `<!-- wp:image -->`. With no `\n` boundary, `[^\n]*` greedily matched past the *first* comment's own `-->` all the way to the *last* `-->` in the string, deleting every image figure in between — this is what caused a gallery's images to silently disappear after any visual edit (the `toWordPressHTML(editor.getHTML())` call on every debounced save re-triggers the strip). Fixed by making the attrs group non-greedy (`[\s\S]*?-->`), which always stops at the nearest `-->` regardless of surrounding whitespace. Use `[\s\S]*?`, not `.*?` — JS `.` excludes all line-terminator characters (`\n`, `\r`, U+2028, U+2029), not just `\n`, so a `.*?` group fails to match at all (leaving the comment unstripped) if a stray `\r` ever lands inside a comment's attrs before its own `-->`. Regression tests: `Scripts/test-editor.js`'s `'stripping pre-existing wp:image comments does not consume the images between them'` and `'stripping a pre-existing wp:gallery comment works even with a CR before its closing -->'`.
- **Edit tool corrupts quotes in JS test files** — when the Edit tool's `old_string` spans a region containing curly Unicode quotes (U+2018/U+2019), it can replace straight ASCII `'` delimiters with curly ones in the output, producing `SyntaxError: Invalid or unexpected token` in Node.js. If you see that error after editing `Scripts/test-editor.js`, the fix is a targeted Python byte-level replacement — do NOT use the Edit tool again to fix it, as it will re-introduce the same corruption. The existing unicode test on line 277 intentionally contains U+2019 as *content* (not delimiters) and must be left alone.
- **`test-editor-keyboard.js`: the first `setContent(figureHTML)` right after an `extendMarkRange('link')`-over-an-existing-mark call silently no-ops** — confirmed via `git stash` to reproduce on unmodified `editor.html`, so it's a pre-existing jsdom/Tiptap interaction, not caused by any one feature's code: `editor.chain().extendMarkRange('link').setLink(...).run()` over an *existing* link mark poisons exactly the next `setContent(...)` call, which produces an empty `<p></p>` instead of parsing the given HTML (only that one call — the next one parses fine). Reproduces with any figure/image HTML, not just linked images; never root-caused past "ProseMirror's stored marks/selection mapping through the full-doc `replaceWith` is the suspect." If a new `describe()` block's first test calls `setContent` with block-level HTML and lands right after a test exercising `extendMarkRange`, add a throwaway `editor.commands.setContent('<p></p>', false)` in a `before()` hook to absorb the one-shot quirk (see the `'image link-to-full-size'` describe block for the pattern).

