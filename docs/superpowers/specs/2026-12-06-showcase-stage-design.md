# Showcase stage: one source for the intro video and the site's screenshots

## Why

The intro video works: it shows the real editor being used, and it gives the media library and offline drafts their moment. What it shows is thin: a title, one paragraph, a heading and an Accordion. The site's screenshots are made separately, by hand, against the live site and its "Learning to Build with Codex" post, with Chris flipping Light/Dark for every shot. So the two drift apart, the screenshots carry off-message demo content, and every retake costs Chris an hour at the keyboard.

This change makes the video's HTML stage the single source for both. The story is richer, so every frame, and especially every still, shows what the editor can do. The site's images become named moments in the video's timeline, rendered as the window alone, sharp at 2x, in Light and Dark. Change the story once and both follow.

## Goals

- **One source.** The video and every product image on `site/index.html` (the hero and the four feature images) come from the same stage, the same story and the same content.
- **A richer post.** The post is a long-form trip story, roughly two-thirds written when the video opens, so even the first frame shows a substantial post. The typing in the video finishes it.
- **Chrome as close to the real app as we can get it.** The stage is a rebuilt window, not a screen recording; Chris is fine with that. Push its fidelity by comparing it with real-app captures of the same moments, overlaid at 2x, and fixing the differences.
- **Stills that hold up alone.** Each still is chosen and framed to be compelling with no motion: no half-typed lines, no mid-animation state.
- **Retina-sharp, Light and Dark.** Stills render at 2x in both appearances. The renderer sets the appearance, so nobody has to flip System Settings.

## Non-goals

