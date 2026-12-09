# Manual test run — 2026-12-09

**Scope:** a focused pass on the three fixes for cpoteet/Quill#37, #38 and #39, not a §7 section. Six Studio posts are seeded from the new `settings-*.html` fixtures, each led by a "Type here." paragraph. Each is opened in Quill, edited and saved. The stored `post_content` is then read back over REST, compared with the fixture bytes, and run through `Scripts/wp-validator.js`. No time limit.
**Build:** `721c6e9`, dirty (the uncommitted fixes for #37–#39)
**Studio:** WordPress 7.2, PHP 8.4, `http://localhost:8881`

## Progress

| Section | Status | Notes |
|---|---|---|
| Seeding | Done | Posts 1185–1190, drafts, each stored byte for byte as sent |
| Edit and save in Quill | Done | Nine saves over six posts, through the real toolbar and ⌘S |
| REST and validator | Done | Every save matched the expected bytes and passed WordPress 7.2's validator |

## Resume here

Finished. Nothing left open in Quill; nothing needs a person.

## Issues

| # | Sev | Area | What happens | Repro | Seen |
|---|---|---|---|---|---|

## Observations

- **Q: a table's caption isn't drawn in the editor.** The `settings-table` fixtures carry "here's my table caption". Quill keeps it (the `caption` attr, saved back as the `<figcaption>`, byte for byte in posts 1185 and 1186), but the canvas shows no caption under the table, so it can't be seen or edited in Quill. It predates this change (`TableWithFigure` stores it as `data-quill-caption`, `editor.html:1820`, read, not confirmed as intended). The plan's check at `docs/testing-plan.md` §7 ("A table caption written in Gutenberg stays a caption…") only asks that it survive, which it does.
- **Settings Quill keeps but doesn't draw**, as expected from the code: a wide or full image shows at normal width in the canvas and lights none of the three alignment buttons; a table's line height and padding and an accordion heading's padding don't show either. All of them save correctly.
- The fixture images load from the live site's uploads (read only); no request was made to production otherwise.

## Results

| Post | Fixture | Edit made in Quill | Result |
|---|---|---|---|
| 1185 | `settings-table-line-height` | Typed " x" at the end of the first paragraph, ⌘S | PASS: stored content is the fixture byte for byte apart from the typed text; figure keeps `style="line-height:1.8"`; validator clean (REST + validator) |
| 1186 | `settings-table-padding` | Typed " x" at the end of the first paragraph, ⌘S | PASS: byte for byte apart from the typed text; figure keeps `style="padding-top:10px;padding-bottom:10px"`; validator clean (REST + validator) |
| 1187 | `settings-accordion-heading-padding` | Typed " x"; caret in the first title, clicked **Right** in the accordion controls (the icons moved right in the canvas), ⌘S | PASS: the first toggle button keeps `style="padding-top:10px;padding-bottom:10px"` with its icon now after the title; `iconPosition` left the comments as core writes it for the default; validator clean; WordPress's own `serialize(parse())` of the stored content is byte-identical to it (REST + validator) |
| 1188 | `settings-image-wide` | Three saves: (1) typed " x", ⌘S; (2) selected the image, clicked Align Left, ⌘S; (3) selected it, clicked Align Left again to turn it off, ⌘S | PASS all three: (1) byte for byte, `"align":"wide"` and `alignwide` kept; (2) exactly `"align":"left"` and `alignleft`, no `alignwide` left on the figure; (3) no `align` key and no align class, not wide again. Validator clean each time (REST + validator) |
| 1189 | `settings-image-full` | Typed " x", ⌘S | PASS: byte for byte, `"align":"full"` and `alignfull` kept; validator clean (REST + validator) |
| 1190 | `settings-image-shadow` | Typed " x", ⌘S | PASS: byte for byte; the `<img>` writes `class`, `style` (shadow, then the 300px width and `height:auto`), then `title`, as core does; validator clean (REST + validator) |

## Final state

- Quill's dev build quit. `credentials.json`, `ai_settings.json` and `drafts.db` were byte-identical to the backups, so nothing needed restoring.
- No application passwords created (Quill was already connected to Studio), no fault injector, clipboard not used.
- Created on Studio: draft posts 1185–1190, titled "QA fix pass: …", left in place.
- **No issues found.** One question logged (table caption not drawn in the editor, pre-existing).
