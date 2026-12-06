# Editor resources (editor.html / editor-transforms.js / tiptap-bundle.js)

Implementation gotchas specific to this directory. See the root `CLAUDE.md` for architecture, build/test commands, and cross-cutting conventions.

`outline.js` builds the Outline pane's snapshot (`blocksSnapshot`: one entry per movable top-level block, headings with their `sectionEnd`) as pure functions over the document; its bridge (`setOutlineActive(true|false)`, `moveFromOutline` — one block or a heading's section, at any gap — and `revealTopLevel`) lives in `editor.html` beside `window.moveBlock`. Spec: `docs/superpowers/specs/2026-12-05-document-outline-design.md`, revised by `2026-12-05-outline-single-view-design.md`.

## Gutenberg HTML output reference

### What each element currently outputs (as of 2026-09-27)

| Tiptap internal | `toWordPressHTML()` output |
|---|---|
| `<h1>`–`<h6>` | `+ class="wp-block-heading"` |
| `<ul>` | `+ class="wp-block-list"`; a leading `<p>` inside `<li>` unwrapped to a text node when it is the item's only child **or** when every following sibling is a nested `<ul>`/`<ol>` (matching Gutenberg's `<li>text<ul>…`); items with a second paragraph are left alone |
| `<ol>` | `+ class="wp-block-list"`; a `start` other than 1 and `reversed` are written to the delimiter as well as the markup; a leading `<p>` inside `<li>` unwrapped to a text node when it is the item's only child **or** when every following sibling is a nested `<ul>`/`<ol>` (matching Gutenberg's `<li>text<ul>…`); items with a second paragraph are left alone |
| `<blockquote>` | `+ class="wp-block-quote"` |
| `<pre>` | `+ class="wp-block-code"`; a class on the inner `<code>` (Claude's `language-python`) moves to the `<pre>`, since core/code's `save()` draws none there |
| Any modeled block's root `id` / non-generated class | written to the delimiter as `anchor` / `className` unless the carrier already has that key (`supportAttrs`); "generated" is `GENERATED_CLASS` — `wp-block-*`, `has-*`, `is-*` except `is-style-*`, `are-*`, alignment. Four blocks without core's anchor support are marked `noAnchor` in `block-descriptors.js` |
| `<hr>` | `+ class="wp-block-separator has-alpha-channel-opacity"`, self-closed as `<hr/>` the way core writes it (as is `<img/>`; `<br>` is left alone) |
| `<figure><img class="alignXXX"><figcaption>…</figcaption></figure>` (Tiptap `renderHTML` output; a classic `<figure>` with no `wp-block-*` class and an `<img>` child parses the same way, caption included) | figure gets `class="wp-block-image alignXXX"`; alignment class moved from `img` to `figure`; figure classes ordered as core's `save()` writes them — `wp-block-image`, `align*`, `size-*`, `is-resized`, then the block's own classes (`orderImageFigureClasses`); `class="wp-image-{id}"` added to `img` when `data-media-id` is set, and the `data-media-id` attr then removed (editor-internal; `mediaId`'s parseHTML reads the id back off that class on load); the whole figure wrapped in a `<!-- wp:image {id,sizeSlug,align,linkDestination} -->` pair, each key omitted when not determinable (`linkDestination` is the carried value when core set one — including `none` on an unlinked image — else `media` when the link points at the image's own upload, ignoring WordPress's `-WxH`/`-scaled`/`-rotated` suffixes and the `-e` plus 13 digits of an image edited in WordPress, else `custom`) — without it WordPress parses the figure as classic HTML, not a core/image block. Gallery-nested images are skipped here and wrapped by the gallery pass instead; non-empty `<figcaption>` gets `class="wp-element-caption"`; empty figcaption removed; a `role` on the source `<img>` (WP 7.1 emits `role="none"` for "mark as decorative") round-trips via the `imgRole` attr and adds `isDecorative` to the comment attrs; dimensions are rebuilt into core's shape — the `<img>`'s `width`/`height` attributes become `style="width:Npx;height:Npx"` (`height:auto` when only a width is known — which is what a proportional drag of a resize handle stores, matching core's `onResizeStop`; only a drag off the natural ratio or a typed H value stores a height; an inserted image, a size-button change and Reset store none, as core does), the figure gains `is-resized`, and both land in the comment attrs as px strings — a `height:auto` lands there as `"height":"auto"`, as core's drag stores it, because a block editor older than block-library 9.47 rebuilds the style from the comment alone |
| `<table>` | Tiptap artifacts stripped (`style`, `<colgroup>`, default `colspan="1"`/`rowspan="1"`, single-`<p>` cell unwrap); wrapped in `<figure class="wp-block-table">`; a classic `<caption>` parses into the caption attribute (and is ignored as content) so it saves as the figure's `<figcaption>`; first all-`<th>` row promoted from `<tbody>` to `<thead>`; a cell's alignment is core's `has-text-align-*` class plus `data-align` (a pasted or Markdown `align`/`text-align` is converted to it by `cleanPastedHTML`) |
| `<figure class="wp-block-embed">` (EmbedBlock node) | passes through unchanged — classes emitted by `renderHTML` via `embedClassFor()` |
| Footnote marker `<sup data-fn class="fn">` | anchor text renumbered 1..n in document order by `toWordPressHTML` |
| `<ol class="wp-block-footnotes">` | excluded from `wp-block-list`; passes through unchanged |
| `<figure class="wp-block-gallery">` (galleryBlock node, atomic) | wrapped with `<!-- wp:gallery {columns[,imageCrop],linkTo[,sizeSlug]} -->`/`<!-- wp:image {…} -->` comments. Each nested image's comment is built like a standalone image's (`imageBlockAttrs` + the carrier), always with a `linkDestination`; a loaded gallery's own nested `wp:image` comments are moved onto their figures as the carrier before the comment strip, so attachment/custom links and unmodelled keys survive. The gallery keeps a carried `linkTo`/`sizeSlug`/`ids`; with none, `linkTo` is `media` when the first image is linked, `sizeSlug` is written only when every image shares a size other than `large`, and `ids` is never written (core does not for nested images); existing galleries round-trip via a verbatim `sourceHTML` attr, not reconstructed — same pattern as `EmbedBlock`. The node still holds everything the reconstruction path needs, so clearing `sourceHTML` (an edit in `GallerySheet`) loses nothing: each `images[]` entry carries its own `sizeSlug`, `href` (`null` = unlinked; only when the key is absent does the gallery `linkTo` decide), `blockAttrs` (rendered as the carrier), `extraClasses` (theme classes such as `image-plain`), `extraAttrs` (a JSON string of the figure's, `<a>`'s and `<img>`'s unmodelled attributes, never `data-pm-slice` — `target`/`rel`, an image `style`, replayed as `data-quill-style` so `applyImageDimensions` keeps it) and `captionHTML`; the gallery carries `captionHTML` (`figcaption.blocks-gallery-caption`), its own `extraClasses`/`extraAttrs` (block-support classes, `id`, `style`), draws `align*` from its `blockAttrs`, and has `columns: null` for core's `columns-default`, which the save pass then writes no `columns` for. Guarded by `'settings-gallery.html rebuilt from the node comes back byte for byte'`. A plain `caption` from the sheet renders via `textContent`; loaded `captionHTML` and `sourceHTML` are parsed through `inertGalleryMarkup` (an inert `<template>`) and kept byte for byte, script handlers included — see the `inertDocument()` entry in `docs/gotchas.md`. Editing (`window.editGallery` → `GallerySheet` → `insertGallery({ replace: true })`) replaces the node only while it is still the exact node the sheet was opened on, and rewrites the carried gallery and image keys in place (`withKeys`) rather than deleting and re-adding them, so the comment keeps core's key order |
| `div`, `section`, `header`, `footer`, `main`, `aside` or `article` with `wp-block-group` (`groupBlock`, a container) | wrapped in `<!-- wp:group -->` with the carried delimiter attributes (`layout`, `style`, `backgroundColor`, `metadata`, …); any tag but `div` writes `tagName`, read from the element (`attrsFrom`). The element's own attributes (`class`, `style`, `id`) are replayed by the raw-attribute carrier. Only a Group `groupFullySupported` accepts reaches this node, and on load only one with its own `wp:group` comment (`_opensGroup`; an undelimited one stays a class-only card); a top-level block holding any Group that fails is wrapped whole by the row below. The Group/Row/Stack/Grid label is drawn by `GroupNodeView` outside `contentDOM`, so it is never saved |
| Any top-level block Quill has no node for (`blockNeedsWrapping`), or holding a Group that cannot open or a pullquote with anything but paragraphs and a final citation (`holdsBlockItCannotOpen`) | wrapped on load into `div.wp-block-quill-unsupported` holding its exact source slice, and swapped back for those bytes verbatim on save. This is the byte-exact path and the one to reason about first |
| A top-level element outside any block that the editor would lose — an unmodeled tag, or a grouping tag (`div`, `section`, …) with any attribute (`wrapFreeformHTML`) | wrapped on load the same way, with a `<!-- wp:html -->` source around its `outerHTML`, so it saves as a Custom HTML block. A bare grouping tag is searched, not kept, and the editor unwraps it into paragraph blocks |
| A Custom HTML block inserted or edited through `CustomHTMLSheet` (`window.insertCustomHTML`) | the same `gutenbergPassthrough` card with `unsupportedSource` = `customHTMLSource(html, opener)`: `<!-- wp:html -->` (or the block's original opening comment on an edit) + `\n` + html + `\n<!-- /wp:html -->`, saved back verbatim |
| Any other `wp-block-*` classed element with no dedicated parse rule, **nested inside a modeled container** — including `<figure>`s outside `QUILL_MODELED_FIGURE_CLASSES` (audio, video, pullquote, WP 7.1's playlist) (gutenbergPassthrough node, atomic) | preserved via a verbatim `sourceHTML` attr — never reconstructed, never descended into. Not byte-exact: Tiptap's `elementFromString` strips inter-element whitespace before any parse rule sees it, so newlines between nested blocks are lost. Everything else about it *is* verbatim — its markup is stashed behind a nonce alongside the unsupported wrappers, so the style-compaction and void-element passes never reach it. If adjacent `<!-- wp:name -->`/`<!-- /wp:name -->` comments were present on load, fresh ones are regenerated around it on save; class-only markup (no original comments) gets none added, but is still separated from its neighbours by core's blank line (`isWholeBlockElement`) |
| An `<img>` in a table cell, or in a paragraph, heading or list item that also holds text (`inlineImage` node, atomic; core's inline image) | its attributes carried in source order through `elementAttrPairs` (`on*` and script URLs dropped), `style` as `data-quill-style`, and written back without the `/>` core's rich text never writes (the `data-quill-inline-image` marker tells the void-element pass). `insertImage` with the caret in a cell makes one, as core's inline-image button does: `class="wp-image-N" style="width: Npx;" src alt`, N the image's width capped at 150. Clicking one opens the inline image popover, whose Apply rewrites `style` and `alt` as core's popover does. An image alone in a paragraph is still an image block |
| Bold, italic, strike, inline code, links, paragraphs | unchanged — already match Gutenberg |



## Attribute precedence

Six things can put an attribute on a saved element. When two disagree, this is the
order. Every function below has a one-line comment pointing here rather than
restating it.

**On parse** (most authoritative first):

1. The block comment — `blockCommentAttr(el, key)`. Gutenberg's own source of truth.
   A `sourced: true` registry setting skips this step: WordPress reads those back out
   of the markup, so the comment never holds them. `className` is the exception:
   `classNameFromMarkup` makes the element's own classes win. A class the element no
   longer carries leaves the comment, so one deleted in code view is not restored;
   a custom class (not `GENERATED_CLASS`) the element gained joins it, except on the
   four `RAW_ATTRS_EXEMPT` figure blocks, which rebuild their root.
2. The markup — `readSettingFromElement`, a node's own `parseHTML`, the `rawAttrs`
   snapshot.
3. The attribute's declared `default`.

**On render** (first writer wins; later ones only fill gaps):

1. The node's own `renderHTML` — modelled attributes, and the classes it computes.
2. `withBlockSettings` — the registry's generated attributes and classes.
3. `withRawAttrs` — the snapshot, replayed in the source's own attribute order,
   skipping any name in `RAW_ATTRS_MODELED` (the node draws it) and any class in
   `RAW_CLASS_OWNED` or matching a registry class pattern. A snapshot `style`
   becomes `data-quill-style` so ProseMirror never re-serializes it.
4. `replayChildAttrs` — the same rule again for each child element named in
   `RAW_CHILD_ATTRS`, whose modelled names are that entry's list plus the registry's
   `attr` settings targeting that tag.
5. `withBlockAttrs` — the carried comment JSON, with its `className` merged into the
   rendered class list.
6. `toWordPressHTML` — the last word on figure blocks, which it rebuilds outright.

**On the way out to the delimiter:** `overlayCarried` walks the carried keys in the
order WordPress wrote them, replacing an owned key that the node still computes,
dropping an owned key it no longer does. A genuinely new key goes in front of the first
carried supports key (`SUPPORTS_KEYS`: `align`, `className`, `anchor`, `style`, colours,
`metadata`…) if it is one of the block's own attributes, and at the end if it is a supports
key, because core serializes a block's own attributes before the ones its supports register.
`descriptor.ownedAttrs` is what makes absence meaningful — without it, a setting the
user switched off is indistinguishable from a block that never had it.

`RAW_ATTRS_EXEMPT` means "this node rebuilds its own root element, so replay nothing
onto it" — its children are still replayed.


## Gotchas

**Full text of every entry below: `docs/editor-gotchas.md`.** Read the entry before changing the code it describes — most of these are silent failures. This one applies to almost any change in this directory, so it stays here in full:

- **Any new `toWordPressHTML` pass is a whole-tree `div.querySelectorAll(...)` and will reach into `gutenbergPassthrough` subtrees unless explicitly shielded** — `gutenbergPassthrough` elements are stashed out into placeholder divs at the very top of `toWordPressHTML` (before any transform runs) and only spliced back in — completely untouched — right before the final `wp:name` comment-regeneration pass, after every other pass (comment-strip, media-id class, image/heading/list/blockquote/cite/table/footnote/embed/gallery normalization) has already run. This is deliberately a *wide* shielding window, not scoped to just the comment-strip regex: an earlier implementation spliced passthrough elements back in immediately after the comment-strip alone, which left them exposed to the later heading-class/empty-cite-removal/empty-figcaption-removal passes — a nested `<h3>` silently gained `wp-block-heading`, and intentionally-empty `<cite>`/`<figcaption>` elements were deleted, even though the whole point of passthrough is byte-for-byte preservation. If you add a new unconditional `div.querySelectorAll(...)` pass to `toWordPressHTML`, it automatically inherits this protection as long as it's placed between the stash and the splice-back — do not add passes after the splice-back point without auditing whether they should reach into passthrough content.

- Every attribute the carrier snapshots reaches the live contenteditable, so the snapshot is a security boundary
- The placeholder `toWordPressHTML` leaves where a preserved block was must be unguessable
- The trailing-paragraph strip must name the shapes it follows, or it eats a real block
- Tab must be handled by the editor, or WebKit moves focus to a caption, summary or button inside the post
- Code-type text opts out of smart quotes with a `spellcheck="false"` decoration, never a rendered attribute
- `/^\s+/` in JavaScript matches U+00A0, so a whitespace strip deletes deliberate `&nbsp;` indentation
- A passthrough card is only byte-for-byte if its markup is stashed out of the way, not just shielded from the comment-strip regex
- `closeLeakingTags` closes each block's leak at that block's own end, and never inside a preserved block's bytes
- The block-risk alarm follows undo by document, and must keep every code-view parse since the load
- A `<li>` holding two or more paragraphs is left alone on purpose, even though core's rich-text `<li>` will flag it
- ProseMirror re-serializes any `style` it renders, so a style Quill did not author must never reach it
- Tiptap 3's OrderedList, TableCell, TableHeader, Blockquote and ListItem bring behaviour v2 lacked, and Quill's subclasses turn it off
- Delimiter attributes must go through `serializeAttributes`, never `JSON.stringify`
- A regex over the final HTML string must treat `<` and `>` inside attribute values as data
- A node with its own node view never sees `renderHTML`, so a block setting can save correctly and still draw nothing
- A decoration that follows the caret cannot double as the display of a stored setting
- A leaf block in `DELETABLE_BLOCKS` needs `_deletableTarget`, not the ancestor walk
- A toolbar icon's SVG is copied into the user guide
- Row 2's dividers are marked from JS, not CSS
- Row 2 must not show or hide while a press in the editor is held
- The inline image popover writes what core's popover writes, and is tested against core itself
- Every `#toolbar-row2` group must carry `class="tb-group"`, and an icon-only group `tb-group-icons` too
- A widget decoration next to the caret makes WebKit drop every keystroke, and jsdom/Chromium never show it
- An empty title inside `.wp-block-accordion-heading__toggle` is zero-width, so a click can never seat a caret in it
- Gutenberg invalidates a block when the stored HTML carries anything its `save()` would not regenerate
- Known unfixed edge case: non-dimension `style` properties on an image are dropped
- Check Gutenberg's own `save.jsx` before treating a block attribute as editor-only
- Comment-only block attributes ride through Tiptap on `data-quill-block-attrs`, and `descriptor.ownedAttrs` is what lets a node turn one off
- `gutenbergPassthrough` must opt out of modeled figures by class, not by excluding `<figure>` wholesale
- A `describe()` whose first test calls `setContent` right after a block that leaves the doc as a single atom node needs a throwaway `setContent('<p></p>', false)` in `before()`
- ProseMirror's two clipboard branches have separate hooks, and `handlePaste` runs *after* the parse, not before
- A drop from another app runs the paste hooks, so a hook reads the drop point through `_pasteContext()`, never the selection
- Anything that inserts generated HTML must strip inter-block whitespace text nodes AND pass `parseOptions: { preserveWhitespace: false }`
- `formatHTML`'s `BLOCK` set changes affect ALL existing content wrapped in that tag, not just the new case motivating the change
- Every block insert goes through `_blockInsertChain()`, because a block inserted into an accordion heading, tab title, button, quote citation or image caption splits its container, and one inserted in a pullquote or list item lands where WordPress allows no block
- A container a paste or join must not cross is `isolating`, or ProseMirror replaces or merges it
- An image caption must not be an editing host of its own
- Gap-cursor styling, not doc-model surgery, for the caret next to atomic block nodes
- `marked` is a second, separate IIFE bundle — kept out of `bundle-tiptap.sh` so updating it never touches the editor bundle
- Tiptap is bundled locally as IIFE — `type="module"`/ES `import` silently fails under `file://` in WKWebView and `editorReady` never fires
- Known unfixed edge case: the image link toggle only knows "linked to the file" or "not linked"
- One AI operation at a time: `beginAIOperation` refuses a second with `{ busy: true }`
- Cmd+click opens links, and fragment-only `href`s must be skipped or footnote markers resolve to a blocked `file://` URL
- `ResizableImage` must import `Image` as a named import, or the default export shadows the name
- `ImageNodeView` is a plain JS class, not a React/Svelte component
- `.image-frame` wraps only the `<img>` and handles, so handles align to the image rather than to the wrapper's caption height
- Non-leaf NodeView + NodeSelection: must intercept `stopEvent`
- `window.insertImage` must move the cursor off the caption after `setImage`
- `ResizableImage` has `content: 'inline*'` for captions
- Tiptap node attrs: a per-attribute `parseHTML` stub must return `null`/`undefined` to be a true no-op, not a literal default value
- `ResizableImage`'s per-attribute `parseHTML` can double as a fallback for parse rules with no `getAttrs` of their own
- `<a>` wrapper detection for image links must check for a non-empty `href`, not just `tagName === 'A'`
- Use `state.tr.setNodeMarkup(pos, null, attrs)` to commit image attribute changes
- `#image-toolbar` is `position: fixed`, not an absolute child of the NodeView
- The active `ImageNodeView` lives on the toolbar element as `tb._activeNodeView` — always null-check it, `_hideImageToolbar()` clears it
- The 80 ms delay in `deselectNode()` is what lets a toolbar input take focus before the toolbar hides itself
- The image Reset button restores from the Full-size button's `_sizeData`, and must degrade to clearing constraints when sizes never loaded
- Per-image toolbar controls gated on `requestMediaSizes` data must degrade, not disappear, for images with no `mediaId`
- AI buttons are in the Tiptap toolbar, not the SwiftUI toolbar
- `showAIResult` replaces exactly the selection, never the whole enclosing paragraph
- AI operations detect list/table context
- Strip inter-block whitespace text nodes before inserting AI HTML
- Tiptap's `insertContentAt` inserts an unmarked HTML string verbatim — pass plain text as a text node
- Embeds render as static cards via `EmbedNodeView`, whose `renderHTML` returns a DOM node rather than an array spec
- `FootnotesList`/`FootnoteItem`/`FootnoteMarker` need `priority: 110` to beat the generic `ol`/`li` parse rules — do not remove it
- Footnote numbers in the editor come from CSS counters
- `FootnoteSync`'s `appendTransaction` rebuilds the list children, so deleting a marker deletes its entry and typed text by design
- ProseMirror's parser drops the space at either end of pasted inline content, so a one-line paste into a title, citation, caption or footnote needs its edge spaces put back
- The editor's footnote back-arrow is a NodeView artifact — it is in neither the ProseMirror doc nor the saved HTML, which has its own
- `_ancestorDepth($pos, typeName)` finds the nearest ancestor by node type name; the two cite paths use `_citeHostDepth($pos)` instead
- Blockquote's Enter must bail below its depth guard, or `tr.split` at depth > 1 corrupts tables and lists nested inside the quote
- Blockquote toggle-off strips cite before lifting
- The cite toggle serves blockquote *and* pullquote, though its group still carries the `blockquote-controls` id
- `DELETABLE_BLOCKS` is the single source for all three block-level gestures
- `ContainerExit` must keep `priority: 250`
- Esc reaches the editor keymap before the document-level listeners that close the menus
- A jsdom suite that dispatches into a container needs a `getClientRects` stub in `before()`
- Image-caption Enter uses `handleKeyDown`, not `addKeyboardShortcuts`, so it fires before every keymap plugin
- `_fnPassthrough` allows Backspace/Delete through footnote keyboard guards
- Find & replace decorations use their own `PluginKey('findReplace')` and dispatch meta-only transactions, which do not re-fire `update`
- Stats freeze in code view
- `crypto.randomUUID()` is available in WKWebView on macOS 13+ even with `file://` URLs
- `updateToolbar()` caches its button references at init — never `document.querySelector` inside it, it runs on every keystroke
- A paste is Quill's own only when it carries `data-pm-slice` and its plain text matches Quill's last copy; the marker alone proves nothing, and it is never stripped in the hook
- The table node renders `class="wp-block-table"` on the `<table>` itself, so the passthrough catch-all must not claim a table Quill rendered
- Outside paste must strip `data-quill-*` before the cleanup adds its own
- `aria-hidden` text is visible; only visually-hidden classes are chrome
- Quill's `cite` node is a quote's citation block, so an inline `<cite>` must never reach the parser
- Text after a block at a paste's top level must be wrapped in a `<p>` by the cleanup, or a Quote makes it its citation
- Tiptap's code mark excludes every other mark, so a link or bold around inline code was dropped on the first edit
- `extractFootnotes` splices the list out of the string; re-serializing the DOM undoes the save
- A tab title is edited as a `span`; WebKit leaves a stale caret behind in an editable `<button>`
- A grip drag must leave the pasteboard empty
- WebKit does not autoscroll `#editor-wrap` during a drag
- A section drag uses ⌘ because WebKit never starts a drag from a ⇧-press
- A click outside every line of a block seats the caret at the block's start or end, so `clickSeatTarget` puts it under the pointer
- A press in the page gutter lands on `#editor` or `#editor-wrap`, outside the contenteditable, so it drops focus and typing goes nowhere
- The find shortcut must reject ⌃, or ⌃⌘F opens Find instead of reaching the system
- Change bars compare against Swift's baseline, not the document the editor loaded
- Change bars follow each block's saved origin step by step, not by its HTML
- Tiptap 3's StarterKit adds Link, Underline, TrailingNode and ListKeymap, and all four must stay off
- In Tiptap 3 an inherited `this.parent()` runs once per `.extend()` layer, so a wrapped extension repeats its own override
- The Outline acts on the editor while keyboard focus is in the native pane, so it never focuses the editor and scrolls by hand

## Cross-cutting gotchas that apply here

Full text: `docs/gotchas.md`.

- **Editor link colour is one CSS variable per theme**
- **`Color.wpContentSurface` and `editor.html`'s page colour are one value in two files and must move together**
