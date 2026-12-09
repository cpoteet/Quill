# Gallery Grid Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the gallery sheet switch a gallery between rows and WordPress 7.2's Gallery Grid. Quill then saves what 7.2's editor would.

**Architecture:**
- **The node owns its layout.** `galleryBlock` holds `layout` beside `columns` and `cropped`, and all three are read from the block comment on load.
- **The save pass owns the keys.** It writes `columns`, `imageCrop`, `linkTo` and `layout` from the node, in core's key order.
- **Switching** goes through one pure JS function, `galleryLayoutFor`. Swift sends only the user's choice (`grid`, `columnCount`).

**Tech Stack:** Tiptap/ProseMirror in `editor.html`, plain-script `editor-transforms.js`, Node `node:test` + jsdom, Swift 6 / SwiftUI, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-09-gallery-grid-design.md`

## Global Constraints

- **Never commit.** The user commits on request (with a Codex review first). Each task ends at a checkpoint: suites green, changes left in the working tree.
- **Work on `main`.**
- **New globals are `function` declarations, not top-level `const`**, or `editor.html` can't reach them as `window.x` (CLAUDE.md gotcha).
- **Markup checks are against 7.2's serializer:**
  - `resaved(block) === block` on the gallery block alone and `problems(out)` empty, from `Scripts/wp-validator.js`;
  - `commentAttributes(out)` for exact attribute values.
- **Core's gallery comment key order** (checked against 7.2's serializer): `images, ids, dynamicContent, navigationButtonType, shortCodeTransforms, columns, caption, imageCrop, randomOrder, fixedHeight, linkTarget, linkTo, sizeSlug, allowResize, aspectRatio, backgroundColor, textColor, gradient, align, lock, anchor, className, borderColor, style, layout, metadata`.
- **Sheet copy:**
  - section labels "Layout", "Columns", "Max. Columns";
  - segments "Rows" and "Grid";
  - toggle "Fit to width";
  - note "Grids don't crop images."
- **Build and run after a code change** with exactly `pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && open Quill.app`.

## Review Focus

1. **The node's private settings attribute (`data-quill-gallery`) must never reach saved HTML or code view.** It is Quill-internal, like `data-autoclose`. Test: Task 2, "the node's settings never reach the saved HTML".
2. **A gallery with no block comment (pasted, classic) still loads its columns and crop.** The comment is absent, so the classes must be the fallback. Test: Task 2, "a gallery with no comment reads columns and crop from its classes", and the existing `test-editor.js` "cropped=false omits is-cropped class and sets imageCrop:false".
3. **A sheet payload without `grid` (the shape every existing test sends) leaves the layout alone.** A grid must not quietly become rows. Test: Task 3, "a replace without a layout choice keeps the layout", and the existing "an edit in the gallery sheet keeps its columns…" test.
4. **Grid settings Quill doesn't edit survive a column-count change** (`minimumColumnWidth`, `autoFit`), and are dropped on a type switch exactly as core drops them. Test: Task 1's `galleryLayoutFor` cases and Task 3, "a grid with a minimum width keeps it and autoFit when its count changes".
5. **Opening a gallery the sheet just made as a grid shows Grid again.** This is the round trip through `editGallery`. Test: Task 3, "a new grid gallery reopens in the sheet as a grid".

---

### Task 1: Layout switch and key order, as pure functions

**Files:**
- Modify: `Sources/QuillKit/Resources/editor-transforms.js`: add three functions beside `galleryUsesFlexLayout` (~line 215), and add all three to `module.exports` (line 2184).
- Test: `Scripts/test-editor-gallery.js`: a new `describe('gallery layout and key order', …)` block at the end.

**Interfaces:**
- Produces: `galleryLayoutFor(previous, type, columnCount)`
  - Takes the previous layout (`object|null`), `type` (`'flex'|'grid'`) and `columnCount` (`number|null|undefined`).
  - Returns a new layout `object|null` and never mutates `previous`.
- Produces: `galleryAttrOrder() -> string[]`, core's key order from Global Constraints.
- Produces: `orderGalleryAttrs(attrs) -> object`, the same entries with known keys in `galleryAttrOrder()` order. Unknown keys go after them in their original relative order.

- [ ] **Step 1: Write the failing tests**

```js
describe('gallery layout and key order', () => {
  const lay = (...args) => JSON.stringify(win.galleryLayoutFor(...args))
  test('a rows gallery never switched keeps no layout', () => {
    assert.equal(win.galleryLayoutFor(null, 'flex', undefined), null)
    assert.equal(lay({ type: 'flex' }, 'flex', undefined), '{"type":"flex"}')
  })
  test('switching to grid starts responsive, or with the chosen count', () => {
    assert.equal(lay(null, 'grid', null), '{"type":"grid"}')
    assert.equal(lay(null, 'grid', 3), '{"type":"grid","columnCount":3}')
  })
  test('a type switch carries columnCount and minimumColumnWidth, in core order, and drops the rest', () => {
    assert.equal(lay({ type: 'grid', columnCount: 3 }, 'flex', undefined), '{"type":"flex","columnCount":3}')
    assert.equal(lay({ type: 'grid', minimumColumnWidth: '10rem', columnCount: 4, autoFit: true }, 'flex', undefined),
      '{"type":"flex","columnCount":4,"minimumColumnWidth":"10rem"}')
    assert.equal(lay({ type: 'flex', columnCount: 3 }, 'grid', 3), '{"type":"grid","columnCount":3}')
    assert.equal(lay({ type: 'grid', columnCount: 0, minimumColumnWidth: 7 }, 'flex', undefined), '{"type":"flex"}')
  })
  test('Fit to width after a switch removes the carried count', () => {
    assert.equal(lay({ type: 'flex', columnCount: 3 }, 'grid', null), '{"type":"grid"}')
  })
  test('a count change on a grid keeps every other key in place', () => {
    assert.equal(lay({ type: 'grid', columnCount: 3, autoFit: true, minimumColumnWidth: '12rem' }, 'grid', 5),
      '{"type":"grid","columnCount":5,"autoFit":true,"minimumColumnWidth":"12rem"}')
    assert.equal(lay({ type: 'grid', minimumColumnWidth: '12rem' }, 'grid', 2), '{"type":"grid","minimumColumnWidth":"12rem","columnCount":2}')
    assert.equal(lay({ type: 'grid', columnCount: 3 }, 'grid', null), '{"type":"grid"}')
  })
  test('the previous layout is not mutated', () => {
    const prev = { type: 'grid', columnCount: 3 }
    win.galleryLayoutFor(prev, 'flex', undefined)
    assert.deepEqual(prev, { type: 'grid', columnCount: 3 })
  })
  test('galleryAttrOrder matches the installed core/gallery registration', () => {
    const { getBlockType } = require('@wordpress/blocks')
    assert.deepEqual(win.galleryAttrOrder(), Object.keys(getBlockType('core/gallery').attributes))
  })
  test('orderGalleryAttrs puts known keys in core order and unknown keys last', () => {
    const out = win.orderGalleryAttrs({ metadata: { name: 'G' }, linkTo: 'none', plugin: 1, layout: { type: 'grid' }, imageCrop: false, columns: 2 })
    assert.deepEqual(Object.keys(out), ['columns', 'imageCrop', 'linkTo', 'layout', 'metadata', 'plugin'])
  })
})
```

- [ ] **Step 2: Run them and see them fail**

Run: `node --test Scripts/test-editor-gallery.js`
Expected: the new tests FAIL with `win.galleryLayoutFor is not a function` (and the same for the other two); every existing test passes.

- [ ] **Step 3: Implement the three functions in `editor-transforms.js`**

`galleryLayoutFor` rules (from the spec):
- **The previous type.** It is `previous?.type`, and `null` or an absent `previous` counts as `'flex'`.
- **Same type:** `previous` and `type === 'flex'` with `columnCount === undefined` returns `null`. Otherwise copy `{ ...previous }` (or `{ type }` when `previous` is `null`).
- **Different type:** build `{ type }`, then add `columnCount` if `Number.isInteger(previous.columnCount) && previous.columnCount > 0`, then `minimumColumnWidth` if it is a string.
- **Then the count:** if `columnCount` is a number, set it (spreading keeps an existing key's position, and a new key goes last). If it is `null`, delete it. If `undefined`, leave it.

`galleryAttrOrder` returns the literal array from Global Constraints. `orderGalleryAttrs` is a stable sort by index, with unknown keys ranked last.

- [ ] **Step 4: Run them and see them pass**

Run: `node --test Scripts/test-editor-gallery.js`
Expected: all PASS.

- [ ] **Step 5: Checkpoint.** No commit.

---

### Task 2: The node owns `layout`, `columns` and `cropped`; save writes them in core order

**Files:**
- Modify: `Sources/QuillKit/Resources/editor.html`:
  - `galleryBlock.addAttributes` (~line 2623): add `layout: { default: null }`.
  - `parseHTML` `getAttrs` (~lines 2677–2690): read `columns`, `cropped` and `layout` from the comment.
  - `renderHTML` (~lines 2707–2716): feed `{ layout: node.attrs.layout }` to `galleryUsesFlexLayout`, and set `data-quill-gallery`.
- Modify: `Sources/QuillKit/Resources/editor-transforms.js`, the gallery pass (~lines 1117–1162).
- Test: `Scripts/test-editor-gallery.js`, inside the existing `describe('galleryBlock — a Gallery Grid (WordPress 7.2)', …)`. Add `resaved` to the `wp-validator` require on line 18.

**Interfaces:**
- Consumes: `orderGalleryAttrs` (Task 1).
- Produces: node attr `layout` (`object|null`) on `galleryBlock`.
- Produces: the rendered gallery figure carries `data-quill-gallery='{"columns":…,"cropped":…,"layout":…}'` on the rebuild path. A gallery kept verbatim from post content has none; one re-parsed from Quill's own HTML keeps it inside its `sourceHTML` (Task 2 ruling).

- [ ] **Step 1: Write the failing tests**

```js
const firstGallery = () => { let n = null; editor.state.doc.descendants(node => { if (!n && node.type.name === 'galleryBlock') n = node }); return n }
const rebuild = (patch = {}) => {
  const tr = editor.state.tr
  editor.state.doc.descendants((node, pos) => {
    if (node.type.name === 'galleryBlock') tr.setNodeMarkup(pos, null, { ...node.attrs, ...patch, sourceHTML: null })
  })
  editor.view.dispatch(tr)
}
// Only the gallery block, so resaved() compares Quill's gallery with core's and not the editor's trailing paragraph.
const galleryBlockOf = out => out.match(/<!-- wp:gallery[\s\S]*?<!-- \/wp:gallery -->/)[0]

