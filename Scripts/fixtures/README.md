# Round-trip fixtures

Captures of real `post_content` from the live site, used to prove that Quill
reads blocks as WordPress does and that `setContent` → `getContent` is lossless.

`test-block-serializer.js` and `test-block-parser.js` glob every `*.html` here,
so dropping a new capture in adds it to the corpus. Anything that is not a fixture must not end in
`.html`. The `ai/` subdirectory is a separate corpus (see its README); only
`test-block-parser.js` globs it too.

`test-fixture-validity.js` loads, edits and saves every fixture here and fails
if WordPress's validator finds anything wrong with Quill's save that it did not
already find in the fixture. Three fixtures fail that validator on their own and
are covered only by that "nothing new" rule: `accordion-block.html` and
`post-17780.html` hold the older accordion-heading shape (see below), and
`settings-image-custom-link.html` has an `<img>` border style its block comment
does not declare, which no WordPress version tested accepts. It is probably not
an unedited capture.

| File | What it is |
|---|---|
| `accordion-block.html` | A `core/accordion` with two items, from post 17780 |
| `gallery-block.html` | A `core/gallery` with captions |
| `post-17780.html` | A whole published post: classic prose, images, footnotes, two accordions |
| `tabs-block.html` | A `core/tabs` with a tab list and panels |
| `unsupported-blocks.html` | Hand-written, not a site capture: one of each block shape Quill cannot model, so Custom HTML, a shortcode, three self-closing dynamic blocks, a synced pattern, a page break, a read-more, and a third-party block with no `wp-block-` class |
| `freeform-custom-html.html` | Hand-written: a classed `<div>` outside any block, which saves as a Custom HTML block, and a bare `<div>` around a paragraph, which saves as a paragraph block. Not byte-identical after an edit by design, so it is outside `--check-fixtures`, which runs only `settings-*` |
| `settings-paragraph.html` | A `core/paragraph` with `dropCap` |
| `settings-text-shadow.html` | Serialized by WordPress 7.2's own packages: the Strong text-shadow preset on a paragraph and a heading (a top-level `textShadow` slug, drawn as `has-strong-text-shadow`), and a custom shadow on a heading and on a coloured paragraph (`style.typography.textShadow`, drawn as an inline `text-shadow` style). These are the two shapes the editor writes: its typography hook turns a preset into the slug |
| `settings-script-handlers.html` | Hand-written: a Custom HTML block whose `<img onerror>` counts itself in `window.__quillScriptRan`. Saved byte for byte like any fixture; `--check-fixtures` also fails if the handler ever ran |
| `settings-list.html` | A `core/list`, ordered, with `start`, `reversed` and `type: upper-roman` |
| `settings-quote.html` | A `core/quote` in the Plain style, with a `<cite>` |
| `settings-separator.html` | A `core/separator` in the Dots style |
| `settings-table.html` | A `core/table` with a head and foot section, a caption, the Stripes style and `hasFixedLayout: false` |
| `settings-image.html` | A `core/image` linked to the media file in a new tab, with a `title` and the Rounded style |
| `settings-columns.html` | A `core/columns` with `isStackedOnMobile: false`, unequal widths, and one column vertically centred |
| `settings-buttons.html` | A `core/buttons` with a Fill button opening in a new tab and an Outline button |
| `settings-accordion.html` | A `core/accordion` with left icons and a first item `openByDefault` |
| `settings-details.html` | A `core/details` with a `name`, and a panel paragraph carrying a `placeholder` |
| `settings-tabs.html` | A `core/tabs` with two tabs |
| `settings-embed.html` | A responsive YouTube `core/embed`, whose URL holds the `\u0026` escape |
| `settings-embed-dimensions.html` | Serialized by WordPress 7.2: `settings-embed.html` with a minimum height and padding, which 7.2's new supports draw as a style on the embed's figure |
| `settings-gallery-grid.html` | Serialized by WordPress 7.2: `settings-gallery.html` turned into Gallery Grids (`layout.type` `grid`), which draw no `columns-*` or `is-cropped` class; `columns` lives only in the comment |
| `settings-table-text-align.html` | Serialized by WordPress 7.2: a fixed-layout table with a gradient and `style.typography.textAlign`, all drawn on the inner `<table>` around `has-fixed-layout` |
| `settings-table-line-height.html` | Serialized by WordPress 7.2: `settings-table.html` with `style.typography.lineHeight`, drawn as a style on the table's `<figure>` (cpoteet/Quill#37) |
| `settings-table-padding.html` | Serialized by WordPress 7.2: `settings-table.html` with top and bottom padding, drawn on the `<figure>` the same way |
| `settings-accordion-heading-padding.html` | Serialized by WordPress 7.2: `settings-accordion.html` with top and bottom padding on the first heading, which core draws on its toggle `<button>` (cpoteet/Quill#38) |
| `settings-image-wide.html` | Serialized by WordPress 7.2: `settings-image.html` aligned wide (cpoteet/Quill#39) |
| `settings-image-full.html` | Serialized by WordPress 7.2: `settings-image.html` aligned full |
| `settings-image-shadow.html` | Serialized by WordPress 7.2: `settings-image.html` with the Natural shadow preset and a 300px width, so the `<img>` has a style beside its `title` |
| `settings-tabs-styled.html` | Serialized by WordPress 7.2: `settings-tabs.html` with a background gradient and shadow on the Tab List, which 7.2 draws on every tab button |
| `settings-gallery.html` | Hand-written, not a site capture, then passed through core's own `serialize(parse())` so the bytes are what WordPress writes: a `core/gallery` linked to attachment pages at Medium with a gallery caption and an image class, and one with mixed sizes, a custom link and a formatted caption |
| `settings-inline-formats.html` | Hand-written, not a site capture: a paragraph holding core's text-colour format with a custom colour and with a palette colour, and core's underline format, each as `@wordpress/rich-text`'s `toHTMLString` writes them with the two formats registered as `@wordpress/format-library` declares them |
| `settings-group-tags.html` | Hand-written, checked against core's `serialize(parse())`: one `core/group` each with `tagName` `section`, `header`, `footer`, `main`, `aside` and `article` |
| `settings-group-layouts.html` | Hand-written, checked the same way: a constrained Group, a Row (`flex`, `nowrap`), a Stack (`flex`, vertical) and a Grid |
| `settings-group-styled.html` | Hand-written, checked the same way: a Group with a background colour, padding, a border, an anchor, an extra class and a custom name, holding a heading, a paragraph and a list |
| `settings-group-nested.html` | Hand-written, checked the same way: a Group in a Group, and a Group inside a Column |
| `settings-unclosed-tag.html` | Hand-written: a paragraph that leaves an `<a>` open and a Group paragraph that leaves a `<b>` open, each followed by ordinary blocks. Its `.saved` sibling is what Quill writes once edited: those two blocks closed off, every other block untouched. Both corpora (`test-editor-block-settings.js` and `--check-fixtures`) compare the edited save against a `.saved` file when one exists |
| `settings-columns-dynamic.html` | Hand-written from the Studio Archives page: a Columns whose two columns hold `core/archives` and `core/categories` as self-closing blocks, and a Quote holding `core/latest-comments`. Both containers load as locked cards (`holdsBlockItCannotOpen`), so the edited save is byte-identical |
| `group-unsupported-children.html` | Hand-written: Groups that must stay locked cards, one per reason (a Spacer, a Cover, a shortcode, Custom HTML, a synced pattern, a third-party block, a self-closing dynamic block, no inner blocks, the old inner container, a `nav` tag, a markup-less image, stray text, a stray element), and a Columns whose Column holds a Group with a Spacer. Several fail WordPress's validator on purpose; covered by byte preservation and the "nothing new" rule |

The twelve `settings-*.html` files were captured together from one throwaway
draft on WordPress 7.1 (`block-library.js` of 2026-08-20), which was deleted
afterwards. They are the regression subjects for block-settings preservation.

## These are subjects, not specifications

**A fixture records what one version of WordPress wrote on one day. It is not a
statement about what core emits now, and must never be used as the reference
when implementing a block's `renderHTML`.**

This has already cost a day. Quill's `core/accordion-heading` markup was
modelled on `accordion-block.html`, which came from post 17780 — written by a
WordPress older than the one the site now runs. Current core emits
`has-icon has-icon-right` classes and a `+` icon span, and never emits
`wp-block-heading`. Gutenberg compares class sets, so every accordion Quill
saved came up as "Block contains unexpected or invalid content", and post
17780's own accordions are invalid in current Gutenberg for the same reason.

The authoritative source is the site's own bundled copy of core:

```bash
curl -s https://<site>/wp-includes/js/dist/block-library.js > /tmp/bl.js
# then read the block's save.mjs and block.json (attribute defaults matter —
# accordion-heading's showIcon defaults to true, so save() always emits the icon)
```

Deprecations matter too: a block may accept several past shapes. Grep for
`deprecated_default` near the block to see how many, and check each before
concluding that markup is invalid.

## Why the old markup stays here

These files must keep round-tripping byte-identically — that is the point of
them, and it is what protects already-published posts when they are opened in
Quill. So `accordion-block.html` deliberately still holds the old heading shape.
Do not "fix" it to match current core: that would delete the only regression
test covering posts written by older WordPress versions.

For the same reason, **do not add comments or a header to a fixture file.** The
bytes are the test.

## The WebKit runner

`./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"` runs
every `settings-*.html` here through the real WKWebView — load, save untouched,
save after an edit, and save again for idempotency. A `settings-group*.html` must also load with
no locked card, since a Group wrapped as a card would pass the byte checks too. The jsdom suites cannot see
a WebKit/jsdom divergence, and the inline-style bug that motivated this runner
was green in jsdom while invalidating every coloured block in WordPress.

## `script-sinks/`

Not round-trip fixtures, and not globbed by any jsdom suite (the globs are not
recursive). Each file carries an `<img onerror>` that counts itself in
`window.__quillScriptRan`, placed where post markup takes a path the corpus does not
cover: a nested preserved block, an image caption, a gallery caption, an inline
image in a line of text and in a table cell.
`--check-fixtures` runs them through load, save, code view, copy, a gallery rebuild and
paste (`window.__runScriptSinkProbes` in `editor.html`) and fails if any handler ran.
