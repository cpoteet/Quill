# Footnotes: why they live in post meta

`core/footnotes` is a **dynamic block**. Its registration in WordPress's own
`block-library.js` is `{ icon, edit }` — there is no `save()`. Nothing it shows
on the front end is stored in `post_content`.

Verified against `https://www.siolon.com/wp-includes/js/dist/block-library.js`
on 2026-09-13, and by round-tripping a real draft through the REST API.

## The wire format

`post_content` carries the markers and a self-closing delimiter:

```html
<p>Body text.<sup data-fn="ID" class="fn" id="ID-link"><a href="#ID">1</a></sup></p>
<!-- wp:footnotes /-->
```

Post meta `footnotes` carries the bodies, as a JSON string:

```json
[{"id":"ID","content":"The <em>note</em> body."}]
```

WordPress renders the list itself, generating the backref:

```html
<ol class="wp-block-footnotes">
  <li id="ID">The <em>note</em> body. <a href="#ID-link" aria-label="Jump to footnote reference 1">↩︎</a></li>
</ol>
```

Two consequences for Quill:

- **The marker's `id` must be `<fnId>-link`.** That is the anchor core's
  server-side render points its ↩︎ at. Quill wrote `ref-<fnId>` until 2026-09-13;
  posts saved before then have backrefs that do not resolve once migrated.
- **Quill must never write a backref.** WordPress adds one at render time, so a
  stored one is duplicated on the page.

## How Quill splits it

`extractFootnotes` / `inlineFootnotes` in `editor-transforms.js` are the split
and its inverse. The editor edits a real `<ol class="wp-block-footnotes">`;
the wire format never sees one.

- **Load** — `setContent(html, footnotesJSON)` runs `inlineFootnotes` *before*
  `wrapUnsupportedBlocks`. Order matters: a bare `<!-- wp:footnotes /-->` has no
  inner markup, so `blockNeedsWrapping` would otherwise freeze it into a
  passthrough card. A post whose meta *is* empty and has no markers gets exactly
  that, which is the right outcome — there is nothing to edit. If it has markers,
  their notes are missing, so each marker gets an empty note in the list to write
  it in. The list is spliced into the string at
  the delimiter, the way `extractFootnotes` splices it out; building it through
  `innerHTML` re-serialized the whole post first, so an unsupported block's source
  (single-quoted attributes, `<br/>`) was no longer byte for byte. A string match
  counts only when `liesOutsideTags` says it is not inside a tag (an attribute
  value), another comment, or a raw-text element such as `<script>`, so delimiter text in an attribute can never stand in
  for a real delimiter that the pattern does not match (`/--!>`).
- **A delimiter with attributes** — a footnotes block core gave a colour or typography
  setting, or from WordPress 7.2 a shadow, background or size, carries them in the
  delimiter: `<!-- wp:footnotes {"textColor":"vivid-red"} /-->`. `footnotesDelimiterAttrs`
  accepts it as well as the bare form, `inlineFootnotes` puts its JSON on the list as
  `data-quill-footnotes-attrs` (the `delimiterAttrs` attr of `FootnotesList`), and
  `extractFootnotes` writes that JSON back verbatim. Until the 7.2 audit only the bare form
  matched: such a block loaded as a preserved card beside Quill's own list and saved as two
  footnotes blocks.
- **Position** — the list is an ordinary block, as `core/footnotes` is in
  Gutenberg: it sits wherever the delimiter is, and content can follow it (the
  gap cursor after the list reaches that spot). The delimiter gets core's blank
  line on both sides.
- **Save** — `getContent()` returns the content with the delimiter;
  `getFootnotes()` returns the meta JSON. `PostPayload.footnotes` sends it as
  `meta.footnotes`; `nil` omits the key so a payload that never touched
  footnotes cannot blank out what the post has.
- **Authority** — only the visual document is authoritative for the bodies.
  Code view shows the delimiter alone, so `_postContent(html, false)` there
  leaves `_footnotes` untouched; an edit in code view must not clear what the
  delimiter stands for. The exception is HTML that holds an
  `<ol class="wp-block-footnotes">` itself (typed or pasted into code view, or a
  legacy post): `extractFootnotes` reports `found`, its bodies become the meta,
  and leaving code view rebuilds the editor from that split. Until 2026-10-08
  the list was cut out of the content and its bodies thrown away. A list next
  to an existing delimiter is dropped rather than turned into a second one.

## Migration

A post written before 2026-09-13 has the `<ol>` inline in `post_content` and
empty meta. Loading it changes nothing (`inlineFootnotes` with empty meta is a
no-op, and the inline list parses as it always did). The **first visual edit**
extracts the bodies into meta and leaves the delimiter behind — so migration
happens on save, per post, only when the post is actually edited.

Legacy `<a class="footnote-backref">` anchors, and the `<a href="#<id>-link">↩︎</a>`
core renders (a list copied from a published page carries one), are stripped out
of the bodies on the way into meta.

## Local storage

Both stash tables carry the JSON alongside the content, so a recovered draft
keeps its footnote bodies: `local_drafts.footnotes` for local drafts,
`autosaves.footnotes` for the unsaved-changes stash on remote posts.

Quill's local stash is what the restore prompt reads, not WordPress's autosave.

## Preview

Preview posts to `/autosaves` with the footnotes in `meta`. Since WordPress 6.4
that endpoint stores revisioned meta, which footnotes are, on the autosave
revision, so a published post's preview shows the new notes. An author's draft
is different: WordPress writes the preview straight into the post with
`wp_update_post` and drops the meta. Whenever a preview writes the post itself,
`openPreview()` therefore sends the notes with `WordPressClient.updateFootnotes`
before it opens the browser; otherwise the draft would hold the new markers
against its old notes. It sends them every time, not only when they differ from
the last save: comparing with the clean state missed an earlier preview that had
already written other notes, so undoing back to the saved notes left the stale
ones on the server.