test('a grid gallery loads its columns, crop and layout from its comment', () => {
  win.setContent(src)
  const node = firstGallery()
  assert.equal(node.attrs.columns, 2)
  assert.equal(node.attrs.cropped, true)
  assert.deepEqual(node.attrs.layout, { type: 'grid' })
})

test('a gallery with no comment reads columns and crop from its classes', () => {
  win.setContent('<figure class="wp-block-gallery has-nested-images columns-4 is-cropped"><figure class="wp-block-image size-large"><img src="https://x.test/a.jpg" alt=""/></figure></figure>')
  const node = firstGallery()
  assert.equal(node.attrs.columns, 4)
  assert.equal(node.attrs.cropped, true)
  assert.equal(node.attrs.layout, null)
})

test('a new uncropped gallery writes imageCrop before linkTo, as core does', () => {
  win.setContent('')
  win.insertGallery(JSON.stringify({ images: [{ id: 5, url: 'https://x.test/a.jpg', alt: '' }], columns: 3, cropped: false, linkTo: 'none', sizeSlug: 'large' }))
  const out = saveOf()
  assert.match(out, /<!-- wp:gallery \{"columns":3,"imageCrop":false,"linkTo":"none"\} -->/)
  assert.equal(resaved(galleryBlockOf(out)), galleryBlockOf(out))
})

