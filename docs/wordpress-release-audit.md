# WordPress release checklist

Run this once per WordPress major release (about three times a year), on release day or soon after — not before: release notes describe intent, and only the shipped code is evidence. It confirms that Quill still reads and writes every block the way the new release does, and still makes every REST call the way the new release answers.

Start it with the `/wp-release <version>` skill: `prep` ahead of the release, and `/wp-release <version>` once it is out, which drives this checklist. This file is the procedure and its reference material. What one release claims and what its audit found go in `docs/wp-releases/<version>.md`.

To fix one block's markup once this checklist finds a change, use the `update-gutenberg-html-format` skill.

---

## Who does what

- **Claude:** starts the Studio site, moves it to the new release (`studio site set --wp <version>`), makes a Studio application password when the stored one stops working, and runs every step below. These touch only the local Studio site, which exists for this.
- **The user:** exports production (step 3 reads it) and deletes the export afterwards, connects Quill to Studio through its browser approval and back to production afterwards, approves any commit, and decides whether to comment on GitHub issues.

## Before you start

```bash
Scripts/wp-release-preflight.sh <version>
```

It checks that the release shipped, that Studio answers and runs it (a version like `7.2` accepts any 7.2.x), that the Studio application password works, that Quill is connected to Studio, and that the newest WordPress export on the Desktop is of production rather than Studio. It also notes whether the dev build is current; the checks script rebuilds it either way. When the Studio password stops working, `Scripts/wp-release-preflight.sh --renew-password` makes a new one and writes it into the credentials file without printing it. Exit 0 means ready. Exit 1 ends with a "Still to do" list, each item marked **(you)**, **(Claude)** with the command, or **(wait)**.

Without Studio the checklist still runs, falling back to Gutenberg's GitHub fixtures, but the evidence is weaker: the export comparison loses its PHP half, and the REST check and the in-app steps do not run. Never skip the release because the site is down.

---

## The checklist

Work top to bottom. Each step says what passes.

### Confirm the release

- [ ] **1. The release shipped, and Studio runs it.** The preflight reads `api.wordpress.org/core/stable-check` (the news post can lag by hours) and Studio's own generator tag; `grep wp_version /Users/Chris/Dev/Studio/wp-includes/version.php` confirms the install. Read nothing from `/Users/Chris/Studio/codex/` — it is an older checkout and silently gives wrong answers.

### Pin the test packages

The comparison and validator suites run WordPress's own packages as test-only references. They must match the release, not npm's latest, which runs ahead of WordPress.

- [ ] **2. Pin them.** `Scripts/wp-release-pin.sh <version>` reads the Gutenberg commit the release's `x.y.z` tag builds from (`7.2` means `7.2.0`; a bare `x.y` in `wordpress-develop` is a moving branch, never a release) and compares every `@wordpress` package in `Scripts/package-lock.json`, nested copies included, with the version that commit holds; it refuses a release that has not shipped. With `--apply` it writes the four direct dependencies (and `block-editor` if `devDependencies` lists it) and an `overrides` entry for every `@wordpress` package installed, deletes `Scripts/node_modules` and `Scripts/package-lock.json` so the overrides reach every nested copy, reinstalls (again if the new pins pull in a package the old install lacked), and fails unless every copy then matches the release. Pinning only the packages the tests name is not enough: npm resolves the rest to its latest, ahead of the release. For 7.2 that left `@wordpress/dom` at 5.3.0 against the release's `private-apis` 3.0.0, and nine suites failed with "You tried to opt-in to unstable APIs as module @wordpress/dom". A second `private-apis` copy fails every validator suite the same way, with "Cannot unlock an object that was not locked before".

### Automated checks

