# Quill

Native macOS app for writing and managing WordPress content. Built with Swift Package Manager. Implementation complete; active polish/iteration phase.

## Build & run

```bash
pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && open Quill.app
```

**Run exactly that after every code change.** `build.sh` replaces the binary under a running process, so skipping the quit leaves the old app running. The quit matches this project's binary by path, so it never closes the notarized copy in `/Applications`. If the build fails, report the error instead of opening.

```bash
./test.sh
```

Runs every Swift and JS test and prints the counts. Every suite, the test-suite gotchas and the manual release checklists: `docs/testing-plan.md`, which lists no individual tests and no counts. Don't add them back.

```bash
./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"
```

**The only test that runs in real WebKit**, required before release sign-off — jsdom cannot see a WebKit/jsdom divergence, and three have shipped. It also fails if a script handler in post content runs inside the editor (`Scripts/fixtures/script-sinks/`). Needs a current `./build.sh`.

```bash
./vm-test.sh
```

Opens the current build in VMPal's macOS VM instead, which keeps this Mac's screen free; `--suspend` when done. Drive it with the `vmpal` tools. Limits: `docs/testing-plan.md`, "Testing in a VM".

**Skills:** `wrap-up` (end-of-session checklist), `update-dependencies` (read-only report: `./Scripts/check-dependencies.sh`), `manual-test-pass` (runs `docs/testing-plan.md` §7 against the local Studio site), `/release <version>`, `/wp-release <version> [prep|preflight|audit]` (checks Quill against a new WordPress release). Bundle ID is `com.siolon.quill` (was `com.quill.app` before 2.0.0).

**Requirements:** Swift 6.4, macOS 27, full Xcode (`build.sh` runs `actool`, which the Command Line Tools lack). `node` + `jsdom` are installed in **`Scripts/`**, not the project root, which has no `package.json` — an ad-hoc jsdom probe script must also live in `Scripts/`, or it dies with `Cannot find module 'jsdom'`.

**Computer-use testing goes on the local Studio site (`http://localhost:8881`), never production.** On Studio anything goes: edit, publish or delete any post, page or media item, since its content is disposable. Check Quill is connected to Studio before the first edit. Elsewhere, test only on a new local draft: one Cmd+Z too many undoes the initial content load and empties the editor. Quill's local drafts on this Mac aren't Studio content; leave the ones you didn't make. Read the testing gotchas under "Running the manual pass with an agent" in `docs/testing-plan.md` first.

## Key decisions

- **Stack:** Swift 6, SwiftUI (macOS 27 only — no availability gates), WKWebView, URLSession async/await
- **Editor:** Tiptap 3.x inside WKWebView, loaded from a local bundle (`tiptap-bundle.js` in Resources, built by `./Scripts/bundle-tiptap.sh`)
- **API:** WordPress REST API with Application Passwords (no plugin required)
- **Login:** WordPress's browser approval (`authorize-application.php`), calling back on `quill://authorize`; manual application-password entry is the fallback
- **Storage:** SQLite.swift for local drafts/autosaves (typed queries use `prepareRowIterator`: iterating `prepare(query)` crashes on a read error); credentials as JSON in `~/Library/Application Support/Quill/credentials.json` (chmod 600, not the system keychain — avoids password prompts)
- **Accent:** amber `#C77700` light / `#BF801E` dark via `Assets.xcassets` + `NSAccentColorName`, *not* `.tint()` — AppKit controls read the bundle's accent and ignore the view tree. macOS honours it only while the system accent is "Multicolor". Washes are `Color.amberWash` / `--amber-wash-*` (three strengths), strokes `Color.accentLine`, and list selections Quill's own pale wash (`ListSelectionBackground`), not the system's solid fill.
- **URLSession:** always `URLSessionConfiguration.ephemeral` (default in `WordPressClient`) — keeps URLSession away from the keychain credential store
- **Deferred design decisions** are GitHub issues on `cpoteet/Quill`, not files in `docs/`

## Architecture

`Sources/QuillKit/`; every directory except `Auth/`, `Storage/` and `Views/Onboarding/` has its own `CLAUDE.md` of file-specific gotchas:

- `App/` — `AppState`, `AppServices`, `QuillApp`, `UpdateChecker`, `Masthead` (what the empty-state Continue Writing page lists)
- `Auth/` — `CredentialsStore` (file-based), `AppAuthorization`, `ConnectSite`
- `API/` — `WordPressClient` (all REST calls), `SiteDiscovery`, models (`WPPost`, `WPMedia`, `WPTaxonomy`, `WPSyncedPattern`), `ImageConversion`
- `AI/` — `AnthropicClient`, `AISettings`, prompt builders, `EvaluationState`
- `Storage/` — `Database`, `DraftStore`, `AutosaveStore`, `TaxonomyCache`, `SiteProfileStore` (site name, icon and timezone, per site)
- `Views/` — `ContentView`, `MastheadView` (the page shown when nothing is open), split-view fixes; `Editor/`, `Sidebar/`, `Settings/`, `Media/`, `AI/`, `Onboarding/`
- `Resources/` — `editor.html` (the whole Tiptap editor; JS↔Swift bridge via `window.webkit.messageHandlers.*` and `window.*` globals), `editor-transforms.js`, `block-descriptors.js`, `block-settings.js` (one entry per block setting), `block-parser.js` (checked against WordPress's parser; used for unsupported-block preservation), `block-move.js` (moving and deleting top-level blocks), `outline.js` (the Outline pane's snapshot), `block-grip.js` (the drag grip beside each block), `change-bars.js` (marks beside blocks that differ from the saved version) and `click-seat.js` (seating a click that lands outside every line)
- `DesignSystem.swift`