test('layout lands before metadata, as core orders it', () => {
  win.setContent(fixture('settings-gallery.html').replace('{"columns":2,"linkTo":"none"}', '{"columns":2,"linkTo":"none","metadata":{"name":"G"}}'))
  rebuild({ layout: { type: 'grid' } })
  const out = saveOf()
  assert.match(out, /\{"columns":2,"linkTo":"none","layout":\{"type":"grid"\},"metadata":\{"name":"G"\}\}/)
  assert.deepEqual(problems(out), [])
})

test('the node\'s settings never reach the saved HTML', () => {
  win.setContent(src)
  rebuild()
  assert.doesNotMatch(saveOf(), /data-quill-gallery/)
})
```

- [ ] **Step 2: Run them and see them fail**

Run: `node --test Scripts/test-editor-gallery.js`
Expected: the first and the two order tests FAIL (`columns` is `null`; `imageCrop` after `linkTo`; `layout` missing). The "no comment" and "never reach" tests may already pass; keep them as guards.

- [ ] **Step 3: Implement the parse in `editor.html`**

Parse the comment JSON once (`el.getAttribute('data-quill-block-attrs') || blockCommentAttrsJSON(el)`, the same source `carriedClasses` uses). Then:
- **With a comment:**
  - `columns` is `Number.isInteger(c.columns) ? c.columns : null`;
  - `cropped` is `c.imageCrop !== false`;
  - `layout` is the comment's `layout` object, or `null`.
- **With no comment:** keep today's class reading, with `layout: null`.

- [ ] **Step 4: Implement the render in `editor.html`**

- **Rebuild path:** set `figure.setAttribute('data-quill-gallery', JSON.stringify({ columns, cropped, layout }))` from node attrs.
- **Which layout decides the flex classes:** use `node.attrs.layout` for `galleryUsesFlexLayout` in place of the parsed `blockAttrs`.

- [ ] **Step 5: Implement the save in `editor-transforms.js`**

**When the figure has `data-quill-gallery`:**
- Read it, and remove the attribute before wrapping.
- Build the owned attrs: `columns` when not `null`, `imageCrop: false` when not cropped, `linkTo` (today's rule), and `layout` when not `null`.
- Merge with `mergeCarried(figure, owned, ['columns', 'imageCrop', 'linkTo', 'layout'])`, then pass the result through `orderGalleryAttrs`.

**When it doesn't** (the `sourceHTML` path): keep today's code, unchanged.

The `sizeSlug` rule stays as it is.

- [ ] **Step 6: Run the gallery and editor suites and see them pass**

Run: `node --test Scripts/test-editor-gallery.js && node --test Scripts/test-editor.js`
Expected: all PASS, including the existing byte-for-byte rebuilds of `settings-gallery.html` and `settings-gallery-grid.html`, and `test-editor.js` "cropped=false omits is-cropped class and sets imageCrop:false".

- [ ] **Step 7: Checkpoint.** No commit.

---

### Task 3: Editor bridge — report the layout to the sheet, apply the choice

**Files:**
- Modify: `Sources/QuillKit/Resources/editor.html`:
  - `window.editGallery` (~line 7951);
  - `replaceEditedGallery` (~line 7983);
  - `window.insertGallery` (~line 8055).
- Test: `Scripts/test-editor-gallery.js`, a new `describe('gallery sheet — Rows and Grid', …)`.

**Interfaces:**
- Consumes: `galleryLayoutFor` (Task 1) and node attr `layout` (Task 2).
- Produces: the `insertGallery` message `edit` object gains:
  - `grid: boolean`, true when `layout.type === 'grid'`;
  - `columnCount: number|null`, `layout.columnCount` when it is a whole number above 0, whatever the type, so a switch back shows it;
  - `capsColumns: boolean`, true when `typeof layout.minimumColumnWidth === 'string'`.
- Produces: the `window.insertGallery` payload accepts `grid: boolean` and `columnCount: number|null`, both optional.
  - **Edit:** `layout = payload.grid === undefined ? node.attrs.layout : galleryLayoutFor(node.attrs.layout, payload.grid ? 'grid' : 'flex', payload.grid ? payload.columnCount ?? null : undefined)`.
  - **New gallery:** the same with `previous` `null`.

- [ ] **Step 1: Write the failing tests**

A `posted` capture via `win.webkit = { messageHandlers: { insertGallery: { postMessage: m => posted.push(m) } } }` in `before`/`after`, plus a helper:

```js
// Opens the first gallery in the "sheet", sends back what it got plus `change`, and returns the saved post.
function editFirst(change) {
  let pos = -1
  editor.state.doc.descendants((node, at) => { if (pos < 0 && node.type.name === 'galleryBlock') pos = at })
  win.editGallery(pos)
  const { edit } = posted.at(-1)
  win.insertGallery(JSON.stringify({ replace: true, keepLinks: true, images: edit.images, columns: edit.columns, cropped: edit.cropped, linkTo: edit.linkTo, ...change }))
  return win.extractFootnotes(win.toWordPressHTML(editor.getHTML())).content
}
const galleryComment = out => out.match(/<!-- wp:gallery (\{.*?\}) -->/)[1]
```

Every "`resaved` equality" below compares `galleryBlockOf(out)` (Task 2's helper) with `resaved(galleryBlockOf(out))`.

Tests and their assertions:
- **'editGallery reports a grid's layout':** on `settings-gallery-grid.html`, `posted.at(-1).edit` has `grid: true, columnCount: null, capsColumns: false, columns: 2, cropped: true`.
- **'a replace without a layout choice keeps the layout':** on the grid fixture, `editFirst({})` keeps `"layout":{"type":"grid"}` in the first gallery's comment.
- **'the grid fixture switched to rows keeps its columns and adds no imageCrop':** `galleryComment(editFirst({ grid: false }))` equals `{"columns":2,"linkTo":"attachment","sizeSlug":"medium","align":"wide","className":"is-style-framed","layout":{"type":"flex"}}`, and `resaved(out) === out`.
- **'a rows gallery switched to grid and back keeps its columns and crop':** on `settings-gallery.html`:
  - after `editFirst({ grid: true, columnCount: null })`, the comment is `{"columns":2,"linkTo":"attachment","sizeSlug":"medium","align":"wide","className":"is-style-framed","layout":{"type":"grid"}}`;
  - after a second `editFirst({ grid: false })`, the same with `"layout":{"type":"flex"}`;
  - `resaved` equality both times.
- **'a grid's column count carries to rows and back':** on the grid fixture:
  - `editFirst({ grid: true, columnCount: 3 })` gives `"layout":{"type":"grid","columnCount":3}`;
  - then `editFirst({ grid: false })` gives `"layout":{"type":"flex","columnCount":3}`;
  - then `editFirst({ grid: true, columnCount: 3 })` gives `"layout":{"type":"grid","columnCount":3}`.
- **'a grid with a minimum width keeps it and autoFit when its count changes':** on the grid fixture with its first comment's `"layout":{"type":"grid"}` replaced by `"layout":{"type":"grid","minimumColumnWidth":"10rem","autoFit":true}`:
  - `posted` reports `capsColumns: true`;
  - `editFirst({ grid: true, columnCount: 4 })` gives `"layout":{"type":"grid","minimumColumnWidth":"10rem","autoFit":true,"columnCount":4}`.
- **'a new gallery made as a grid saves what core's inserter and transform would':**
  - `insertGallery({ images: [{ id: 5, url: 'https://x.test/a.jpg', alt: '' }], columns: null, cropped: true, linkTo: 'none', sizeSlug: 'large', grid: true, columnCount: null })` gives the comment `{"linkTo":"none","layout":{"type":"grid"}}`, with `resaved` equality and `problems` empty;
  - with `columnCount: 4` it gives `{"linkTo":"none","layout":{"type":"grid","columnCount":4}}`.
- **'a new grid gallery reopens in the sheet as a grid':** after the `columnCount: 4` insert, `editGallery` posts `grid: true, columnCount: 4`.

- [ ] **Step 2: Run them and see them fail**

Run: `node --test Scripts/test-editor-gallery.js`
Expected: the new tests FAIL (`grid` undefined in the posted edit; the layout unchanged by a choice). Existing tests pass.

- [ ] **Step 3: Implement the three bridge changes in `editor.html`** per the Interfaces block. The `withKeys` rewrite of `ids`, `sizeSlug` and `linkTo` stays as it is.

- [ ] **Step 4: Run them and see them pass**

Run: `node --test Scripts/test-editor-gallery.js`
Expected: all PASS.

- [ ] **Step 5: Checkpoint.** No commit.

---

### Task 4: Swift — payload, decoding and the sheet's Layout section

**Files:**
- Modify: `Sources/QuillKit/Views/Media/GalleryEdit.swift`. `GalleryEdit` gains `grid: Bool`, `columnCount: Int?` and `capsColumns: Bool`, with a custom `init(from:)` that uses `decodeIfPresent` with defaults `false`, `nil` and `false`. The memberwise `init` gains the three, defaulted, so existing callers compile.
- Modify: `Sources/QuillKit/Views/Editor/PostEditorView.swift`:
  - `galleryPayload` (line 1708) gains `grid: Bool, columnCount: Int?` before `editing:`;
  - the `GallerySheet` call site (line 271) passes them through.
- Modify: `Sources/QuillKit/Views/Media/GallerySheet.swift`:
  - the `onInsert` closure type, in both places, becomes `(_ images: [GallerySelection], _ columns: Int?, _ cropped: Bool, _ linkTo: String, _ sizeSlug: String, _ grid: Bool, _ columnCount: Int?) -> Void`, in the same order as `galleryPayload`;
  - new `@State grid` and `columnCount`, initialised from `editing` (new gallery: `false`, `nil`);
  - a Layout section in `gallerySettings`.
- Test: `Tests/QuillTests/PostEditorHelpersTests.swift`, the `GalleryEditTests` suite.

**Interfaces:**
- Consumes: the `edit` keys `grid`, `columnCount` and `capsColumns`, and the payload keys `grid` and `columnCount` (Task 3).
- Produces: `PostEditorView.galleryPayload(selections:columns:cropped:linkTo:sizeSlug:grid:columnCount:editing:) -> [String: Any]`.
  - It always sets `"grid"` (Bool) and `"columnCount"` (Int, or `NSNull`).
  - A new gallery with `grid == true` sends `"columns": NSNull()` and `"cropped": true`, whatever was passed.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func galleryEditDecodesAGridLayout() {
    let body: [String: Any] = ["edit": [
        "images": [["id": 1, "url": "u", "sizeSlug": "large"]],
        "columns": 2, "cropped": true, "linkTo": "none",
        "grid": true, "columnCount": 3, "capsColumns": true,
    ]]
    let decoded = GalleryEdit(body: body)
    #expect(decoded?.grid == true)
    #expect(decoded?.columnCount == 3)
    #expect(decoded?.capsColumns == true)
}

@Test func galleryEditWithoutALayoutIsRows() {
    let body: [String: Any] = ["edit": [
        "images": [["id": 1, "url": "u", "sizeSlug": "large"]],
        "columns": 2, "cropped": true, "linkTo": "none",
    ]]
    let decoded = GalleryEdit(body: body)
    #expect(decoded?.grid == false)
    #expect(decoded?.columnCount == nil)
    #expect(decoded?.capsColumns == false)
}

@Test func galleryPayloadForANewGridLeavesColumnsAndCropUnset() throws {
    let payload = PostEditorView.galleryPayload(
        selections: [GallerySelection(media: try media(id: 1), alt: "", caption: "")],
        columns: 3, cropped: false, linkTo: "none", sizeSlug: "large", grid: true, columnCount: nil, editing: nil)
    #expect(payload["grid"] as? Bool == true)
    #expect(payload["columnCount"] is NSNull)
    #expect(payload["columns"] is NSNull)
    #expect(payload["cropped"] as? Bool == true)
}

@Test func galleryPayloadForANewRowsGalleryKeepsItsColumns() throws {
    let payload = PostEditorView.galleryPayload(
        selections: [GallerySelection(media: try media(id: 1), alt: "", caption: "")],
        columns: nil, cropped: true, linkTo: "none", sizeSlug: "large", grid: false, columnCount: nil, editing: nil)
    #expect(payload["grid"] as? Bool == false)
    #expect(payload["columns"] as? Int == 3)
}

@Test func galleryPayloadForAnEditSendsTheLayoutChoice() throws {
    let existing = image(id: 1, url: "u")
    let payload = PostEditorView.galleryPayload(
        selections: [GallerySelection(existing: existing, media: try media(id: 1), id: 1)],
        columns: 2, cropped: false, linkTo: "none", sizeSlug: "large", grid: true, columnCount: 4, editing: edit([existing]))
    #expect(payload["grid"] as? Bool == true)
    #expect(payload["columnCount"] as? Int == 4)
    #expect(payload["columns"] as? Int == 2)
    #expect(payload["cropped"] as? Bool == false)
}
```

