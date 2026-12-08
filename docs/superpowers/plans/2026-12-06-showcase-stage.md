# Showcase Stage and Story Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the video's HTML stage the single source for the intro video and every product image on the homepage, with a richer trip story, dark-mode chrome checked against the real app, 2x stills in Light and Dark, and the hero moved under a centred headline.

**Architecture:** One story file (`video/story.js`) holds every post, page, draft, media item and term as WordPress block markup plus metadata. The stage (`video/index.html`) loads the story post through the real editor once and drives the video from it; a new stills mode in the Swift renderer stages named window states (`video/stills.js`) and writes transparent 2x WebP files straight into `site/images/`. A seed script fills a dedicated Studio site from the same story file, so the real Quill can be captured for fidelity comparison.

**Tech Stack:** Plain JS (classic scripts) in the stage; Swift + WKWebView renderer (`video/render/`); Node + jsdom tests in `Scripts/`; Studio CLI (`studio`, `studio wp` = WP-CLI); `cwebp`.

**Spec:** `docs/superpowers/specs/2026-12-06-showcase-stage-design.md` (approved 2026-12-06). Read it before any task; this plan argues from it.

## Global Constraints

- **Video stays 68 seconds.** Beat timings may shift a little within it. Beats and order unchanged: write, media, Claude, offline, settings, then publish and close.
- **Deterministic.** Every visual is a function of `seek(t)` and the appearance. No timers, no network, no randomness without a fixed seed.
- **Real editor, unmodified.** `Sources/QuillKit/Resources/editor.html` loads as-is in the iframe; nothing in the app changes to serve the stage.
- **The video renders Light.** Only stills come in both appearances.
- **Stills are true 2x:** 2 pixels per point, no downscaling, transparent background, window alone (no captions, stage or camera).
- **Fonts:** stage chrome uses the system UI font; captions keep IBM Plex.
- **Never touch the live site.** All real-app captures use the dedicated Studio site, never `localhost:8881` (the testing site) and never quill.siolon.com's WordPress.
- **Quill's connection** goes back to the testing site (`localhost:8881`) at the end of every session that switched it. Chris's own local drafts are never lost: a capture session swaps in a working `drafts.db` holding only the story draft and restores his byte for byte at the end (Chris OK'd the swap on 2026-12-07).
- **Story copy:** original; no "Lorem", "Sample post", real people, real products or competitors. Title, prose, photos and captions are Chris's to approve.
- **No commits** (Chris's standing rule). Every task ends by summarizing what changed and stopping; Chris commits when he asks, after a Codex review.
- **A top-level `const` in a classic script is not on `window`** (project gotcha): `video/story.js` and `video/stills.js` expose their objects by bare identifier to the other stage scripts, and assign `module.exports` when `module` exists so Node can `require` them.
- **New JS test suites** go in `test.sh` and `docs/testing-plan.md` with their counts.

## Review Focus

1. **Run-to-run determinism.** The same still rendered twice must be pixel-identical, in both appearances (fonts, decoded images and the editor's async work settled before the snapshot). Test: Task 4, Step 6.
2. **Unedited story items round-trip.** Every story body loaded with `setContent` and read back with `getContent()` must equal its source byte for byte, with zero passthrough cards and no new WordPress-validator findings, or the seeded site and the demo disagree with the stage. Test: Task 1, Step 1.
3. **Seeding twice.** Running the seed a second time must leave exactly the story's posts, pages, media and terms, with no duplicates. Test: Task 3, Step 5.
4. **Narrow and dark homepage.** At 375 px wide the hero still scales to fit with no horizontal scroll, and in Dark the `-dark` twins load for all five images. Test: Task 9, Step 5.
5. **Quill left pointing at the showcase site.** A session that ends with Quill connected to the showcase site breaks the next manual test pass. Check: Task 5, Step 6 and Task 6, Step 4.

---

### Task 1: The story file

**Files:**
- Create: `video/story.js`
- Create: `Scripts/test-showcase-story.js`
- Modify: `test.sh` (add the suite after "JS click seat tests"), `docs/testing-plan.md` (suite list and count)

**Interfaces:**
- Produces `Story` (bare identifier in the browser; `module.exports` in Node):
  - `Story.site: { name: 'Slow Miles', host: 'slowmiles.example' }`
  - `Story.media: Array<{ key: string, photo: number /* index into Photos.library */, title, alt, caption }>`
  - `Story.categories: string[]`, `Story.tags: string[]` (the settings beat's site tags and the two it adds)
  - `Story.post: Item & { opening: { html, footnotes }, closing: { heading, paragraph, accordionHeading, accordionPanel, html }, finished(): { html, footnotes }, shorterIndex: number }`
  - `Story.posts`, `Story.pages`, `Story.drafts: Item[]` (the story post is `posts[0]`)
  - `Item = { key, title, meta, status: 'local'|'draft'|'publish', type: 'post'|'page', edited?: string, html, footnotes }`
  - `Story.ai: { shorter: { source, result }, evaluation: { summary, items: string[], counts: { fixes, ideas, facts } } }` (placeholder text now; Task 6 replaces it with recorded output)
  - `Story.resolve(html: string, lookup: (key) => { id: number, src: string }): string` replaces every `{{media:<key>:id}}` and `{{media:<key>:src}}`.

- [ ] **Step 1: Write the failing tests** in `Scripts/test-showcase-story.js`. Set up the editor in jsdom exactly as `Scripts/test-fixture-validity.js`'s `before()` does. Resolve media with `key => ({ id: 900 + index, src: 'https://slowmiles.example/wp-content/uploads/' + key + '.png' })`.
  - `'every story body loads with no passthrough cards'`: for `post.finished()`, `post.opening`, every post, page and draft: `setContent(html, footnotes)`, then count `gutenbergPassthrough` nodes; assert `0`.
  - `'every story body saves back byte-identically unedited'`: after `setContent`, `assert.equal(getContent(), html)`.
  - `'every story body passes WordPress's validator'`: no findings from `problems(...)` in `Scripts/wp-validator.js`, called as `test-fixture-validity.js` calls it.
  - `'the story post opens with the blocks the spec lists'`: `opening.html` contains, in this order, `wp:image` (with a caption), `wp:paragraph` with a `data-fn` marker, `wp:pullquote`, `wp:tabs` with three `wp:tab-panel`s labelled `Day 1`, `Day 2`, `Day 3`, `wp:columns`, `wp:table`, `wp:gallery` with three images; and no `wp:accordion` (the write beat adds it).
  - `'the finished post ends with the closing section'`: `finished().html` = `opening.html` with `closing.html` inserted before `<!-- wp:footnotes /-->`, and `closing.html` contains an `h2` of `closing.heading` and a `wp:accordion` whose title is `closing.accordionHeading`.
  - `'the lists match the demo'`: 6 posts, 4 pages, 3 drafts; every draft has `status: 'local'` and an `edited` phrase; exactly one page has `status: 'draft'`; at least one draft has `type: 'page'`.
  - `'no filler copy'`: no body or title matches `/lorem|ipsum|sample post|placeholder/i`.
  - `'every media reference resolves'`: after `resolve`, no `{{media:` remains, and every key used exists in `Story.media`.
  - `'shorter targets a paragraph'`: the top-level block at `post.shorterIndex` in the loaded opening is a paragraph whose text equals `ai.shorter.source`.

- [ ] **Step 2: Run to verify it fails.** Run `node --test Scripts/test-showcase-story.js`. Expected: FAIL with `Cannot find module '../video/story.js'`.

- [ ] **Step 3: Write `video/story.js`.** Start from the spike's `video/spike-live-demo/story.js` (its block helpers, the trip post and the lists) and move the accordion out of the opening into `closing`. The post title stays "Above the Tree Line" (the video's existing title) until Chris changes it. Images use `{{media:<key>:id}}` and `{{media:<key>:src}}`, never data URIs. Media items cover the lead photo, the three gallery photos, the photo the media beat drops in, and the rest of the library grid (12 in all, one per `Photos.library` entry). `photos.js` stays as the image source (my call; the spec leaves it open).

- [ ] **Step 4: Run to verify it passes.** Run `node --test Scripts/test-showcase-story.js`. Expected: all pass. Then run `./test.sh`. Expected: every suite passes, including the new one.

- [ ] **Step 5: Stop.** Add the suite to `test.sh` and `docs/testing-plan.md` with its count. Show Chris the story copy (titles, the post's prose, captions) for approval. Summarize the changes; don't commit.

### Task 2: The stage loads the story and the video plays it

**Files:**
- Modify: `video/index.html` (load `story.js` before `timeline.js`; post-list, drafts and settings markup built from `Story`)
- Modify: `video/timeline.js` (`COPY`, `editorState`, `TARGETS`, `CAMERA`, `POINTER`, eval panel text)
- Modify: `video/editor-driver.js`
- Modify: `video/README.md` (one paragraph: the story file)

**Interfaces:**
- Consumes: `Story` (Task 1).
- Produces, in `EditorDriver`:
  - `loadStory(html: string, footnotes: string): Promise<void>`: calls the editor's `setContent` once, waits for `settled()`, then keeps `editor.getJSON()` as the base document.
  - `baseDoc(): object[]`: the base document's top-level nodes.
  - `posInTop(childIndex: number, offset: number|'end'): number`: a position inside the first textblock of top-level child `childIndex`.
  - `stageMediaLookup(key) => { id: 900 + index, src: Photos.library[media.photo] }` lives in `timeline.js` and is what the stage passes to `Story.resolve`.

- [ ] **Step 1: Load the story once.** In `timeline.js`'s `ready`, call `EditorDriver.loadStory(Story.resolve(Story.post.opening.html, stageMediaLookup), Story.post.opening.footnotes)` after `init`. Verify in the preview (`video` launch entry, `http://localhost:8770/video/preview.html#t=6`): the window shows the opening post, with the lead photo, and the console is clean.

- [ ] **Step 2: Rebuild `editorState(t)` on the base document.** Every frame's content is `baseDoc()` with the typed closing section (`H2(closing.heading)`, `P(closing.paragraph)`, the accordion) appended before the footnotes list, the dropped photo inserted after it from 19.1 s, and the `shorterIndex` paragraph swapped for `ai.shorter.result` from 29.6 s. The title types `Story.post.title`. Caret and selection use `posInTop`. `setDoc` still compares by JSON key, so the opening is never re-parsed per frame.

- [ ] **Step 3: Re-aim the camera and pointer.** The write beat now happens at the end of a long post, so scroll the editor to the closing section before typing starts (a `setScroll` key at 5.6 s to the closing section's top), and move every `CAMERA` and `POINTER` key that frames the typing, the drop, the selection and the context menu. Keep each beat's start and end times.

- [ ] **Step 4: Verify each beat.** Run `swiftc -O video/render/*.swift -o video/out/render && ./video/out/render . video/out/check.mp4 --stills 7,12,14.5,19.5,27,30.5,34,38,45,51 --stills-dir video/out/beats` from the repo root. Expected: ten PNGs in which the typed heading, the accordion, the dropped photo, the selected paragraph, the Shorter result, the Evaluate panel, the local-draft badge, the settings panel and the published state are each in frame and legible, with no beat cut off at the window's edge.

- [ ] **Step 5: Stop.** Update the write caption's subline to name what the frame shows (Tabs, Columns, tables, footnotes; copy is Chris's to approve). Show Chris the preview scrubber. Summarize; don't commit.

### Task 3: Showcase Studio site and seed script

**Files:**
- Create: `video/seed/seed.mjs`
- Modify: `video/render/main.swift`, `video/render/Renderer.swift` (`--export-photos <dir>`)
- Modify: `video/index.html` or `video/timeline.js` (`window.exportPhotos()`)
- Modify: `video/README.md` (Seed section)

**Interfaces:**
- Consumes: `Story` (Task 1), `Photos.library`.
- Produces:
  - `window.exportPhotos(): Promise<Array<{ key: string, png: string /* data URL, 2400×1600 */ }>>` on the stage, one per `Story.media` item, drawn through a canvas.
  - `render <repo-root> <dir> --export-photos`: writes `<key>.png` for each into `<dir>` (use `video/out/photos/`).
  - `node video/seed/seed.mjs --site <path> [--reset]`: drives `studio wp --path <path>`; prints the post IDs it created.

- [ ] **Step 1: Create the site** (one-time, by command, recorded in the README): `studio create --path ~/Studio/quill-showcase --name "Slow Miles"`, then `studio start --path ~/Studio/quill-showcase --skip-browser --skip-log-details`. Record the port it reports. It must not be 8881 or 8882.

- [ ] **Step 2: Export the photos.** Add `--export-photos`, then run `./video/out/render . video/out/photos --export-photos`. Expected: 12 PNGs, each 2400×1600, which open in Preview.

- [ ] **Step 3: Write the seed.** In order: with `--reset`, delete every post, page, attachment, category and tag; import each photo with `media import` (title, alt, caption from `Story.media`), keeping a key-to-ID-and-URL map; create categories and tags; create every post and page with the resolved markup (`Story.resolve` with that map), its status (`draft` for `status: 'draft'`, `publish` for `publish`), its date from `meta`, and the `footnotes` post meta when it isn't `[]`. The story post is created as a draft with `finished()`. Local drafts are not seeded (spec: they live in Quill's own database). Every command goes through `execFileSync('studio', [...])`, never a shell string.

- [ ] **Step 4: Run it.** `node video/seed/seed.mjs --site ~/Studio/quill-showcase --reset`. Expected: the site's admin lists 6 posts (1 draft), 4 pages (1 draft), 12 media items, and the story post opens in WordPress's own editor with no "This block contains unexpected or invalid content" warnings.

- [ ] **Step 5: Seeding twice changes nothing.** Run the seed again with `--reset` and compare `studio wp post list --post_type=post,page,attachment --format=count`, `term list category --format=count` and `term list post_tag --format=count` before and after. Expected: identical counts (6+4+12, and the story's term counts).

- [ ] **Step 6: Stop.** README gains "Seed the showcase site": create, start, export photos, seed, reset. Summarize; don't commit.

### Task 4: Stills mode in the renderer

**Files:**
- Create: `video/stills.js`
- Modify: `video/index.html` (load `stills.js`), `video/timeline.js` (`window.stageStill`)
- Modify: `video/render/main.swift`, `video/render/Renderer.swift`
- Modify: `video/README.md` (Stills section)

**Interfaces:**
- Consumes: `Story`, the stage's render functions.
- Produces:
  - `STILLS` in `video/stills.js`: `{ [name]: { points: [w, h], margin: 48, sidebar: 'posts'|'drafts'|'media'|null, inspector: 'settings'|'evaluate'|null, moment: number /* timeline seconds for content state */, scroll: 'top'|'closing'|number, caret: [childIndex, offset]|null, extra?: string[] } }` with exactly `hero` (1040×680), `editor` (1290×710), `claude` (1094×663), `offline` (1186×652), `media` (1186×652). `margin` is the transparent shadow margin in points on every side.
  - `window.stageStill(name: string): Promise<{ width: number, height: number }>`: renders the content state of `moment`, then lays the page out as the window alone at `(margin, margin)` with the still's size and panes, no captions, camera, pointer or stage background, and returns the canvas size in points (`points + 2 × margin`).
  - `render <repo-root> <out-dir> --still-set hero,editor,... --appearance light|dark|both`: for each still and appearance, writes `<file>.webp` and `<file>-dark.webp` into `<out-dir>`, where `<file>` maps `hero → hero-editor`, `editor → blocks-view`, `claude → evaluate-view`, `offline → draft-view`, `media → media-view`.

- [ ] **Step 1: Write `STILLS`** with the sizes above (the current site's window sizes, so the page layout doesn't shift; the hero at the live demo's size). Pick each `moment`, `scroll` and `caret` per the spec's table: editor shows Tabs or Columns or the table beside the new Accordion with the caret in it and its settings row showing; claude shows Evaluate finished; offline shows the local draft in the Drafts list with a change bar; media shows the grid with one item selected and the inspector (Title, Alt Text, Caption, URL); hero shows the full window at the richest moment.

- [ ] **Step 2: Build the panes the video doesn't have.** The media inspector (Title, Alt Text, Caption, URL with its copy button) and the change bar on the offline still: the change bar comes from the real editor, by calling `setChangeBaseline` with the post as saved before the still's edit, not drawn by hand.

- [ ] **Step 3: Write `window.stageStill`** in `timeline.js`, using the same render functions as `seek` for the content state.

- [ ] **Step 4: Add the renderer mode.** Per still: size the web view to the canvas in points, make it transparent (`webView.setValue(false, forKey: "drawsBackground")`, `underPageBackgroundColor = .clear`), set `webView.appearance` to `.aqua` or `.darkAqua`, reload the stage, call `stageStill`, snapshot with `snapshotWidth` set so the image is exactly 2 × canvas points wide, write PNG to a temp file, then `cwebp -q 90 -alpha_q 100` into the out dir. The video path keeps `.aqua` and never reads the stills' appearance. The file scheme handler gains `webp` and `json` types.

- [ ] **Step 5: Render all five in Light** into a review folder: `./video/out/render . video/out/stills --still-set hero,editor,claude,offline,media --appearance light`. (Dark waits for Task 7.) Expected: five WebPs whose pixel sizes are exactly 2 × (points + 96) on each axis (for example `hero-editor.webp` is 2272×1552), with transparent corners and a soft shadow, rendered in seconds.

- [ ] **Step 6: Determinism check.** Render the same set twice into two folders, convert both to PNG with `dwebp`, and compare with `cmp`. Expected: every pair identical. A difference means something isn't settled before the snapshot; fix the cause, don't add a delay.

- [ ] **Step 7: Stop.** README gains "Render the stills". Summarize; don't commit.

### Task 5: Reference captures of the real app, and the comparison view

**Files:**
- Create: `video/fidelity/capture.md` (the procedure), `video/fidelity/compare.html`, `video/fidelity/compare.js`
- Move: `.claude/skills/site-screenshots/winid.swift`, `capture-when-ready.sh`, `scroll.swift` → `video/fidelity/`
- Delete: the rest of `.claude/skills/site-screenshots/` (Task 10 records the retirement)

**Interfaces:**
- Consumes: the seeded site (Task 3), `STILLS` (Task 4).
- Produces: references at `video/out/references/<still>[-dark].png` (gitignored, never shipped); `compare.html?still=<name>&appearance=light|dark` showing the stage still over the reference.

- [ ] **Step 1: Write the capture procedure** in `video/fidelity/capture.md`: point Quill at the showcase site (an application password from `studio wp --path ~/Studio/quill-showcase user application-password create admin "Quill showcase $(date +%F)" --porcelain`, written to `credentials.json` the way the `manual-test-pass` skill does, without echoing it); size the window to each still's points; set each still's state; capture by window ID at 2x. For the offline still, make a local draft in Quill from the story post's markup and edit one paragraph, and delete that draft afterwards.

- [ ] **Step 2: Try switching appearance without System Settings.** Launch Quill with `open -a Quill.app --args -AppleInterfaceStyle Dark`, then without it. Record in `capture.md` whether it works. If it doesn't, Chris flips Light/Dark once per reference pair.

- [ ] **Step 3: Capture all five references in both appearances** (with Chris at the keyboard where the procedure says so; the system accent must be Multicolor).

- [ ] **Step 4: Build the comparison view:** the stage still and the reference stacked at the same size, an opacity slider, a toggle for `mix-blend-mode: difference`, and a region picker that zooms to the sidebar, toolbar, editor or inspector. Serve it through the `video` launch entry.

- [ ] **Step 5: Verify** it shows the hero still against its reference with the slider and difference toggle working.

- [ ] **Step 6: Stop.** Switch Quill back to the testing site (`localhost:8881`) and revoke the showcase application password. Confirm `credentials.json` names `localhost:8881`. Summarize; don't commit.

### Task 6: Record Evaluate and Shorter from the real app

**Files:**
- Modify: `video/story.js` (`Story.ai`), `video/index.html` (eval panel built from `Story.ai.evaluation`)

- [ ] **Step 1: Run both on the real app** against the seeded story post, on Chris's API key (Chris runs them or approves each run): Shorter on the `shorterIndex` paragraph, then Evaluate on the whole post.

- [ ] **Step 2: Copy the output verbatim** into `Story.ai` (summary, numbered suggestions, the Fixes / Ideas / Facts to Check counts, the Shorter result).

- [ ] **Step 3: Verify.** `node --test Scripts/test-showcase-story.js` passes ('shorter targets a paragraph' still holds), and the claude still and the video's Evaluate frame show the recorded text with nothing cut off.

- [ ] **Step 4: Stop.** Switch Quill back to `localhost:8881`, as in Task 5, Step 6. Summarize; don't commit.

### Task 7: Dark chrome on the stage

**Files:**
- Modify: `video/stage.css`

- [ ] **Step 1: Add a dark theme** under `@media (prefers-color-scheme: dark)` for every chrome surface: the window frame, sidebar and tabs, list rows and selection, toolbar glass buttons, title row, status icons, inspector panels (settings, Evaluate, media inspector), media grid, HUDs and menus. Take colours from the dark references (Task 5), not guesses. Selection uses Quill's pale amber wash (`ListSelectionBackground`), not the system's solid fill. The stage background, captions, opening and closing are untouched.

- [ ] **Step 2: Check the editor follows.** In a dark still the editor inside the iframe must render its own dark appearance (its `prefers-color-scheme` rules), with no light flash or light block.

- [ ] **Step 3: Render the dark set**: `--appearance dark`. Expected: five `-dark` WebPs at the same pixel sizes as the light ones.

- [ ] **Step 4: Check the video is still light:** re-render the stills at 14.5 and 34 from Task 2, Step 4, and compare with that run (`cmp` after conversion). Expected: identical.

- [ ] **Step 5: Stop.** Summarize; don't commit.

### Task 8: Fidelity pass

**Files:**
- Modify: `video/stage.css`, `video/index.html` (as the comparison shows)
- Create: `video/fidelity/differences.md`

- [ ] **Step 1: Compare each still with its reference,** region by region, both appearances: fonts and weights, spacing, control sizes, materials and vibrancy, separators, selection colours, icons (use the SF Symbols exports in `site/images/symbols/` where they exist).

- [ ] **Step 2: Fix the stage CSS** until the remaining differences are below what a viewer would notice at the size the site displays each image.

- [ ] **Step 3: Write `differences.md`:** per still, what still differs and how it was approximated (for example a material HTML can't reproduce).

- [ ] **Step 4: Re-run the determinism check** (Task 4, Step 6) for both appearances. Expected: identical.

- [ ] **Step 5: Stop.** Chris reviews the five stills in Light and Dark in the comparison view and approves them, or names what to change. Summarize; don't commit.

### Task 9: The homepage: hero under the headline, new stills

**Files:**
- Modify: `site/index.html` (hero markup; every product `<img>`'s `width`/`height`; alt text that no longer matches)
- Modify: `site/style.css` (hero, `.feature-img` margins, the responsive hero rules at the 1955 and 2053 breakpoints, the facts line)
- Write: `site/images/{hero-editor,blocks-view,evaluate-view,draft-view,media-view}[-dark].webp`

- [ ] **Step 1: Render straight into the site:** `./video/out/render . site/images --still-set hero,editor,claude,offline,media --appearance both`.

- [ ] **Step 2: Restructure the hero** to centred text (headline, subline, Download with the tour link beside it, facts line) above the hero still shown whole and centred, as `video/spike-live-demo/index.html`'s "Below the headline" layout does. Replace `.hero__crop` and `.hero__crop-img` with a class for the whole window (no crop, mask or bleed). Fix the facts line for centred text (drop its clip and the first item's dot), as the spike does.

- [ ] **Step 3: Update the image sizes.** Each `<img>`'s `width`/`height` become its new pixel size. The shadow-margin CSS changes from 65-of-1400 and 93-of-2200 to each still's own numbers: the window edge (not the margin) still aligns with the column, so `width: calc(100% * canvas / window)` and `margin-left: calc(-100% * margin / window)` per image, in 2x pixels (`margin` = 96 px). The draft and media stills keep the same size as each other in `.pair`.

- [ ] **Step 4: Update alt text** to describe what each new still shows (the trip post, not "Learning to Build with Codex").

- [ ] **Step 5: Check the page in the browser pane** (serve `site/` through the `video` launch entry at `/site/index.html`) at 1440, 1024, 768 and 375 px wide, in Light and Dark (`resize_window` with `colorScheme`). Expected: the hero still is whole and centred at every width, with no horizontal scroll at 375 px; feature images align with their columns as before; all five `-dark` images load in Dark (check `currentSrc` with `javascript_tool`); no console errors.

- [ ] **Step 6: Stop.** Show Chris screenshots at 1440 and 375, Light and Dark. Summarize; don't commit.

### Task 10: Render the video, and retire the old process

**Files:**
- Write: `site/video/quill-intro.mp4`, and `site/video/quill-intro-poster.webp` only if the title card changed
- Modify: `video/README.md`, `site/CLAUDE.md`, `CLAUDE.md` (the skills list), `.claude/skills/site-screenshots/` (removed in Task 5)

- [ ] **Step 1: Render and mux** (about 15 minutes; run in the background): `./video/out/render . video/out/quill-intro-silent.mp4`, then `./video/out/render . video/out/quill-intro.mp4 --mux video/out/quill-intro-silent.mp4 --music video/assets/audio.mp3`. Expected: a 68-second file with every beat.

- [ ] **Step 2: Chris watches it** and approves, or names what to change.

- [ ] **Step 3: Copy it to the site:** `cp video/out/quill-intro.mp4 site/video/quill-intro.mp4`.

- [ ] **Step 4: Retire the screenshot process.** `video/README.md` covers seeding, stills, references and comparison (it already has sections from Tasks 2–5; make them read as one guide). `site/CLAUDE.md` no longer mentions screenshots taken against the live site or `quill-draft.md`; it says the site's product images come from `video/` stills and links the README. Drop `site-screenshots` from the skills list in `CLAUDE.md`. The og-image stays as it is (out of scope).

- [ ] **Step 5: Final checks.** `./test.sh` passes. `git status` shows only the intended files. Delete `video/spike-live-demo/` if Chris agrees (it was throwaway). Run `claude-md-management:revise-claude-md`, as `CLAUDE.md` asks after major changes.

- [ ] **Step 6: Stop.** Walk Chris through the spec's "Done means" list item by item with evidence. Don't commit until he asks.