- [ ] **3. Run them all.**

  ```bash
  Scripts/wp-release-checks.sh --expect <version> [~/Desktop/<export>.xml]
  ```

  It runs the five checks below in order, keeps going after a failure, and prints one summary with a log per check. Exit 0: all ran and passed. Exit 1: one failed — read its log. Exit 3: none failed, but one was skipped or did not fully run (no export, Studio down, the PHP comparison did not run), which is not a pass. With `--expect`, the export comparison and the REST check are skipped unless Studio runs that release. With no export given it takes the newest production export on the Desktop, never one of a local site. For a baseline with no production export, a Studio export proves the tooling but not your content: `cd /Users/Chris/Dev/Studio && studio wp export --dir=<scratch folder> --filename_format=studio.xml`, then pass that file. It rebuilds Quill for the last check and reopens it if the build succeeded.

  1. **Parser comparison** (`node --test Scripts/test-block-parser.js`). A failure means WordPress changed how it reads block comments; the failing input shows where. Fix `block-parser.js` from the measured output — never by reading WordPress's parser source, which is GPL.
  2. **The whole site through both of WordPress's parsers** (`node Scripts/compare-export.js <export> /Users/Chris/Dev/Studio`). Passing prints `✓ Quill reads every item exactly as WordPress does`. Exit 1 lists each item that differs, and says when WordPress's own JavaScript and PHP parsers disagree with each other on it (a no-break space or U+2028 inside a block comment is the known case). Exit 3 means the PHP comparison did not run.
  3. **Full suite** (`./test.sh`). With the new packages pinned, the fixture-validity and AI-output suites check Quill's saves against the new release's block validator.
  4. **Every REST call Quill makes** (`node Scripts/check-rest-api.js --write`). Details under **The REST check** below.
  5. **Real WebKit** (`./build.sh`, then `./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"`): every fixture passes and no script handler in post content runs.

### Check what the release changed

- [ ] **4. Every claimed change.** `docs/wp-releases/<version>.md` lists the claims from the release post and dev notes. Check each against the shipped code and sort it into one of four results: no effect on Quill, editor-side capability only, a real markup change, or a REST or upload behaviour change. Only the last two can need Quill work. Read `/Users/Chris/Dev/Studio/wp-includes/js/dist/block-library.js` for what each block's `save()` writes — to learn the format only; never copy its code into Quill. Re-read the Field Guide first for anything added since the claims were listed.
- [ ] **5. Standing items, whatever the notes say:**
  - **New blocks.** A new block at the top level of a post is preserved byte for byte automatically. The risk is a new block *nested inside* a block Quill models: a `div` root goes to `gutenbergPassthrough`, but a `<figure>` root must not be in `QUILL_MODELED_FIGURE_CLASSES` (`editor-transforms.js`). WordPress 7.1's Playlist broke exactly here.
  - **Blocks Quill models** — every name `modelsBlockName` in `block-descriptors.js` accepts: their `save()` output is unchanged. `core/footnotes` has no `save()`; check its meta key, marker anchor and server-rendered list against `docs/footnotes-meta.md`.
  - **Block settings** — re-verify the table below against `block-library.js`. A changed class name or default is silent data loss.
  - **New attributes on existing blocks** — an attribute that lives only in the block comment is carried automatically. One that draws a child element, or changes a class the node computes itself, needs work.
- [ ] **6. The upload path in the app.** The REST check already confirms WordPress stores a large upload's size and makes its sub-sizes. In Quill, on a new local draft, drop `Scripts/upload-samples/sample-1600x1000.jpg` and `sample-1600x1000.heic`: the HEIC converts to JPEG before upload (a "Converted to JPEG" toast), and both attachments read back with `width`, `height` and `sizes`. The 7.1 HEIC break changed no markup at all. Watch for core relaxing a server rule on the assumption that a browser does the work.
- [ ] **7. Each real markup change:** replay the real markup through `editor.html` in jsdom, then fix it with the `update-gutenberg-html-format` skill, which covers the tests.

### Finish

- [ ] **8. Again after any fix.** `Scripts/wp-release-checks.sh` passes.
- [ ] **9. In the app.** On a new local draft (never a published post), paste markup for each changed block through code view, edit a paragraph, Save Locally, and read the saved HTML from SQLite (see the `docs/gotchas.md` entry "Verify saved draft HTML straight from SQLite"). Discard the draft.
- [ ] **10. Docs.** Update the per-element table in `docs/gutenberg-html-output.md`, the test counts in `docs/testing-plan.md`, and list in the report any open GitHub issue on `cpoteet/Quill` the release made out of date. Comment on one only when the user says so.
- [ ] **11. Record the run** in `docs/wp-releases/<version>.md`: each claim's result in its table, then under **Run log** the date, what was verified live versus inferred, findings, what changed in Quill, and open items. Say plainly when nothing needed changing. Carry anything still open to **Open items** below.
- [ ] **12. Commit**, once the user says so.