Add `grid: false, columnCount: nil` to the existing `galleryPayloadKeepsDefaultColumnsWhenUntouched` call. Match the `GallerySelection` initializer for a new pick to the one in `GallerySheet.toggle`.

- [ ] **Step 2: Run them and see them fail**

Run: `swift test --filter GalleryEditTests`
Expected: compile errors for the new `galleryPayload` parameters and `GalleryEdit` members.

- [ ] **Step 3: Implement `GalleryEdit` and `galleryPayload`** per the Interfaces block.

- [ ] **Step 4: Run them and see them pass**

Run: `swift test --filter GalleryEditTests`
Expected: all PASS.

- [ ] **Step 5: Implement the sheet's Layout section in `GallerySheet.gallerySettings`**

**Layout section:** first in the settings column, `SectionLabel("Layout")` over a segmented `Picker` with "Rows" (`false`) and "Grid" (`true`) bound to `grid`.

**When `grid` is false:** the Columns and Crop sections are exactly as today.

**When `grid` is true:**
- **Label:** `SectionLabel(editing?.capsColumns == true ? "Max. Columns" : "Columns")`.
- **Fit to width:** `Toggle("Fit to width", isOn:)`, `.toggleStyle(.switch)`, is on when `columnCount == nil`. Turning it off sets `columnCount = 3`. Turning it on sets `nil`.
- **Stepper:** shown when `columnCount != nil`, `in: 1...8`, bound to `columnCount`.
- **Crop:** in its place, `Text("Grids don't crop images.")` in `.secondary`, `.font(.callout)`.