- Restructuring the homepage's sections around the story (one post, start to finish). That is project 3; this one produces the images it needs. Until then, the four feature stills replace the current images in the current sections. The hero is the exception: it moves now (see "The homepage hero").
- A dark-mode video. The video stays a light window on the charcoal stage (as now; it reads in both of GitHub's themes). Only the stills come in both appearances.
- A screen recording of the real app.
- Changing the video's length. The music sets it at 68 seconds.

## Anti-goals (would make this a failure even if it works)

- A still that looks like a mockup next to the real app: wrong font metrics, wrong materials, wrong spacing.
- Losing the video's feel: the real editor typing, the media library beat, the offline beat.
- Story content that reads as filler or as a demo ("Lorem", "Sample post"), or names real people, products or competitors.
- A pipeline that renders differently from one run to the next.

## Decisions made with Chris

- **Keep the rebuilt chrome; push its fidelity.** Real chrome is not required.
- **Start two-thirds written.** The video opens on a substantial draft and finishes it; no blank-page opening.
- **Keep the existing beats and their order:** write, media, Claude, offline, settings, then publish and close. Drop nothing the video already does well: typing with Markdown in the real editor, the photo drag and upload, the media library grid, offline drafts.
- **No paste-from-Google-Docs beat.** It's a background feature, not a showpiece.
- **Repo first.** The story (the post, the other posts, pages and drafts, media items, categories, tags) lives in one story file in `video/`. A script seeds a new, dedicated local Studio site from it, so the real Quill shows the same content for fidelity comparisons. Studio can be wiped and re-seeded at any time; it is never the source.
- **A new Studio site only for this.** Not the testing site at `localhost:8881`, and never the live site.
- **The homepage order is headline, then the live demo, then the post-creation sections** (decided 2026-12-06, after the live-demo spike). The demo goes under the headline, centred, not beside it. This project moves the hero there now, with the hero still in the demo's place; project 2 swaps the still for the live window.
- **The tour video stays as the link next to Download.** It covers Claude and offline drafts, which the demo doesn't.
- **The story file serves the live demo too.** Project 2 lists six posts, four pages and three local drafts, any of which can be opened, so the story file holds all of them with a body each, plus the site's name and address, from the start.
- **The write beat's heading uses the toolbar's paragraph menu, not typed `## `** (decided 2026-12-07, after watching the render): the menu is visible at video size, typed Markdown flashes past, and the homepage already lists Markdown.
- **One photo carries through the media and settings beats** (2026-12-07): the photo dropped into the post is the newest upload, so it leads the media grid, the beat opens it, and Choose… sets it as the featured image.

## Approaches considered

- **A. Repo is the source, Studio seeded from it (chosen).** Every content change is a reviewable diff, renders are repeatable, and Studio is disposable. Cost: the story is edited in a file, not in WordPress.
- **B. Studio is the source, stage exported from it.** Natural to write in WordPress, but the stage would depend on a local site's state, which drifts; a re-seed or Studio update could silently change the video.
- **Real-app screen recording (rejected earlier).** Real chrome, but loses determinism and the camera/caption control, and Chris judged the rebuilt chrome close enough to push further instead.

## The story

A fictional trip post. Title, prose and photos are Chris's to approve; the structure is fixed by what it must show off. When the video opens the post already contains, in this order:

- a large lead photo with a caption
- an opening paragraph and a pull quote
- **Tabs**: Day 1, Day 2, Day 3, each with a paragraph or two
- **Columns**: what was packed / what was left at home
- a small **table**: day, miles, elevation gain
- a **footnote** reference in the prose
- a **gallery** of three photos

What the beats add or show, keeping each beat's current timing:

| Beat (current time) | What happens | Still taken here |
|---|---|---|
| write (5.6–15.9) | Type the closing section: the heading is set from the toolbar's paragraph menu (Heading 2) and typed, a paragraph follows, an **Accordion** ("What I'd pack next time") is inserted and opened. Typing continues to show the toolbar reacting. | **Editor still**: the post scrolled to show Tabs, Columns or the table alongside the new Accordion, caret placed, block settings row visible. |
| media (16.1–24.9) | A photo is dragged in from a Finder-like ghost, the upload ring fills, it settles as a captioned figure; cut to the Media tab grid. | **Media still**: the grid with one item selected and the inspector showing Title, Alt Text, Caption and URL. |
| claude (25.1–35.9) | A paragraph is selected, **Shorter** rewrites it in place; the Evaluate panel slides in with findings. | **Claude still**: Evaluate finished, the whole panel readable beside the rich post. |
| offline (36.1–42.9) | The local-draft badge, autosave, a change bar beside the edited paragraph, then Save to WordPress. Quill has no offline indicator, so none is drawn (builder's question; settled: show only what the app has). | **Offline still**: the local draft in the Drafts list with a change bar visible. |
| settings (43.1–53.8) | Categories, a tag token, featured image, publish. | No still (no homepage section for it). |

The **hero still** is the full window (traffic lights, sidebar with the post list, the post open, toolbar active), not a crop. It is taken from whichever moment shows the post richest; the builder picks it and Chris approves it. It is rendered at the live demo's window size, 1040×680 points (my call), because once project 2 ships it is the demo's stand-in: what phones and windows too narrow for the demo get, and what desktops show while the editor loads.

The captions keep their structure. The write caption's subline should name what the frame now shows (Tabs, Columns, tables, footnotes). Caption copy is Chris's to approve.

## How it gets built

### Content: the story file and the Studio seed

- One story file in `video/` holds everything the stage shows: the post, the post-list rows, the pages list, the local drafts list (each item with title, list meta, status and body; drafts also with type and the "edited" phrase the masthead shows), media items (file, title, alt, caption), categories and tags, and the site's name and address.
- **Bodies are WordPress block markup** (decided by the spike, which loaded the story's Tabs, Columns, table, footnote, gallery and Accordion through `setContent(html, footnotesJSON)` as modeled blocks, no passthrough cards), with footnotes as the post-meta JSON beside them (`docs/footnotes-meta.md`).
- **The video's typing stays deterministic** (my call): the timeline builds the editor's document as JSON on every frame, so the stage loads the story post's markup once at start-up, keeps the editor's JSON of it, and each frame appends the typed tail to that JSON. The two-thirds-written post is never re-parsed per frame.
- The stage reads only the story file; nothing at render time talks to Studio or the network.
- A seed script creates or resets the dedicated Studio site from the story file: the post (as a draft and as whatever the beats need), the other posts and the pages, media uploads with their metadata, terms. It is idempotent and can reset the site to a clean state. Local drafts live in Quill's own database, not on WordPress, so the seed doesn't create them (my call); the Drafts list is compared loosely, as Fidelity work already says.
- Photos: the current `photos.js` generates landscape images. They can stay, or be replaced by richer ones, as long as they are original (generated or owned), not stock or real people.

### The renderer's stills mode

- **A still is a staged state, not a video frame** (my call, from the builder check). The video's window is fixed at 1040×680 points and its beats show different panes than the site's images need (the media beat opens a preview, not the inspector). So each still is the stage rendered from the same story file and the same chrome, at its own window size and pane set, in the content state of a named moment. "One source" means one story and one chrome, not identical pixels. The video's geometry and beats stay as they are.
- Extends the existing `--stills` option in `video/render/`. Each named still (`hero`, `editor`, `media`, `claude`, `offline`) declares its window size in points, which panes are open (sidebar and tab, inspector, Evaluate), the scroll and caret state, and the timeline moment whose content it shows.
- Output is **the window alone**: no captions, no charcoal stage, no camera zoom, on a transparent background with a soft window shadow that matches the native one.
- **True 2x** (my call): 2 pixels per point, no downscaling. Today's canvases hold windows at about 1.0–1.56 px per point, so every canvas, the shadow margins hard-coded in `site/style.css` and the `width`/`height` attributes in `index.html` change to match. The draft and media stills sit side by side in `.pair`, so they keep the same window size as each other.
- **Both appearances**: the renderer sets the web view's appearance to Light and to Dark; the stage chrome and the editor both follow it.
- Writes directly into `site/images/` with the existing file names (`blocks-view`, `evaluate-view`, `draft-view`, `media-view`, `hero-editor`, each with a `-dark` twin, as `.webp`). The hero changes from a crop to a full window. Updating the canvas sizes, CSS and markup to match is in scope.
- Rendering the stills must not require rendering the video, and should take seconds, not the video's 15 minutes.

### The homepage hero

- The hero becomes centred text (headline, subline, Download and the tour link beside it, the facts line) above the full-window hero still, which is shown whole and centred, not cropped or bleeding off the edge. The spike's "Below the headline" layout (`video/spike-live-demo/`) is the reference.
- The facts line's first dot is hidden by a clip that assumes left-aligned text; centred, the dot shows. Change that rule (the spike's fix: drop the clip and the first item's dot).
- Phones and narrow windows get the same still, scaled to fit.
- Light/Dark: the hero still has its `-dark` twin, as now.

### Dark mode on the stage

- The stage chrome (sidebar, toolbar, inspector, Media grid, Evaluate panel, drafts list, window frame) gets a dark theme, built the same way as the light one: from real-app captures, not guessed.
- The editor already has a dark appearance; it must follow the renderer's appearance setting inside the iframe.
- The video itself keeps rendering in Light.

### Fidelity work

- With Quill connected to the seeded Studio site, capture the real app at each still's moment, same window size, both appearances, at 2x. These are references; they are not shipped.
- **Quill's connection:** Quill holds one site at a time. Chris approved switching it to the showcase Studio site for reference captures; switch it back to the testing site (`localhost:8881`) at the end of each session. Chris's own local drafts appear in the real Drafts list (drafts aren't tied to a site): compare that region loosely and never touch them.
- **Reference environment:** Chris's normal setup, with the system accent on Multicolor (Quill's amber shows only then). Try launching Quill with `-AppleInterfaceStyle Dark` / `Light` to switch its appearance without touching System Settings; if that doesn't work, Chris flips Light/Dark once per reference pair, as the screenshot skill does today.
- **Evaluate and Shorter text** (my call): run Evaluate and Shorter once on the real app against the showcase post, on Chris's API key, and use that real output as the stage's scripted text, so the panel's content is genuine and the comparison matches.
- A comparison view (in `preview.html` or alongside it): the stage's still and the real capture overlaid, with an opacity slider and a difference blend, per region.
- Iterate on the stage CSS until the differences are below what a viewer would notice at the size the site displays: fonts and weights, spacing, control sizes, materials and vibrancy, separators, selection colours, icons (use the same SF Symbols exports `site/images/symbols/` already uses where possible).
- Record what can't be matched (for example a material that HTML can't reproduce) and how it was approximated.

### Process changes

- `site-screenshots` no longer produces shipped images. It either becomes the reference-capture procedure for the fidelity check (against the dedicated Studio site, not the live one), or is retired with its job moved to a short `video/README.md` section. Builder's call; document whichever it is.
- `video/README.md` gains: how to seed Studio, how to render stills, how to run the fidelity comparison.
- The og-image is out of scope unless it falls out for free.

## Constraints

- **Video stays 68 seconds.** The music sets the length. Beat timings may shift a little within it.
- **Deterministic.** Every visual is a function of `seek(t)` and the appearance. No timers, no network, no randomness without a fixed seed.
- **Real editor, unmodified.** `Sources/QuillKit/Resources/editor.html` loads as-is in the iframe; nothing in the app changes to serve the stage.
- **Site image sizes.** Keep the canvas sizes the CSS hard-codes, unless the change updates the CSS and markup to match (the hero will).
- **Fonts.** The stage chrome uses the system UI font (WKWebView renders SF natively on macOS); captions keep IBM Plex.
- **Never touch the live site.** All real-app captures use the dedicated Studio site.
- **Don't commit** (Chris's standing rule): make the changes, summarize, wait.

## Left to the builder

- The story file's exact shape (it is JavaScript or JSON holding block markup, as above) and where it lives in `video/`.
- How the seed script talks to Studio (REST with an application password, or Studio's WP-CLI).
- The exact still times within each beat and the scroll/caret state that makes each one strongest. Chris approves the five stills in both appearances before they replace the site's images.
- How the comparison view is built.
- Whether `photos.js` stays or the photos get richer.
- Shadow rendering for transparent stills.

## Done means

- The video renders at 68 s with the richer post, all five beats and the close, and Chris has watched it.
- Five stills in Light and Dark are in `site/images/`, sharp at 2x, approved by Chris. The four feature stills are in the current sections; the hero still is whole, under a centred headline.
- The story file holds every post, page and local draft project 2 lists, each with a body, and Chris has approved the copy.
- Each still has been compared with its real-app reference, and the remaining differences are written down.
- The Studio site can be reset and re-seeded from the story file with one command.
- `video/README.md` explains seed, stills and comparison; `site/CLAUDE.md` and the `site-screenshots` skill no longer describe a process that is gone.

## What comes after: three projects, in order

Chris wants the homepage's main image to be a **live, clickable demo**, like the one on quiet.md, not a still. quiet.md compiles its real app (Rust + GPUI) to WebAssembly and draws it in a fake window. Quill's chrome is SwiftUI and can't run in a browser, but its editor is already a web page, so the live demo is this stage made interactive: the real `editor.html` inside the rebuilt chrome.

1. **This project: stage and story.** The richer post, dark-mode chrome, fidelity against the real app, the stills. Projects 2 and 3 depend on it.
2. **Live demo.** Approved by Chris on 2026-12-06 after the spike. The real `editor.html`, live and editable, inside the rebuilt window, with a few panels around it. Nothing is ever sent anywhere.
   - **Status (2026-12-08): done, on main (57e0b83).** The Safari and Firefox pass in `docs/testing-plan.md` ("The live demo in real browsers") is still to do. Plan: `docs/superpowers/plans/2026-12-07-live-demo.md`. Sources in `video/demo/`, generated into `site/demo/` by `node Scripts/build-live-demo.js` (`video/README.md`, "The live demo").
   - **Decisions taken 2026-12-07, which replace the matching lines below:**
     - **Wording:** above the window, "Try it: this is Quill’s real editor, running in your browser."; under it, "Type in the post, switch posts in the sidebar, drag blocks in the Outline, run Evaluate, publish. Nothing leaves this page." and a Reset button.
     - **Evaluate and Shorter are in the first version**, as replays of the recorded output on the trip post only: Evaluate always (labelled as recorded), Make Shorter only on the untouched opening paragraph.
     - **The media inspector shows**, display only, when a photo is selected.
     - **Publishing uses the Status popup** (Draft and Published); the rest of Post Settings is display only.
     - **Light/Dark follows the visitor**, including a switch while the page is open.
     - **"Nothing leaves" is enforced** by a Content-Security-Policy on every generated page.
     - **The live window needs 1120 px** (the window plus the hero's padding); narrower windows and phones get the still.
     - **Browsers:** no automated browser test (Chris declined Playwright); each change is checked in Chromium in Claude's browser pane, and a manual checklist in `docs/testing-plan.md` covers Safari, Chrome and Firefox.
   - **Placement: below the headline.** The whole window sits under the hero text, centred, not in today's side-by-side slot. The window is 1040×680 and an editor you can type in must not be cropped, which the side slot does.
   - **In the first version:**
     - **Clickable sidebar tabs, as the app behaves.** Posts opens the story post by default. Every row in Posts, Pages and Drafts opens its item. Pages and Drafts show the masthead page (`MastheadView`: site name, address, Continue Writing by `Masthead.leads`'s rules) until a row is opened, and a Continue Writing entry opens its item, switching tabs as `openFromMasthead` does. Media shows the photo grid; a photo can be selected, with no inspector. Each item keeps the visitor's edits while they switch between items (`pushContentToSwift` returns the HTML and footnotes to stash); a reload resets everything.
     - **Switching posts.** Six posts, four pages, three local drafts, all original copy; each openable one needs a short body.
     - **Change bars.** `setChangeBaseline` with each item as loaded, so every edited block gets its mark.
     - **Insert Image.** The toolbar's Image button calls the app; the demo catches that call, shows a small picker of the story's photos, and calls `insertImage`.
     - **Outline.** The biggest piece. The editor already sends the outline (`outlineChanged`, `outlineCurrent`) and takes moves and deletes (`moveFromOutline`, `deleteFromOutline`, `revealTopLevel`); the panel (`OutlinePanel.swift` and `OutlineModel.swift`, about 900 lines of SwiftUI) is rebuilt in HTML with the list, the current-block highlight, drag to reorder and delete. It needs its own fidelity check against the real panel, because project 1's stills don't cover it.
     - **Post Settings, display only.** The stage's panel, shown as-is; the inspector button opens and closes it, since it takes 280 px from the editor.
     - **Some of the publishing workflow.** Save to WordPress, then Publish: the status icon changes, the post row's meta updates, a toast appears. No status menu, no scheduling.
   - **Not in the first version:** Evaluate and Shorter (they wait on project 1's recorded output), the media inspector, interactive Post Settings, New Post, a Light/Dark toggle on the window.
   - **Around the window** (proposed 2026-12-06; the wording is Chris's to approve):
     - **The hero still stands in for it.** Phones and windows too narrow for the 1040-point window (about 1100 px) get the still. Desktops show the still while the editor loads (about 1 MB, ~250 KB gzipped), then swap in the live window. Because the demo is right under the headline, it loads right after the page, not when scrolled into view.
     - **It says it's live.** A short line under the window, such as "Try it: everything here is editable, and nothing is sent", and a Reset link.
     - **It doesn't trap the page.** The window is shorter than the screen, and the page scrolls on once the post reaches its end.
     - **Keyboard users can tab past it** rather than being caught in the editor.
   - **Unchanged from before:** follows the visitor's Light/Dark setting once project 1's dark chrome exists (until then the editor is pinned light, as the spike does); must work in Safari, Chrome and Firefox, and any editor fix for other engines must not change the app's behaviour.
   - **The spike (2026-12-06, throwaway, never committed; deleted 2026-12-07 once `video/demo/` replaced it).** It loads the stage's `#window` markup and `stage.css` from `video/` rather than copying them, and loads the story post through `setContent(html, footnotesJSON)`. Every block in it (lead image, pull quote, Tabs, Columns, table, footnote, gallery, Accordion) came through as a modeled block, with no passthrough cards. What it showed:
     - **No bridge stub was needed** beyond three handlers the editor calls unguarded (`checkSpelling`, `triggerGenerate`, `triggerEvaluate`); everything else is guarded with `?.`, so the editor's own fallbacks run.
     - **Toolbar buttons that call the app do nothing in a browser:** Image, Gallery, the gallery's "Edit…", Spell, Custom HTML. The first version must catch or hide each one; Insert Image is the one that gets a real picker.
     - **The editor follows the page into dark mode** while the rebuilt chrome stays light; `color-scheme: light` on the iframe did not stop it in Chrome. The spike drops the editor's dark `@media` rules from outside; the real demo gets dark chrome instead.
     - Typing, Undo, the Bold button, Cmd+I, Tabs and the `## ` heading rule work in Chrome. Cmd+B did nothing in the Claude browser pane, which most likely keeps that shortcut for itself; check it in a normal browser. Only Chrome has been tried.
3. **Homepage layout.** The one-post structure (the post followed from writing to published, four numbered steps), built around the live demo and the stills. Sketched in the 2026-12-06 critique session; not designed yet. The order is settled: the headline (with Download and the tour link beside it), the live demo under it, then the post-creation sections. Project 1 already moves the hero; this project builds the sections.
   - **Status (2026-12-08): built and approved by Chris, uncommitted.** No separate spec or plan (Chris skipped both); the proposal and every change were reviewed in the session, and two Impeccable critiques ran (the last is `.impeccable/critique/2026-12-08T03-31-53Z__site-index-html.md`, 24/32). Chromium only so far: the Safari, Firefox and JavaScript-off pass is the manual list "The homepage's four steps in real browsers" in `docs/testing-plan.md`.
   - **What was built:**
     - **"One post, start to finish"**, right after the hero: a headline naming the post, then four steps (Write; Add your media; Review it with Claude; Publish when you're ready) in **one column on a rail**. Each step is a one-sentence lead and a short list, its still underneath at 0.8 px per point, and a caption with the post's title and status (Local draft · Writing, · Photos added, · Reviewed, then Published). `site/journey.js` fills each stop and turns the rail solid as the reader scrolls; without JS the finished state shows.
     - **Rejected along the way:** steps with full-width stills and no connection between them (read as four sections), and an alternating left/right zigzag (Chris had moved away from it as generic).
     - **Step 4's still is new**, `published` (`published-view`): the post published, first in a full Posts list, with Post Settings. It replaced the offline still (`draft-view`), which looked like step 1's.
     - **Phone close-ups:** a window can't be narrower than the app's 900-point minimum, so up to 819 px each step shows a crop of the same window at full size (`crop` in `stills.js`, written by `stageStill`).
     - **"Also in Quill"** is one line of seven links into the User Guide (Footnotes, Find and replace, Link search, Preview in your theme, Code view, Draft generation, Continue writing). "What you need" and the setup steps stay, the setup steps now numbered.
     - **The hero** lost its facts line and got a shorter subline ("Write, edit and publish to your self-hosted site without opening the WordPress admin."); the closing call to action is unchanged.
     - **Naming:** the site, the guide, the privacy page and the app say "Claude API key" and "Claude Console", as Anthropic's docs do.
     - **Performance:** a 1-pixel-per-point hero (`half` in `stills.js`) for phones and narrow windows, the tour poster loaded only when the tour opens, and IBM Plex self-hosted in `site/fonts/` instead of Google Fonts.
