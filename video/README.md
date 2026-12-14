# Quill intro video and product images

**[Edit the current 1:10 tour](tour/README.md)** for the website, GitHub README and release links. The guide maps scenes to files and covers previewing, rendering, exporting and restoring the [original Opus cut](archive/opus/).

The current tour and the original 68-second tour share an HTML stage that runs Quill’s real `editor.html` inside a rebuilt window. The original timeline also drives the site’s five product images in Light and Dark. The current tour adds its own timing, photos and captions in `tour/`.

Because the window is rebuilt, the images are checked against the real app: a Studio site seeded with the same content, captures of Quill on it, and a comparison view.

## The story

The original tour, stills and live demo draw their content from `story.js`: the trip post (its opening, two-thirds written, and the closing section the write beat types), the other posts, pages and local drafts, the media items, categories and tags, and the Evaluate and Shorter text (recorded from the real app). Bodies are WordPress block markup, with images as `{{media:<key>:id}}` and `{{media:<key>:src}}`, which `Story.resolve` fills in. The stage loads the post through the real editor once and builds every frame on that document. `Scripts/test-showcase-story.js` (in `./test.sh`) checks every body loads as real blocks and passes WordPress's validator.

## Files

- `index.html`, `stage.css`: the stage, captions and rebuilt window chrome (Light, and Dark for the stills)
- `timeline.js`: beats, camera, pointer path, toasts, audio cues, and the stills
- `editor-driver.js`: drives the real editor in its iframe (document, caret, selection overlay, menus)
- `motion.js`: easing, keyframes and typing rhythm
- `story.js`: the showcase content (see above)
- `stills.js`: the five product images, each a window size, panes, moment, scroll and caret
- `photos/`, `photos.js`: the twelve photos for the post and the media library, one per `story.js` media item (1536 × 1024 WebP, named by its key)
- `symbols/`: the window's SF Symbols, exported by `swift Scripts/export-symbol-icons.swift` (don't edit by hand; add a symbol to the script's stage list)
- `preview.html`: scrubber for reviewing in a browser (serve the repo root; the `video` entry in `.claude/launch.json` does this, at `http://localhost:8770/video/preview.html#t=<seconds>`)
- `render/`: Swift renderer (WKWebView snapshots → AVAssetWriter, synthesized UI sounds, music mix, mux; stills; photo export)
- `seed/seed.mjs`: seeds the showcase Studio site from `story.js`
- `fidelity/`: capturing the real app and comparing it with the stills (see the last section)

Build the renderer for the original tour and product images. Repeat this step after changing files in `render/`.

```bash
mkdir -p out
swiftc -O render/*.swift -o out/render
```

Commands in this guide run from `video/`. Output goes to `out/`, which is gitignored.

## Render the original tour