**Passing it on:** pass `grid` and `columnCount` to `onInsert` at the action bar.

- [ ] **Step 6: Build and run**

Run: `pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && open Quill.app`
Expected: the build succeeds and Quill opens. If the build fails, report the error and don't open.

- [ ] **Step 7: Checkpoint.** No commit.

---

### Task 5: Docs, live demo, full verification

**Files:**
- Modify: `docs/gutenberg-html-output.md`, the gallery row (line 22). Say that:
  - the node owns `columns`, `imageCrop`, `linkTo` and `layout` for every layout, read from the comment (classes only without one);
  - keys are written in core's order (`orderGalleryAttrs`);
  - `data-quill-gallery` is Quill-internal and stripped;
  - editing applies `galleryLayoutFor`.

  Replace the sentence saying a grid's `columns` and `imageCrop` "come from the carried comment".
- Modify: `Sources/QuillKit/Views/Media/CLAUDE.md`. The edit-mode payload note mentions `grid` and `columnCount`, and that a new grid sends `columns: null, cropped: true`.
- Modify: `site/docs.html`, the Galleries section (line 366 onward). Read `site/CLAUDE.md` first. Describe the Layout choice: Rows or Grid, Fit to width or a column count, and grids don't crop.
- Modify: `docs/testing-plan.md`, the gallery JS suite and Swift test counts.
- Regenerate: `site/demo/` via `node Scripts/build-live-demo.js`.

- [ ] **Step 1: Update the four docs** as listed.
- [ ] **Step 2: Rebuild the live demo**

Run: `node Scripts/build-live-demo.js`
Expected: it exits 0 and rewrites `site/demo/`.

- [ ] **Step 3: Run every suite**

Run: `./test.sh`
Expected: `✓ All test suites passed`. Correct the counts in `docs/testing-plan.md` from its output.

- [ ] **Step 4: Run the real-WebKit fixture check**

Run: `pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && ./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"`
Expected: no failures.

- [ ] **Step 5: Manual check on the Studio site (`http://localhost:8881`)**

Read "Running the manual pass with an agent" in `docs/testing-plan.md` first, and confirm Quill is connected to Studio. On a new post:
- **Make it:** insert a gallery as Grid with Fit to width, publish, and check that the front end draws a CSS grid.
- **Edit it:** set Columns 3 in Quill, update, and check for exactly 3 columns.
- **Switch it:** change to Rows, update, and open the post in the block editor. The gallery must be valid (no "unexpected content") and show Rows with the earlier columns.

- [ ] **Step 6: Build and run.** Run the CLAUDE.md build line, then stop at the checkpoint and report to the user. No commit.