---

## The REST check

`node Scripts/check-rest-api.js [--write] [credentials.json]` — the credentials file defaults to the one under **Credentials** below. Read-only, it makes every GET `WordPressClient` and `SiteDiscovery` make, with Quill's own queries and its `Accept: application/json` header, and checks the fields Quill decodes. `--write` adds every write Quill makes, on scratch content it deletes afterwards:

- a draft post and a draft page: create, a full save (`updatePost`/`updatePage`), `updateFootnotes`, Quill's Preview sequence (autosave, which on a draft writes the post itself and drops its meta, then `updateFootnotes` again; Preview autosaves only drafts), trash, and trash again for the `410 rest_already_trashed` Quill treats as done
- a 1600×1000 PNG: upload (stored size and generated sub-sizes), alt text, title and caption updates, the `mediaMatchesSearch` lookup, delete
- a tag and a category: create, a duplicate for `term_exists`, and the `GET {taxonomy}/{id}` that follows it

`✗` is a route that answers differently from what Quill expects; `!` is a field Quill reads with a fallback, so it degrades silently; `·` is a note. Exit 2 means it could not start (Studio down, password rejected). It refuses any host but a local one. Not covered: the browser-approval login (`authorize-application.php`) and Quill's own HEIC conversion, which step 6 checks in the app. A new REST call in Quill gets a probe in this script.

---

## Evidence, strongest first

1. **The shipped `block-library.js` in the Studio install** — the exact code that WordPress version runs, about 3 MB unminified. Better than GitHub fixtures, which need a tag-to-release mapping.
2. **The live REST API for attribute schemas.** `GET /wp-json/wp/v2/block-types` lists every server-registered block. The 7.1 run caught that Table of Contents shipped `save()` code but was not registered (`/wp-json/wp/v2/block-types/core/table-of-contents` returned 404).
3. **WordPress's PHP parser, for markup you assemble by hand.** `echo '["<markup>"]' | php Scripts/php-block-parser.php /Users/Chris/Dev/Studio` runs the install's `WP_Block_Parser` over a JSON array of strings; a clean tree with no stray freeform text proves the markup parses.
4. **Quill's real `editor.html` in jsdom**, to turn "WordPress writes X" into "Quill does or does not survive X".
5. **Gutenberg's GitHub fixtures**, `packages/block-library/src/*/test/fixtures/*.html`, when no live install is available.

**Weak evidence:** a post created over the REST API stores exactly what you send and never runs the editor's serializer, so it proves storage only.

**Credentials:** `/Users/Chris/.claude/wordpress-studio/local-studio-credentials.json` (chmod 600, in a folder that names no release) holds the Studio URL, username and application password. Every script reads it; never print the password.

## Safety rules

- **Never touch production.** Quill must be connected to the Studio site. Test only on new local drafts, never publish.
- **Never sign into wp-admin.** Application passwords do not work on the login form, and entering passwords into forms is off-limits. Studio's own CLI (`studio site …`, `studio wp …`) covers what wp-admin would.
- Scratch content on the Studio site is unrestricted; the site exists for this.

---

## Block settings

Every setting Quill redraws or offers a control for is one entry in
`Sources/QuillKit/Resources/block-settings.js`. Re-verify this table against the
site's own `block-library.js` each major release: a changed class name or
default here is silent data loss, not a crash. This is the drift the ordered-list
numbering error was a worked example of.

