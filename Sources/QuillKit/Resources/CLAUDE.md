# Editor resources (editor.html / editor-transforms.js / tiptap-bundle.js)

Implementation gotchas specific to this directory. See the root `CLAUDE.md` for architecture, build/test commands, and cross-cutting conventions.

`outline.js` builds the Outline pane's snapshot (`blocksSnapshot`: one entry per movable top-level block, headings with their `sectionEnd`) as pure functions over the document; its bridge (`setOutlineActive(true|false)`, `moveFromOutline` — one block or a heading's section, at any gap — `deleteFromOutline` — the same two shapes, through `deleteTopLevelBlocks` in `block-move.js` — `undoFromOutline` and `revealTopLevel`) lives in `editor.html` beside `window.moveBlock`. Spec: `docs/superpowers/specs/2026-12-05-document-outline-design.md`, revised by `2026-12-05-outline-single-view-design.md`.

## Gutenberg HTML output

The per-element table of what `toWordPressHTML()` writes is in `docs/gutenberg-html-output.md`; grep it for the element's tag or node name and read that row before changing how the element saves. The unsupported-block wrapper (`blockNeedsWrapping`) is the byte-exact path and the one to reason about first.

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
- An "HTML wrapper: start" or "end" card is saved only with its partner, because the load-time pairing check does not survive an edit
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
- Row 2 lies over the top of the post, so nothing may assume the top of `#editor-wrap` is visible
- Row 2 must not show or hide while a press in the editor is held
- The inline image popover writes what core's popover writes, and is tested against core itself
- Every `#toolbar-row2` group must carry `class="tb-group"`, and an icon-only group `tb-group-icons` too
- A widget decoration next to the caret makes WebKit drop every keystroke, and jsdom/Chromium never show it
- An empty title inside `.wp-block-accordion-heading__toggle` is zero-width, so a click can never seat a caret in it
- Gutenberg invalidates a block when the stored HTML carries anything its `save()` would not regenerate
- An image's non-dimension `style` is carried, not modeled, so `applyImageDimensions` must splice the dimensions into it and keep core's attribute order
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
- An undo from the Outline must post the snapshot itself: Tiptap's `update` has not fired when `editor.commands.undo()` returns, so `_outlineFlush()` finds no timer
- `pushContentToSwift()` returns `footnotes: '[]'` once the post has been edited
- ProseMirror prevents the default of every Enter and Esc, so `defaultPrevented` can't say whether the editor used the key
- Body text has no letter-spacing
- A pass over the whole document on every keystroke asks `_blockHas` first
- On a normal open the loaded document is the change-bar baseline
- A Backspace or Delete guard binds every alias Tiptap runs the same chain under (`_withDeleteAliases`), or ⌃H, ⌥⌫, ⌃D and ⌥⌦ skip it

## Cross-cutting gotchas that apply here

Full text: `docs/gotchas.md`.

- **Editor link colour is one CSS variable per theme**
- **`Color.wpContentSurface` and `editor.html`'s page colour are one value in two files and must move together**
