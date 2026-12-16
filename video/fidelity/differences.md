# What still differs from the real app

Each still against its reference in `video/out/references/` (Quill itself, captured with `screencapture -o` on the seeded showcase site), in Light and Dark, after the Task 8 fidelity pass. Compare them yourself with `compare.html?still=<name>&appearance=light|dark` through the `video` launch entry.

Geometry now matches to within about 2 pt nearly everywhere: window chrome, sidebar (260 pt), tabs, search field, rows (55-pt pitch), title row, both toolbars, the 300-pt inspector (Quill's `inspectorColumnWidth` ideal), the editor column, the media grid (6 tiles a row at 1186 pt, 4 with the inspector, 5 in the video's 1040-pt window) and the inspector rows. The exception is the media inspector, which runs up to 4 pt lower than Quill's by its last rows (see media). What remains falls into three kinds: materials HTML can't reproduce, deliberate differences in what each still shows, and small type-rendering differences.

## Every still

- **Vibrancy.** The real sidebar and inspector are translucent and pick up the desktop picture (in Dark the references show a faint wallpaper gradient down the sidebar). The stage paints them with flat colours sampled from the references: `#ecedee` Light, `#292427` Dark.
- **Liquid Glass buttons.** The toolbar's glass groups and the sidebar's round buttons are flat fills with a soft shadow; the real ones refract what's behind them. Invisible on a white or flat-grey backdrop at the site's display size.
- **Icons.** Apple's own SF Symbols, exported from the same names Quill uses (`Scripts/export-symbol-icons.swift` → `video/symbols/`) and scaled to the point sizes measured in the references. The exceptions are the editor's own icons (they are `editor.html`'s), and the AI bar's Accept/Discard marks, the toast check and the pop-up arrows, which aren't SF Symbols in Quill either.
- **Traffic lights.** A sampled fill that lightens toward the bottom inside a darker rim (Light), or a sampled radial fill (Dark). The real ones have a finer glossy highlight.
- **Window shadow.** CSS (0.5-pt ring, 16-pt and 2-pt blurs). The references were captured without a shadow, so this is judged by eye.
- **Type.** Same font (SF Pro through WebKit) and sizes. AppKit renders slightly heavier at 11–13 pt; the stage uses pure black (`--label`) for inspector text, sidebar row titles and the media filters, as the references measure, which closes most of it.
- **Undo.** The stage shows Undo enabled in the editor stills, because the story has the author typing. The references were captured right after loading the post, so their Undo is dimmed.

## hero (`hero-editor`)

- The stage is scrolled higher up the post than the capture, so the whole "Three days on the loop" heading shows above the Tabs block; the reference was captured before that change and shows only the bottom of the heading.
- Nothing else beyond the list above.

## editor (`blocks-view`)

- Matches. Task 8 removed an empty paragraph the stage kept after the Accordion: Quill's `trailingParagraph` rule adds one only after a table, gallery, embed, passthrough or rule, so the real editor has none there. (It also cleared Task 4's deferred minor: at the offline moment the editor now draws exactly one change bar, beside the Shorter paragraph.)

## claude (`evaluate-view`)

- Matches line for line, wrapping included: the Evaluate text is Quill's real output on this post (Task 6, recorded after the `b2b82d9` fix), and the reference was captured from that same run in both appearances.
- Scroll matches the new capture to within a few points.

## offline (`draft-view`)

- The Drafts row is the amber selection; in the reference it is grey, because the editor held focus when it was captured (after Accept). Both are real states; the stage's matches the video's offline beat, where the caret has left the editor.
- Scroll differs by about 9 pt (the stage shows a little more of the photo caption above).

## media (`media-view`)

- The grid leads with High meadow, the photo the video drops into the post (the newest upload; `Story.uploads` puts it last, and the seed uploads in that order). The reference predates that order, so it has High meadow in its old place and Upper basin selected; re-seed and re-capture to compare like for like.
- Uploaded date and URL are the story's (Oct 9, 2026 at 6:12 PM; `slowmiles.example/…/2026/10/`), not the capture's (the day the showcase site was seeded; `localhost:8883/…/2026/12/`). File size is the real PNG's (3.6 MB).
- The two-line Alt Text and Caption boxes are about 1 pt taller each than Quill's text fields, so the rows from Filename down sit up to 4 pt lower.
- Tile captions in Dark are a shade darker than the reference's secondary label.

## Live demo: Outline

The demo's Outline pane (`video/demo/outline-panel.js`, `demo.css`) against Quill's on the trip post, 1040×680, Light and Dark (`video/out/demo/outline[-dark].png`, captured with `video/fidelity/demo-capture.swift`, over `video/out/references/outline[-dark].png`; compare with `compare.html?image=../out/demo/outline.png&reference=../out/references/outline.png`). After the 2026-12-07 pass the header, both dividers, the pane colour, the row pitch (24 pt), the marker, label and current-row bar positions and every ink match to within a pixel at 2x.

- **The list's own reorder drag.** Quill drags with the List's native drag image; the demo dims the row and draws a 2-pt amber line at the gap. Neither shows in a still.
- **The ⌘ section tint, VoiceOver's custom actions and undo from the pane** are not in the demo (out of scope).
- **Hover.** The real List shows no hover; neither does the demo. The editor in the reference shows a block grip where the pointer was; the demo's capture has no pointer.

## Live demo: masthead

The demo's masthead against Quill's (`masthead[-dark].png` is the Pages tab, `masthead-drafts[-dark].png` the Drafts tab). After the pass the top padding (52-pt toolbar plus 72), the 48-pt rows, the row fill (`.fill.quaternary`, measured 2.7%), the 20-pt status symbol, the text indent and the label inks (85% and 50% Light, 85% and 55% Dark) match.

- **What it lists differs by design.** Quill's captures show the showcase site with no icon, `localhost`, and one Continue Writing row (the story post, the only local draft `connect-showcase.sh` installs); on Pages, none, so Quill says "Select a page to edit". The demo shows the story's site icon and `slowmiles.example`, and the story's three local drafts and its page draft. With an icon the title sits 1 pt lower than Quill's iconless one.
- **The Pages list rows.** Quill lists the seeded pages with their status alone (`Draft`, `Published`) and in its own order; the demo shows the story's meta with dates (`Oct 7, 2026 · Draft`), as the video's Posts list does. Not changed: the story's pages carry dates for the seed, and the live demo shows the story as written.
