# Quill — Test Suite Reference

_Test counts are not kept here: `./test.sh` prints them. Each test's name and the comments beside it say what it covers._

This document covers how to run every test, the manual checklists to run before a release, and the test-suite gotchas. It does not list individual tests.

---

## Running the tests

### Full suite (recommended after every code change)

```bash
./test.sh
```

`test.sh` runs both test layers in sequence and prints a pass/fail summary:

1. **Swift tests** — `swift test`
2. **JS block parser tests** — `node --test Scripts/test-block-parser.js` (pure Node, compared against WordPress's own parser)
3. **JS block serializer tests** — `node --test Scripts/test-block-serializer.js` (pure Node; `serializeAttributes` compared with WordPress)
4. **JS preservation tests** — `node --test Scripts/test-editor-preservation.js` (live Tiptap editor in jsdom)
5. **JS editor tests** — `node --test Scripts/test-editor.js` (via Node's built-in runner + jsdom)
6. **JS editor bridge tests** — `node --test Scripts/test-editor-bridge.js` (live Tiptap editor in jsdom; `window.flushContent`, `window.insertImage`'s caption, `window.setContent`'s undo history, `closeLeakingTags`, and the Edit and View menus' Find Next/Previous, code view toggle and `historyChanged` on load)
7. **JS editor keyboard tests** — `node --test Scripts/test-editor-keyboard.js` (live Tiptap editor in jsdom)
8. **JS gallery tests** — `node --test Scripts/test-editor-gallery.js` (live Tiptap editor in jsdom)
9. **JS container tests** — `node --test Scripts/test-editor-containers.js` (live Tiptap editor in jsdom)
10. **JS block move tests** — `node --test Scripts/test-editor-block-move.js` (live Tiptap editor in jsdom; `block-move.js` (moves and `deleteTopLevelBlocks`), `block-grip.js` and the moves, grip and drop wiring in `editor.html`)
11. **JS outline tests** — `node --test Scripts/test-editor-outline.js` (live Tiptap editor in jsdom; `outline.js` and the Outline pane's bridge in `editor.html`)
12. **JS change bar tests** — `node --test Scripts/test-editor-change-bars.js` (live Tiptap editor in jsdom; `change-bars.js` and the baseline, bridge and overlay wiring in `editor.html`)
13. **JS passthrough tests** — `node --test Scripts/test-editor-passthrough.js` (live Tiptap editor in jsdom)
14. **JS footnote tests** — `node --test Scripts/test-editor-footnotes.js` (live Tiptap editor in jsdom)
15. **JS paste tests** — `node --test Scripts/test-editor-paste.js` (live Tiptap editor in jsdom)
16. **JS paste source tests** — `node --test Scripts/test-editor-paste-sources.js` (real clipboards pasted into the live editor, checked by WordPress's own block validator)
17. **JS inline format tests** — `node --test Scripts/test-editor-inline-formats.js` (live Tiptap editor in jsdom)
18. **JS settings registry tests** — `node --test Scripts/test-block-settings-registry.js` (pure Node)
19. **JS block settings tests** — `node --test Scripts/test-editor-block-settings.js` (live Tiptap editor in jsdom)
20. **JS AI output validity tests** — `node --test Scripts/test-ai-output-validity.js` (checked by WordPress's own block validator)
21. **JS evaluate tests** — `node --test Scripts/test-editor-evaluate.js` (Evaluate's Apply in the live editor; also keeps `Scripts/fixtures/evaluate/post.editor-text.txt` equal to the editor's search text)
22. **JS fixture validity sweep** — `node --test Scripts/test-fixture-validity.js` (same validator, over every fixture)
23. **JS click seat tests** — `node --test Scripts/test-click-seat.js` (`click-seat.js` in pure Node, `_seatForPress` and real dispatched mouse events in jsdom against a stubbed view)
24. **JS showcase story tests** — `node --test Scripts/test-showcase-story.js` (`video/story.js`, the intro video's and the site's showcase content, loaded in the editor and checked by WordPress's validator)
25. **JS live demo build tests** — `node --test Scripts/test-live-demo-build.js` (`site/demo/` equals a fresh `node Scripts/build-live-demo.js`, the editor copy is the source plus its Content-Security-Policy line and its `color-scheme` line, every generated page carries its policy and no `eval(`, and the window has none of the stage's video-only parts)
26. **JS live demo model tests** — `node --test Scripts/test-live-demo-model.js` (`video/demo/demo-model.js`: the demo's lists, Continue Writing by `Masthead.leads`, opening from the masthead, the publish button, saves and toasts, the inspector, AI availability)
27. **JS live demo outline tests** — `node --test Scripts/test-live-demo-outline.js` (`video/demo/outline-model.js`, ported test for test from `OutlineModelTests.swift`, and `outline-panel.js`'s glyphs against the editor grip's)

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
- [ ] On a computer without Apple's fonts (Windows, or Linux Chromium with a `FONTCONFIG_FILE` that doesn't map `-apple-system` to an installed font: `video/README.md`, "The live demo"): the window and the post are in Inter and code in IBM Plex Mono, and the Network tab shows them loading from `demo/fonts/`. On a Mac, nothing loads from `demo/fonts/`.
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

### Testing in a VM

`./vm-test.sh` builds here, copies `Quill.app` into VMPal's macOS VM and opens it there, so clicks and focus don't take over this Mac. The first run can take several seconds to show a window. Drive it with the `vmpal` tools, and run `./vm-test.sh --suspend` when done. The VM is shared with Shuttle and Pilcrow and is a scratch machine; `QUILL_VM` names another.

- It has no WordPress site. The script gives Quill a made-up connection to `http://localhost:8881`, where nothing answers in the VM, so local drafts, the editor and Post Settings work but saving to WordPress doesn't. Use this Mac and Studio for that.
- `vmpal_tree` lists Quill's window but not its controls until the VM allows it (System & App Protection Override › VMPal Tools › Quill). Without that, use screenshots.

### Rebuilding the testing site

The testing site is Studio's site in `~/Dev/Studio`, at `http://localhost:8881`: a local copy of the live blog (title "Siolon", about 70 posts on 2026-12-09, the `editorial` theme and the blog's plugins), WordPress 7.1.5 on PHP 8.4. Its content is disposable: no check depends on a particular post, and agents may edit or delete anything on it. Nothing records how it was first made, so keep a backup to rebuild from:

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
  - [ ] Click **Cite** in the quote's second toolbar row (it appears when the caret is inside a blockquote) → an empty cite line appears at the bottom (subdued, flush with the quote's text and following its alignment). Click again → the cite is removed.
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
- [ ] **Figure-rooted blocks (Audio / Video / Playlist, plus Pullquote):** in WordPress, add an Audio block, a Video block, a Pullquote block, and (on WP 7.1+) a Playlist block to a test post. Open that post in Quill → Audio, Video and Playlist each appear as a non-editable card, not as flattened text or an empty paragraph; the Pullquote is edited inline as a pullquote (with its citation), not turned into a plain quote. Make an unrelated edit elsewhere in the post, save, re-fetch the raw content via the REST API (`?context=edit`) → each block's original markup, `<!-- wp:… -->` comments and `<figcaption>` are unchanged. Confirm the blocks are still in their original positions relative to the surrounding paragraphs and images.
- [ ] Save that same post a second and third time without touching the passthrough cards → the raw content does not grow and no block comments are duplicated.
- [ ] **Block delimiters.** Save a post containing a paragraph, headings, lists, a quote, a code block and a separator → fetch the raw content. Every block is wrapped in its own `<!-- wp:name -->` pair, blocks are separated by one blank line, and an `<h2>` writes no `level` attribute (core's default) while an `<h3>` writes `{"level":3}`.
- [ ] Open the same post in Gutenberg → no block shows "This block contains unexpected or invalid content".
- [ ] **Inline formats Quill has no button for.** In Gutenberg, write a paragraph using subscript, superscript, keyboard input, highlight and an abbreviation. Open it in Quill, type one character elsewhere, save → all five survive.
- [ ] **Deliberate `&nbsp;` indentation** at the start of a paragraph survives an edit and a save.
- [ ] **An empty paragraph the author wrote at the end of a post** is still there after an edit and a save. (Quill keeps its own empty paragraph after a table or image so the caret has somewhere to land; that one is chrome and should not be saved.)
- [ ] **An empty paragraph with attributes after a final table** (cpoteet/Quill#35). In WordPress, end a post with a table and then an empty paragraph given an HTML anchor (Advanced → HTML anchor); make a second post with an Additional CSS class instead, and a third with the paragraph centred. Open each in Quill → the Outline lists the empty paragraph as a row after the table. Edit another block and save → code view and WordPress still have the `<p>` with its anchor, class or alignment after the table, and Gutenberg opens the post with no block recovery. A bare empty paragraph after a table is still not listed or saved.
- [ ] Confirm the four blocks Quill *does* model still behave normally in the same post: an image is still selectable/resizable, a gallery still shows its thumbnail grid, an embed still renders, and a table is still editable.

- [ ] **Second toolbar row during a click.** On a new local draft with a heading directly above a table, and a heading directly above a quote: put the caret in the table, then click the heading's text, about twenty times, slowly and quickly → row 2 keeps its buttons while the button is down and hides once on release each time, never flickers, and the caret sits in the heading with nothing selected. Click a body cell from the heading → row 2 shows once and the caret is in that cell, not a two-cell selection. Repeat with the quote.
- [ ] **Clicking outside a line.** On a new local draft holding a heading, two paragraphs, a list, a Columns block, a table, a quote, a Preformatted block, a Group, a Pullquote and a last paragraph, with the caret in a plain paragraph first (selecting a quote, Preformatted block, Group, Pullquote or table shows a toolbar row over the top 35px of the post, so look before each click): click the blank band above and below each block's text, inside a table cell's padding, in the margin between two blocks and between two list items, each once to the right of the text and once to the left, and once more pressing, moving a pixel or two and letting go → the caret lands on the nearest line at the click's x, right of the text at the line's end, left of it at the line's start; never at the start of the block whatever the x. In Columns, a click in one column never lands in the other. A click on a text line puts the caret under the pointer; double-click selects a word; shift-click extends the selection; a click well below the last block goes to the end of the post; a click on a separator selects it; clicking the row to the right of an untitled Details or accordion title still puts the caret in the title, not the body. A footnote entry follows the same rule as a paragraph. Buttons, image captions and tab, accordion and Details titles keep WebKit's default: a click to the right of a Button on its row, or of an image caption on its row, must not land in the paragraph above or below it, and a click on an image still selects it with its handles.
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
- [ ] **Outline: undo and redo from the list.** On a new local draft with a paragraph and two captionless images with different pictures (same-looking rows): select a paragraph row, press ⌫, then ⌘Z with focus still in the list → the block is back, the row selection stays where it was, and ⇧⌘Z deletes it again. Select the second image's row and press ⌃⌘↑ (the two swap; the selection follows the moved image), then press ⌘Z and ⌫ straight after it, as fast as you can → the image you moved goes (or, if the ⌫ beat the update, Quill beeps and nothing changes), never the other picture; repeat with ⌃⌘↓ for the second key. Open the find bar (⌘F), click a row and press ⌫ → it beeps and nothing goes, while ⌘Z from the list still undoes. Start a right-click AI rewrite and, while "✶ Rewriting…" shows, press ⌫ and ⌘Z in the list → both beep and change nothing.
- [ ] **Outline: ⌃⌘O three times.** With the caret in the editor, press ⌃⌘O (the pane opens, list focused), ⌃⌘O again (it closes, the next keystroke lands at the caret), then ⌃⌘O a third time → the pane opens with keyboard focus in the list (↓ moves the row selection, not the caret) and the View menu reads Hide Outline; a fourth ⌃⌘O closes the pane rather than just focusing the list.
- [ ] **Outline: the editor's own moves and the list's end.** With the pane open, type a new paragraph at the top and, at once, drag another block by its grip in the editor → the rows show the new paragraph and the move. (A selected row no longer survives this: the caret leaving its block clears it, since 2026-12-06. Row IDs following their blocks are covered by `OutlineModelTests`.) In a post that ends in a table, drag a row below the last row → the block lands after the table, with no empty paragraph left between them. Switch to another post with the pane open, then to a second post with the same body → each time the bar shows beside the row of the block holding the caret.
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
- [ ] **Deleting an image, and Esc from its caption.** On a new local draft with a paragraph, two captioned images in a row, a quote holding a captioned image and a citation, and a last paragraph: select the first image → the ✕ shows in its toolbar with the tooltip "Delete block"; press it → only that image goes, its neighbours untouched. ⌘Z, then select it and press ⇧⌘⌫ → the same. Put the caret in its caption and press the ✕ → the whole image goes, not just the caption text. ⌘Z, then Esc in the first image's caption → the caret lands in a new paragraph below it, not in the second image's caption, and the image stays. Esc in the quoted image's caption → a paragraph, not the citation. Esc in the last image's caption, with a paragraph after it → the caret goes into that paragraph. Repeat with a Details block followed by an image: Esc from the Details body lands in a new paragraph, not the image's caption.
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
- [ ] Type a search query in the link popover → results from posts, pages, categories, tags, and media appear. Search for a name only a category has, then one only a tag has → each is listed, badged "Category" or "Tag", and choosing it fills the URL field with its archive address.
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
- [ ] Open the same post, make a visual edit (e.g. fix a typo), then enter code view → the block comments are regenerated from Quill's model, so a block Quill couldn't read shows as what Quill made of it (a `wp:heading` holding a `<p>` shows as `wp:paragraph`). This is expected: once you edit visually, Quill's editor becomes the source of truth; the block-risk banner (§7.22) keeps such a loss raised.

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
- [ ] **Schedule calendar.** Turn on Schedule → one button shows a date and time, on a half hour at least an hour away. Click it → Quill's calendar opens on that month with the date selected and a dot under today. Click a gray day of the next month once → that day is selected, its month shows, and the time is unchanged; the same for a gray day of the previous month. The arrows and Today change only the month shown. Arrow keys move the date by a day or a week, and Page Up/Down by a month; Return or Escape closes it. The list beside it opens at the chosen time; click one → only the time changes. In the field above it, type `930p` → 9:30 PM, on the button too; Up and Down move by half an hour, Return or Escape closes, and leaving text that isn't a time puts the old time back. Turn Schedule off with the popover open → it stays off. With 24-hour time on in System Settings, the button, field and list all use it.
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
- [ ] Save the post → fetch the raw HTML (`?context=edit`). The content ends with `<!-- wp:footnotes /-->` and **no** list; the bodies are in `meta.footnotes`. Markers are `<sup>` elements whose link carries core's `<fnId>-link` id (`<a href="#ID" id="ID-link">`), and there is no `↩` back-link anywhere in the content — WordPress renders that itself.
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

- [ ] The toolbar's **+** insert button (with a chevron) opens a menu listing every container block Quill can insert.
- [ ] With the caret in a heading with text, insert Preformatted and then Pullquote → the heading stays a heading and each new block appears after it.
- [ ] With the caret in the middle of a paragraph's text, insert a Separator, a Table and Custom HTML → the paragraph stays in one piece and each new block appears after it.
- [ ] Insert each of Columns, Details, Buttons, Accordion, Tabs, Pullquote, Preformatted and Separator → each appears, the caret lands somewhere sensible inside it (the first tab panel, the first column, the accordion title, the details summary), and the menu closes.
- [ ] Type into each one, save, reopen → the text is there and the block still renders as a block.
- [ ] Open each in Gutenberg → no validation warning.
- [ ] **Delete gesture:** with the caret inside a container, the ✕ appears at the far right of the contextual toolbar row (its tooltip reads "Delete block"). Press it → the block goes, the caret lands in the block after it (or the one before, if nothing follows), and deleting the only block in the post leaves an empty paragraph to type in.
- [ ] ⌘⇧⌫ does the same thing. Neither offers itself in ordinary body text.
- [ ] Inside nested containers, the gesture removes the innermost block first. In a Columns block with two or more columns that is the caret's column (tooltip "Delete column"); with one column left, the whole Columns block.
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

- [ ] With the caret inside a block that has settings, a second toolbar row appears naming only that block's group; it disappears when the caret leaves, and nested containers show both groups at once. The post does not move when the row shows or hides.
- [ ] **The second row over the post.** Scroll a long table so one of its lines is at the very top of the editor, with the caret in a paragraph → clicking that line shows the row and scrolls just enough to put the line below it; clicking a line further down scrolls nothing. ↑ through the table keeps the caret below the row. With the find bar open the row sits under it. Toggling code view hides the row and brings it back. Drag a selection, and a block's grip, up to the top edge while the row shows → both still scroll the post.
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
- [ ] File → **Close Post** (⌘W) reads Close Page with a page open and is greyed out with nothing open. On an edited post it closes to the start page, and reopening the post shows the edit, as switching to another item would. With Settings or About in front, the item reads **Close Window** and ⌘W closes that window, with a post open (which stays open) and with nothing open.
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
- [ ] **Markdown footnotes.** In a post that already has a footnote, paste as Markdown `One[^1] and two[^nope].`, a blank line and `[^1]: See [this](https://example.com).` above the existing marker → a numbered marker replaces `[^1]`, its note joins the list at the bottom with a working link, the old footnote becomes 2, and `[^nope]` stays as text. One ⌘Z removes the paste and its note. Save → the post opens in the WordPress editor with both footnotes and no block warnings.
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
- **The Outline's ⌃⌘O focus hand-off (§7.3):** `toggleOutline`, `resetOutline()` and `outlineFocusRequested` are private view state, and whether the list takes focus depends on the `List` being mounted when `OutlinePanel` reads the request. `OutlinePanel.focusRequestOutcome` is unit-tested; the open → close → reopen sequence is manual.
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