Concepts with their own doc: block model, Groups and synced patterns (`docs/block-model.md`); footnotes in post meta (`docs/footnotes-meta.md`); code view (`docs/code-view.md`); paste and Paste as Markdown (`docs/paste.md`).

## Maintaining Gutenberg HTML compatibility

All WordPress/Gutenberg HTML compatibility lives in three files:

1. **`toWordPressHTML(html)`** in `editor-transforms.js` — runs on every save/content change and turns Tiptap's HTML into Gutenberg HTML. `ResizableImage.renderHTML` always outputs `<figure><img><figcaption/></figure>`; `toWordPressHTML` annotates those figures rather than wrapping bare `<img>`. `editor-transforms.js` is a plain `<script>` shared with the JS test suites, so everything in it is a global.
2. **`ResizableImage.parseHTML()`** in `editor.html` — extracts image attrs (including alignment) from `<figure class="wp-block-image">` on load.
3. **`block-descriptors.js`** — maps each Tiptap node to its Gutenberg block name, shape, `attrsFrom` and `ownedAttrs`. `wrapInDelimiters` emits `<!-- wp:name -->` for every descriptor, so a new modeled block is a descriptor entry, not another `toWordPressHTML` pass.

Per-element output table: `docs/gutenberg-html-output.md`. Fixing one block: the `update-gutenberg-html-format` skill. Checking a WordPress release: the `wp-release` skill.

## Gotchas

These two fail silently with the whole test suite green:

- **A top-level `const` in a Resources JS file is NOT reachable as `window.x` from `editor.html`; only `function` declarations are** — classic scripts share one lexical scope, so a `const` is reachable by bare identifier but not on `globalThis`, which is how `editor-transforms.js` reads `block-descriptors.js` in the browser (Node uses `require`, so every Node test passes). Expose such values as a `function` declaration (`modelsBlockName`) or assign them to `window`.
- **WKWebView rewrites pasted HTML before the page sees it, and jsdom cannot** — a paste fix proven only in jsdom proves nothing; run the real-WebKit harness (`Scripts/fixtures/paste/README.md`). Detail: `docs/paste.md`.

Cross-cutting gotchas, full text in `docs/gotchas.md`. Titles that belong to one directory are listed in that directory's `CLAUDE.md`; the testing ones are in `docs/testing-plan.md`.

- **A carried attribute is a script sink — everything the raw-attribute carrier snapshots gets replayed onto the live contenteditable**
- **Post markup is parsed only into `inertDocument()`, never into an element of the live page**
- **The unsupported-block sentinel is a per-save random nonce, and must stay one**
- **New JS dependencies get their own bundle script, not a `bundle-tiptap.sh` edit**
- **Synchronous image work must not run on the main actor**
- **Each browser-approval attempt needs its own application-password name**
- **Ad-hoc signing for dev, Developer ID only for release**
- **Unicode curly quotes in Swift strings**

## Docs

- `docs/testing-plan.md` — how to run each suite, test-suite gotchas, manual release checklists (no per-test listing)
- `docs/performance-audit-2026-12-30.md` — measured costs, what caused them, what was checked and left alone, and how to measure again
- `docs/platform-workarounds.md` — every Apple/WebKit workaround with a test for whether it is still needed; work through it after each macOS release. A new workaround gets an entry here as well as its gotcha
- `docs/editor-gotchas.md` — the `editor.html` gotchas, indexed in `Sources/QuillKit/Resources/CLAUDE.md`
- `docs/gutenberg-html-output.md` — what `toWordPressHTML()` writes for each element
- `docs/swift-gotchas.md` — full text of the long gotchas in `API/`, `Views/Sidebar/`, `Views/Media/` and `Views/Editor/`, indexed by title in each directory's `CLAUDE.md`. A new entry over a couple of sentences goes there, with only its title in the `CLAUDE.md`
- `docs/wordpress-release-audit.md` — once per WordPress major release, through the `wp-release` skill; each release's claims and results in `docs/wp-releases/<version>.md`
- `docs/superpowers/specs/` and `docs/superpowers/plans/` — one spec + plan pair per feature, named by date
- `video/tour/README.md` — the current 1:10 tour: editing, rendering and publishing it (the original is in `video/archive/opus/`)
- `video/README.md` — the stage both tours share and the site's five product images, which are stills of it (rendered, not screenshots); seeding the showcase Studio site and comparing the stills with the real app
- `video/README.md`, "The live demo" — the homepage's live editor: sources in `video/demo/`, generated into `site/demo/` by `node Scripts/build-live-demo.js` (never edit `site/demo/`; `./test.sh` fails when it is stale). Preview it with the `site` launch entry, `http://localhost:8771/`
- `site/docs.html` — end-user guide, published on the site; edit it directly (no Markdown source). What belongs in it, and what doesn't, is in `site/CLAUDE.md`; read it before any guide edit

**After major changes:** run `claude-md-management:revise-claude-md`. Keep this file an index — detail belongs in `docs/` or the per-directory `CLAUDE.md` files.
