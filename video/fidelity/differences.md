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

- Scroll is a few points higher than the capture (the reference shows the bottom of "Three days on the loop" under the toolbar); the stage puts the Tabs block right under the toolbar on purpose.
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
