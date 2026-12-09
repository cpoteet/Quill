# Gallery Grid in the gallery sheet — design

cpoteet/Quill#40. Date: 2026-12-09.

## Intent

WordPress 7.2 lets a Gallery block switch between its classic flexible rows and a CSS grid (the Gallery Grid transform). Quill already loads and saves grid galleries without losing anything (the 7.2 audit), but it can't make one or switch a gallery between the two. This adds that switch to Quill's gallery sheet, and Quill saves what 7.2's editor would save for the same choices.

## Goals

- **The switch:** a **Layout** choice in `GallerySheet`, Rows or Grid, for a new gallery and an edited one.
- **Grid columns:** a fixed count or "fit to width" (core's responsive grid).
- **Switching back:** going from one layout to the other and back restores the first layout's settings, as in core. Rows keeps `columns` and `imageCrop`; grid keeps `columnCount` and `minimumColumnWidth`.
- **Correct reading:** an existing gallery's columns and crop are read from its block comment, so the sheet shows the right values for a grid. This fixes two bugs: the sheet shows a grid's columns and crop wrongly today, and a grid switched back to rows would lose its `columns` and gain `imageCrop:false`.

## Non-goals

- **No switch on the editor's gallery card.** The user chose sheet only. The card stays as it is: a wrapping strip of thumbnails, an image count and Edit….
- **No grid controls beyond the column count.** Minimum column width, auto-fit, manual placement and row count are left to WordPress. Quill keeps whatever values they already have.
- **No grid preview.** The sheet and the card don't draw the grid.

## Anti-goals

- A switch that loses settings: anything that makes rows → grid → rows (or the reverse) end with different `columns`, `imageCrop` or `layout` keys than core's editor would write.
- Changing what an untouched gallery saves. A gallery that is loaded and not edited in the sheet still saves byte for byte, through `sourceHTML`.

## How core behaves (WordPress 7.2, checked in the `quill-showcase` Studio site's `block-library.js` and in npm `@wordpress/block-library` 12.0.0)

- **The saved markup.** A grid gallery is `layout: {type: "grid"}` in the comment, and the saved HTML has no layout class. Rows is `layout` absent or `type` `flex` (`isGalleryFlexLayout`, the same rule as Quill's `galleryUsesFlexLayout`).
- **The inserter makes rows.** The `gallery-flex` and `gallery-grid` variations are transform-only, so a new gallery has no `layout` key. Switching to Grid sets `layout` to `{type: "grid"}`, which is the responsive grid.
- **Switching back.** Switching to Rows sets `layout` to `{type: "flex"}`. The layout attribute has no default, so the key stays in the comment.
- **Core carries the grid's settings across a switch** (`edit.jsx` 192–231). On any change of layout type, a `columnCount` above 0 and a string `minimumColumnWidth` move into the new layout object unless it already has them. Grid → rows with 3 columns gives `{"type":"flex","columnCount":3}`.
- **Rows-only attributes stay put.** A grid draws no `columns-*` or `is-cropped` class, but `columns` and `imageCrop` stay in the comment untouched.
- **Grid columns** (`block-editor` `layouts/grid.tsx`):
  - `columnCount` alone gives exactly that many columns.
  - `columnCount` with `minimumColumnWidth` makes the count a ceiling; core labels it "Max. columns".
  - Neither gives a responsive grid with a 12rem minimum.
- **Key order.** Core writes comment keys in block.json attribute order (`getCommentAttributes`): `images`, `ids`, `dynamicContent`, `navigationButtonType`, `shortCodeTransforms`, `columns`, `caption`, `imageCrop`, `randomOrder`, `fixedHeight`, `linkTarget`, `linkTo`, `sizeSlug`, `allowResize`, `aspectRatio`. The supports attributes (`align`, `className`, `layout`, …) follow.

## Approaches considered

- **A. The gallery node owns its layout (chosen).**
  - `galleryBlock` gets a `layout` attribute next to `columns` and `cropped`, and all three are read from the comment on load.
  - The save pass writes `columns`, `imageCrop`, `linkTo` and `layout` from the node for every layout, in core's order.
  - The sheet just sets values.
  - Trade-off: it reworks the grid handling the 7.2 audit added ("a grid carries `columns` and `imageCrop` from its comment"), so more gallery tests change.
- **B. Layout stays in the carried comment.** The sheet edits `layout` through a new key-aware helper in place of `withKeys`, and the loader gets a patch to read a grid's columns and crop from the comment. It's a smaller change, but the layout, columns and crop then live in two places that must agree. That disagreement is what caused both bugs above, and a new sheet-inserted gallery needs a separate path.

The user picked A.

## Design

### Editor node (`editor.html`, `galleryBlock`)

- **The new `layout` attribute** (default `null`) holds the comment's `layout` object, unchanged.
- **`parseHTML` reads from the comment** (`data-quill-block-attrs`, or `blockCommentAttrsJSON`):
  - `columns` from the comment's `columns`, `null` when absent;
  - `cropped` from `imageCrop`, `true` when absent;
  - `layout` from `layout`.
  - When the figure has no comment (pasted HTML, a classic gallery), it falls back to today's class reading.
- **`renderHTML`** keeps using `galleryUsesFlexLayout`, now fed `{ layout: node.attrs.layout }`, to decide whether to draw `columns-*` and `is-cropped`.

### Save (`editor-transforms.js`, the gallery pass in `toWordPressHTML`)

- **Where the values come from.** The node writes its `columns`, `cropped` and `layout` onto the rendered figure as data attributes, following the `data-autoclose` pattern, and the save pass reads and removes them. The save pass then owns `columns`, `imageCrop`, `linkTo` and `layout` for every layout:
  - `columns` is written when not `null`;
  - `imageCrop: false` is written when not cropped;
  - `layout` is written when the node has one.
- **Key order.** Owned and carried keys come out in core's order: the gallery's block.json order first, then the supports keys.
  - **Mixed-in keys.** An owned key new to the comment must land at its block.json position among the carried keys, not at the end as `overlayCarried` places it today. This also fixes a gap today: a new uncropped gallery writes `"linkTo":"none","imageCrop":false` where core writes `"imageCrop":false,"linkTo":"none"`.
  - **Where `layout` goes.** Checked with 7.2's serializer: core's full order for the gallery is `images, ids, dynamicContent, navigationButtonType, shortCodeTransforms, columns, caption, imageCrop, randomOrder, fixedHeight, linkTarget, linkTo, sizeSlug, allowResize, aspectRatio, backgroundColor, textColor, gradient, align, lock, anchor, className, borderColor, style, layout, metadata`. So `layout` goes before `metadata`, where `overlayCarried`'s append would put it after.
- **An untouched gallery** still goes through `sourceHTML` and comes back byte for byte. Its rendered figure is the verbatim source and carries none of the node's data attributes, so with none present the pass keeps today's behaviour: every key is carried from the comment.

### Sheet ↔ editor payload

- **From the editor to the sheet.** `window.editGallery` sends `columns` and `cropped` as today, plus three plain values: `grid` (the layout type is `grid`), `columnCount` (a whole number above 0, or `null`) and `capsColumns` (the layout has a string `minimumColumnWidth`). `GalleryEdit` gains those three.
- **From the sheet to the editor.** `PostEditorView.galleryPayload` sends `grid` and `columnCount` back for both a new gallery and an edited one. A new gallery made as a grid sends `columns: null, cropped: true`, as core's inserter leaves them unset.
- **Applying it.** `insertGallery` (new) and `replaceEditedGallery` (edit) set the node's `layout` to `galleryLayoutFor(previous, type, columnCount)`. Their `withKeys` rewrite of `linkTo`, `sizeSlug` and `ids` stays as it is.
- **Where the switch logic lives.** In JavaScript: one pure function, `galleryLayoutFor`, in `editor-transforms.js`. Swift sends only the choice, because a Swift dictionary can't keep the layout object's keys in core's order. Switching type:
  - **Rows → Grid:** `layout` becomes `{type: "grid"}` plus any `columnCount` above 0 and string `minimumColumnWidth` from the old layout.
  - **Grid → Rows:** `layout` becomes `{type: "flex"}` plus the same carried keys.
  - **Never switched:** a rows gallery with no `layout` that is never switched keeps `layout` absent.
  - **Untouched keys survive:** every other key of a layout object the user didn't switch (`autoFit`, `isManualPlacement`, `rowCount`, …) is kept. Keys in the old layout other than the two above are dropped on a switch, as core does when a variation replaces the object.
  - **Order:** the keys keep core's order: `type` first, then the carried ones in the order the effect adds them (`columnCount`, `minimumColumnWidth`).
- **What each layout keeps.** `columns` and `cropped` are always sent and kept, whichever layout is showing, so a later switch back restores them.

### Sheet (`GallerySheet.swift`, the settings column)

A **Layout** section goes at the top of the settings column, above Columns: a segmented control with Rows and Grid.

- **Rows:** Columns and Crop exactly as today.
- **Grid:**
  - **Columns:** a **Fit to width** switch, on when `layout.columnCount` is absent. Turning it off shows the stepper (1–8) at the last count or 3, which writes `layout.columnCount`. Turning it back on removes `columnCount`.
  - **With a minimum column width.** When the layout has `minimumColumnWidth`, the section label reads "Max. Columns" and the stepper writes the same key.
  - **Crop:** replaced by one line of secondary text: "Grids don't crop images."
- **New galleries** open on Rows, as in core's inserter.

```
LAYOUT
[ Rows | Grid ]

COLUMNS
Fit to width  (●  )
– 3 +                ← shown when Fit to width is off

Grids don't crop images.

LINK TO   …
SIZE      …
```

## Testing

- **The reference.** Expected markup for every case comes from 7.2's serializer via `Scripts/wp-validator.js` (`parse`, set attributes, `serialize`). The carry-across-switch step is core's editor effect, not the serializer, so tests apply it to the attributes by hand, as described above, before serializing.
- **JS (`Scripts/test-editor-gallery.js`).** Through `editGallery` → `insertGallery({replace: true})` then save, each matching 7.2's serializer byte for byte:
  - a new rows gallery, with crop off (this covers the key-order fix);
  - a new grid gallery, fit to width;
  - a new grid gallery with a column count;
  - `settings-gallery.html`'s gallery switched to grid and back to rows: columns and crop intact, `layout` `{type: "flex"}`;
  - `settings-gallery-grid.html`'s first gallery switched to rows (`"columns":2` kept, no `imageCrop:false` added) and back, plus a version with a `columnCount` that carries;
  - a grid with `minimumColumnWidth` and an unrelated `autoFit`, given a new count, keeps both.
- **The existing grid tests** in `test-editor-gallery.js` and `test-editor.js` are updated to the new ownership. The byte-for-byte rebuild of both gallery fixtures must still pass.
- **JS, pure.** Unit tests cover `galleryLayoutFor`.
- **Swift.** Unit tests cover `GalleryEdit` decoding `grid`, `columnCount` and `capsColumns`, and `galleryPayload` sending `grid` and `columnCount` for new and edited galleries.
- **Real WebKit.** `./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"` passes.
- **Manual, on the Studio site.** Make a grid gallery in Quill, publish it, and check the front end draws a grid. Switch it to rows and back, and open it in the block editor to check that the block is valid.

## Docs and housekeeping

- `docs/gutenberg-html-output.md`: the gallery row describes the node owning `layout`, `columns` and `imageCrop`, and the key order.
- `docs/testing-plan.md`: suite counts.
- `site/docs.html`: the gallery section describes the Layout choice (read `site/CLAUDE.md` first).
- `Sources/QuillKit/Views/Media/CLAUDE.md`: the edit-mode payload note mentions `layout`.
- `node Scripts/build-live-demo.js`: the live demo copies the real `editor.html` and `editor-transforms.js`, so `./test.sh` fails on a stale `site/demo` until it is rebuilt.

## Left to the builder

- **How the node hands `columns`, `cropped` and `layout` to the save pass:** data attributes are the proposal; another existing channel is fine if one fits better.
- **How to put mixed-in keys in core's order:** a gallery key-order function in `editor-transforms.js`, or extending `overlayCarried` with an optional order.
- **Exact sheet spacing and copy**, within the sketch above.
