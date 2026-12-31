# API layer (WordPressClient, Models)

Implementation gotchas specific to this directory. See the root `CLAUDE.md` for architecture, build/test commands, and cross-cutting conventions.

## Known gotchas

Entries shown as a title only have their full text in `docs/swift-gotchas.md`, one line each, so `grep -F` with a phrase from the title prints just that entry (titles hold backticks, so quote it with single quotes). Read it before changing the code it describes: most of these fail silently.

- **`ImageConversion` turns HEIC/HEIF into JPEG before upload** — WordPress 7.1 accepts HEIC but cannot generate sub-sizes for it; all three upload paths call it.
- Resolve a media size with `WPMedia.sizedURL(for:)`; any other reader of `media_details.sizes` needs the same `full` fallback
- **Pages endpoint** omits `categories` and `tags` fields — `WPPost` uses `decodeIfPresent` with `[]` defaults; do not make those fields required again
- **`WPPost.type` field** — set to `"post"` or `"page"` by the API; used throughout `PostEditorView` and `WordPressClient` to route to the correct endpoint (`/posts/` vs `/pages/`). Do not remove this field.
- **`WPPost.dateGmt` field** — decoded from `date_gmt` JSON key (UTC). Used in `PostEditorView.loadItem()` for scheduling round-trips. `PostPayload` sends scheduled dates as `dateGmt` (JSON key `date_gmt`) — never use `date` for scheduling; WordPress interprets `date` as site-local time and ignores timezone suffix.
- **Credential store** — `WordPressClient` must use ephemeral URLSession; switching to `.shared` will re-introduce keychain prompts during network calls
- Only a draft preview calls the autosave endpoint, and its response is discarded
- MIME types come from the one `MimeType.forFile(url)` helper; never add a local `mimeType(for:)`
- `NetworkFailure.isConnectivity(_:)` decides connectivity by `URLError` code, never by message text; add codes there
- `APIError.isFixedInSettings` must match the message the error shows
- **`URLComponents`/`URLQueryItem` leaves a literal `+` unescaped** in query values (valid per RFC 3986), but WordPress/PHP decodes `+` as a space. `WordPressClient.endpoint(_:query:)` post-processes `percentEncodedQuery` to escape `+` → `%2B` after building it via `queryItems`. Keep this post-processing step if the query-building code is ever refactored.
- **The conflict check before a save or preview is `fetchModified`** — it asks for `modified` alone, because WordPress renders the whole post for a full GET (about 130 ms slower on siolon.com).
- **Trash vs. force-delete** — `WordPressClient.trashPost/trashPage` call `DELETE /posts/{id}?force=false`, which moves to WordPress Trash (recoverable). `force=true` would permanently delete. Do not change the `force` parameter unless permanent deletion is explicitly intended. A 410 (`rest_already_trashed`, trashed elsewhere while still listed here) counts as done.
- **`performVoid` helper** — `WordPressClient` has a private `performVoid(_:)` alongside `perform<T>(_:)`. Use `performVoid` for DELETE (and any future) calls that don't need to decode a response body. Do not use `perform<T>` with a dummy decodable type just to discard the result.
- **`WPPost.parent` and `WPPost.commentStatus`** — both use `decodeIfPresent` with defaults (`0` and `"open"`). `PostPayload` sends `parent` only for pages (nil for posts); `commentStatus` is always sent. `slug` is sent only when non-empty (nil omits it from the request, leaving the server value unchanged on update).
- **`MediaDetails.width`/`height` as floats** — The WordPress REST API returns `media_details.width` and `height` as JSON floating-point numbers (e.g. `2560.0`) for some media items. Swift's `Int` decoder rejects these. `MediaDetails` and `MediaSize` use a try-Int-then-Double pattern in their `init(from:)` to accept both. Do not change these back to a bare `decodeIfPresent(Int.self, ...)` call.
- **`deleteMedia` is permanent** — `WordPressClient.deleteMedia(id:)` calls `DELETE /media/{id}?force=true`. WordPress media items have no trash state — deletion is immediate and irreversible. Always show a confirmation alert before calling it.
- **`uploadMedia` takes `fileURL: URL`, not `data: Data`** — uses `URLSession.upload(for:fromFile:)` to stream without buffering the file in RAM. Do NOT call `Data(contentsOf:)` and pass the result; always pass the file URL directly. Drop-path reads must also happen off the main actor to avoid freezing the UI on large files.
- **`WPMedia.thumbnailURL`** — computed property that prefers `media_details.sizes["thumbnail"].source_url`, falling back to `sourceURL`. Use this in `AsyncImage` for grid cells instead of `sourceURL` — avoids downloading full-resolution originals (often 2–8 MB) at 80–90 pt thumbnail sizes.
- Load post content into the editor through `RenderedString.editorHTML`, never `raw ?? rendered`, and keep its `wp-block-` check
- Excerpts load through `RenderedString.excerptText` (`raw` only), never `editorHTML`
- **`RenderedString.decodedTitle`** — returns `rendered.decodingHTMLEntities()`. WordPress returns `title.rendered` with HTML entities (e.g. `&#8217;` for smart apostrophes). Use `decodedTitle` anywhere post or media titles are displayed in the UI. The `decodingHTMLEntities()` String extension handles numeric (`&#8217;`), hex (`&#x26;`), and named entities (`&amp;`, `&ldquo;`, etc.).
- `WPMedia.captionText` reads `raw` only; `captionHTML` keeps the markup for the inspector and the picker
- `WPMedia.altText` and the title are edited through `MediaDetailView`'s callbacks, and `altText` fills an inserted image's `alt`
- `SiteDiscovery.discover` asks for JSON, decodes the site name, and adopts a redirect only on the same site
- **Decode one capability, never the whole `capabilities` map** — plugins add capabilities whose values are not booleans (siolon.com has `can_runPHP` as a string), so `[String: Bool]` fails the entire `users/me` response. `currentUser()` decodes only `id` and `unfiltered_html` and treats anything but `true` as false.
- `capabilities.unfiltered_html` is the role's capability, not the permission
- **WordPress's reason for a 400 is shown as plain text** — `APIError.httpError` quotes `wordPressError.message` for a 400, after removing tags, decoding entities and cutting it to 200 characters plus "…", because plugins and `WP_Error` messages can hold markup or pages of text. A 400 with no message keeps the generic text and still offers Open Blog Settings….
- **Creating a term adopts one that already exists** — `createCategory` and `createTag` catch a 400 `term_exists`, read `data.term_id` (`APIError.existingTermID`) and `GET` that term, as Gutenberg does; the term may have been made elsewhere since `TaxonomyCache` was filled. A `term_exists` without a `term_id`, and any other rejection, is thrown.
- **Term names arrive entity-encoded (`Food &amp; Drink`), so `WPCategory`/`WPTag` decode `name` with `decodingHTMLEntities()`** — `TaxonomyCache` decodes again on load, because names cached before 2026-12-09 were stored encoded.
- **`SiteDiscovery.loadIconData` is unauthenticated, https-only and capped at 2 MB** — the site icon URL comes from the site's own REST index and is often on a CDN, so no credentials go with it, a non-https URL (http is allowed only for local hosts, as in `secureOrNil`) is not fetched, and a body over `maxIconBytes` (2,000,000) is dropped. The header falls back to the host name and no icon.
- `/wp/v2/search` term subtypes are taxonomy names, and a term result has no `subtype`