| Block | Setting | What core draws | Where Quill puts it |
|---|---|---|---|
| `core/accordion` | `showIcon`, `iconPosition` | nothing — its `save()` ignores both | carried in the comment; the control propagates to every heading |
| `core/accordion-heading` | `showIcon`, `iconPosition` | `has-icon`, `has-icon-left`/`has-icon-right`, and the `__toggle-icon` span before or after the title | redrawn by `accordionHeading.renderHTML` |
| `core/accordion-item` | `openByDefault` | `is-open` on the item div | `flagClass` |
| `core/tabs` | `activeTabIndex` | nothing | carried; the control sits on the panel |
| `core/button` | `className` | the style class on the button div | carried |
| `core/button` | `linkTarget`, `rel` | `target`/`rel` on the `<a>` — `source: "attribute"`, so never in the comment | markup only; `rel` is `noopener` alone |
| `core/quote`, `core/separator`, `core/image`, `core/table` | `className` | the style class on the block's root element | carried |
| `core/table` | `caption` | a `figcaption.wp-element-caption` in the figure — `source: "rich-text"`, so never in the comment | markup only |

**An attribute no entry names is carried automatically.** Every block node
snapshots its element's attributes on load and replays them on save, in the
source's own order, so a release only needs auditing for settings that draw a
**child element** (the accordion's icon span is the one Quill models today) or
that change a class the node itself computes. A new attribute on an existing
block — core's next `is-something-on-mobile`, a new `name`-style sourced
attribute — needs no work at all. The exceptions are listed in
`RAW_ATTRS_MODELED` and `RAW_ATTRS_EXEMPT` in `editor.html`; a setting that
draws a class on a node has to appear in the first.

Two things the registry deliberately cannot express, because they are document
structure rather than a setting on an element: a table's `<thead>`/`<tfoot>`
sections (`tableRow.rowType`, regrouped in the save transform) and the table
caption's attachment to its figure.

Verify the style slugs in one command:

```bash
grep -o 'is-style-[a-z-]*' /Users/Chris/Dev/Studio/wp-includes/js/dist/block-library.js | sort -u
```

---

## Open items

- **Table of Contents may register in a later release.** It is `nav`-rooted, so it is preserved either way; confirm when it registers.
- **Formats other than HEIC may break uploads the same way.** Only HEIC/HEIF convert to JPEG. TIFF and similar depend on the host's image editor. Re-check if users report it.
- **Block supports Quill still drops on elements it draws itself** (found by the 7.2 audit's support sweep; each fails the same way on 7.1, so none is the release's): line height and padding on the `core/table` figure (cpoteet/Quill#37); padding on `core/accordion-heading`'s toggle button (cpoteet/Quill#38); `align` wide or full on `core/image`, which leaves the class but drops the comment key (cpoteet/Quill#39). The table and accordion cases leave a block WordPress flags as invalid. An image's shadow or border style is kept, only moved after `title`.
- **Pinning every `@wordpress` package can hit `ERESOLVE`.** Pinning all of 7.1.5's packages into a scratch install failed on peer dependencies (`@wordpress/block-editor` 16.0.0 against `react`), and 7.2.0's resolved cleanly. If a future `--apply` fails at `npm install`, that is the likely cause. Read the `eresolve-report.txt` it names before loosening any pin.
- **`Scripts/php-block-parser.php` loads `WP_Block_Processor` when the install has it.** WordPress 7.2 rebuilt `WP_Block_Parser` on that class (`class-wp-block-processor.php`, which needs `html-api/class-wp-html-span.php` only for `get_span()`). If a later release gives the parser another dependency, the export comparison's PHP half fails with "Class … not found" and the checks script reports it as did not fully run (exit 3).

Closed since the 7.1 run:

- Link search returned no categories or tags (fixed 2026-12-04). It asked for term subtype `tag`, which WordPress rejects (the term subtypes are taxonomy names, `category` and `post_tag`), and the error was swallowed as a partial result; a term result also carries its taxonomy in `type` with no `subtype`, which Quill's decoder required. `check-rest-api.js` found it; the unit-test mocks had invented the response shape.
- Self-closing server-rendered blocks (`core/icon`, `core/latest-posts`) and the Shortcode block are preserved byte for byte by unsupported-block preservation (2026-09-12) and covered by `Scripts/fixtures/unsupported-blocks.html`.
- The test packages, which had run ahead of 7.1.2, were aligned to 7.1.3 on 2026-10-08 (the export comparison was not run).