For the current website video, use the [tour rendering commands](tour/README.md#render-and-export). The commands below reproduce the earlier timeline with interface sounds.

```bash
./out/render .. out/opus-silent.mp4
./out/render .. out/opus.mp4 --mux out/opus-silent.mp4 --music assets/audio.mp3
```

- `--stills 9.5,20 --stills-dir out/stills`: PNG frames for review. Times include the stage's 1-second lead, as `preview.html` shows them.
- `--music-gain` (default 0.55) and `--effects-gain` (default 1) balance the music against the UI sounds.

The music track is "Smooth Jazz" by atlasaudio from [Pixabay](https://pixabay.com/music/smooth-jazz-smooth-jazz-589997/). The Pixabay license doesn't allow redistributing the file on its own, so it is gitignored. The final mux needs it: download it from that page and save it as `assets/audio.mp3`.

## After a UI change

The site's images and the live demo come from this stage, not from screenshots (the old `site-screenshots` skill is retired). What a change to Quill needs depends on where it lands:

- **The editor** (`editor.html` and the scripts it loads): the stage and the demo load the real editor, so nothing needs editing. Re-render the stills ("Render the stills", both commands) and rebuild the demo (`node Scripts/build-live-demo.js`). `./test.sh` fails while the demo is stale; nothing catches stale stills except the release skill's stills check, so re-render whenever the editor changes what a still shows.
- **The window chrome** (sidebar, toolbar, inspector, Evaluate panel, Media grid, anything SwiftUI): the stage rebuilds it in HTML, so it doesn't follow on its own. Change `index.html`'s `#window` and `stage.css` to match, check them against the real app ("Check the stills against the real app"), then re-render the stills, rebuild the demo and, if the video should show it, re-render the video.
- **The story or a still's framing:** edit `story.js` or `stills.js`, then re-render and rebuild. A still whose size changes needs its `width`/`height` in `site/index.html` and its `--canvas`/`--window` updated (`site/CLAUDE.md`, "Product images").

Chris approves a still before it replaces one on the site. Pushing doesn't update quill.siolon.com: deploy the site afterwards (`site/CLAUDE.md`, "Deploying").

## Render the stills

The site's product images are named states of the stage, listed in `stills.js`: `hero` (`hero-editor`), `editor` (`blocks-view`), `media` (`media-view`), `claude` (`evaluate-view`) and `published` (`published-view`), the homepage's hero and its four steps. Each of the four step stills has a phone close-up, `editorPhone`, `mediaPhone`, `claudePhone` and `publishedPhone` (`*-phone`): the same still with a `crop`, a region of the window at its full size written out alone, with no margin or shadow. A window can't be narrower than Quill's own 900-point minimum, so phones get a detail of a real-size window rather than a narrow one. A still with `half` (the hero, the four steps and their close-ups) also gets a 1-pixel-per-point twin, `<file>-1x(-dark).webp`, for the site's `srcset`: a second snapshot at that size, not the 2x image shrunk, so its text is drawn at the size a 100% or 125% screen shows it. Each still gives the window's size in points, which panes are open, the timeline moment whose content it shows, and the scroll and caret. The output is the window alone: no captions, stage or camera, on a transparent canvas with a 48-point shadow margin, at exactly 2 pixels per point, as WebP.

```bash
./out/render .. out/stills --still-set hero,editor,claude,published,media --appearance light
./out/render .. ../site/images --still-set hero,editor,claude,published,media --appearance both
./out/render .. ../site/images --still-set editorPhone,mediaPhone,claudePhone,publishedPhone --appearance both
```

`--appearance` is `light`, `dark` (writes `<file>-dark.webp`) or `both`. The stills take seconds and don't render the video, which always stays light. Each still reloads the stage, so they don't depend on each other.

The four step stills share one window size and one phone crop size, so they show at one size on the site; change all four together. If a still's size changes, update its `<img>` `width`/`height` in `site/index.html` and its canvas/window ratio in `site/style.css` (see `site/CLAUDE.md`, "Product images").

Rendering the same still twice gives identical pixels; check that after changing anything the editor does asynchronously:

```bash
./out/render .. out/a --still-set hero,editor,claude,published,media --appearance both
./out/render .. out/b --still-set hero,editor,claude,published,media --appearance both
for f in out/a/*.webp; do n=$(basename "$f"); dwebp -quiet "$f" -o out/a.png; dwebp -quiet "out/b/$n" -o out/b.png; cmp -s out/a.png out/b.png && echo "same $n" || echo "DIFF $n"; done
```

The offline still's change bar is the editor's own: the stage sets the change baseline to the post as saved before Shorter rewrote its paragraph (the same bar shows in the video's offline beat).

## The live demo

The homepage's hero is Quill's real editor, live, in this stage's window: `site/demo/`, which `site/live-demo.js` loads at 1120 px and wider (`site/CLAUDE.md`, "Live demo"). Design: `docs/superpowers/plans/2026-12-07-live-demo.md`.

- **Sources** are in `demo/`: `window.html` (the page; the build puts the stage's `#window` at its marker), `demo.css`, `demo.js` (the controller and the stub for the app's side of the editor's bridge), `demo-model.js` (lists, Continue Writing, publishing, AI availability), `outline-model.js` (a port of `OutlineGeometry`) and `outline-panel.js` (the Outline pane).
- **Fonts:** the demo asks for Apple's fonts first, so a Mac shows SF Pro and SF Mono as Quill does. Elsewhere it falls back to stand-ins in `demo/fonts/`: Inter for SF Pro and IBM Plex Mono for SF Mono (both OFL; `fonts.css` says where they came from). Apple's license doesn't allow serving the SF fonts, so don't add them. `demo.css` sets the window's font list, and `demo.js` (`FONT_CSS`) adds the stand-ins to the editor's own rules at runtime, so `editor.html`, which the app also loads, stays as it is. If `editor.html` gains a rule naming a font, add its selector to `FONT_CSS`. To see the fallback, a Linux Chromium isn't enough: its fontconfig may map `-apple-system` and `Segoe UI` to an installed Inter, so give it a `FONTCONFIG_FILE` without those mappings.
- **Preview** the homepage with it through the `site` launch entry, at `http://localhost:8771/` (the page alone: `/demo/window.html`).
- **Build** with `node Scripts/build-live-demo.js` (from the repo root). It writes all of `site/demo/` from `demo/`, the stage (`index.html`'s `#window`, `stage.css`, `symbols/`, `photos/`, `story.js`, `photos.js`, `stills.js`) and `editor.html` with the scripts it loads. Never edit `site/demo/`; rebuild after changing any of those, including `story.js`. `./test.sh` fails when it is stale.
- **Nothing leaves the page.** Every generated page carries a Content-Security-Policy that allows only the site itself and `data:`/`blob:`, so a pasted link or remote image is blocked, not fetched. The policy also rules out `eval`, so the demo reaches the editor only through its `window.*` functions and the DOM.
- **Tests:** `Scripts/test-live-demo-build.js` (the copy is fresh, the policies are in place), `test-live-demo-model.js` and `test-live-demo-outline.js` (ported from `OutlineModelTests.swift`), all in `./test.sh`. There is no automated browser test; the release checklist in `docs/testing-plan.md` ("The live demo in real browsers") covers Safari, Chrome and Firefox by hand.
- **Fidelity:** `fidelity/demo-capture.swift` captures the demo's window at 2x in WebKit after a staging script, to compare with Quill (`fidelity/capture.md`, "The live demo").

## Check the stills against the real app

Three steps, needed only when the window chrome changes (in Quill or on the stage): seed the showcase site, capture Quill on it, compare.

### 1. Seed the showcase site

A dedicated Studio site, "Slow Miles" at `http://localhost:8883`, holds the same posts, pages, media and terms as the stage. `story.js` is the source; the site can be wiped and re-seeded at any time. It is not the testing site (`localhost:8881`) or the live site, and the seed refuses those paths.

Create and start it once:

```bash
studio create --path ~/Studio/quill-showcase --name "Slow Miles"
studio start --path ~/Studio/quill-showcase --skip-browser --skip-log-details
```

Export the photos (12 PNGs at 1536 × 1024, one per media item, into `out/photos/`), then seed:

```bash
./out/render .. out/photos --export-photos
node seed/seed.mjs --site ~/Studio/quill-showcase --reset
```

`--reset` first deletes every post, page, attachment, category and tag, so running it again leaves the same content with no duplicates. The story post is created as a draft with its finished body; the other posts and pages get their own status and date. WordPress keeps its default "Uncategorized" category, so the site has one more category than the story. Local drafts live in Quill's own database, so the seed doesn't create them.

### 2. Capture Quill

`fidelity/capture.md` is the procedure: back up Quill's files and switch it to the showcase site (`backup-quill.sh`, `connect-showcase.sh`), capture each still's moment as `out/references/<still>[-dark].png`, and restore (`restore-quill.sh`, which must print `OK` for all four files and `credentials -> http://localhost:8881`, and exit 0). `fidelity/test-switch.sh` tests the three scripts without touching the real Quill files. Dark references need Chris to switch the system appearance; Evaluate needs his API key.

### 3. Compare

Open `http://localhost:8770/video/fidelity/compare.html?still=hero&appearance=light` through the `video` launch entry. It lays the reference over the still at the window's position, with an opacity slider, a difference blend and zoomed regions (sidebar, toolbar, editor, inspector). `fidelity/differences.md` records what still differs and why; update it after a pass.
