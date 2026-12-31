# Performance audit, 2026-12-30

Measured on this Mac (M5, macOS 27.3) against the Studio site with 408 posts, in a separate home folder so no real credentials or drafts were used. "Before" is commit `6b809f3`. Test posts: 100 blocks (47 KB, a long blog post), 500 (238 KB) and 1500 (720 KB).

## Results

| | Before | After |
|---|---|---|
| Post list complete after launch, 400 ms latency, 5 pages | 2.4 s | 0.96 s |
| The same when the 24-hour term cache is stale | 3.8 s | about 1.0 s |
| Open a post, load to paint, 100 blocks | 64 ms | 23 ms |
| Open a post, load to paint, 500 blocks | 171 ms | 50 ms |
| Typing, main thread per key, 100 blocks | 8 ms | 6 ms |
| Typing, main thread per key, 500 blocks | 12 ms | 8 ms (a bare WebKit page: 4 ms) |
| Bold a whole post, 500 / 1500 blocks | 1.0 s / 26 s | 0.12 s / 0.7 s |
| Undo that, 500 / 1500 blocks | 1.4 s / 35 s | 0.13 s / 0.7 s |
| Leave code view, 500 blocks | 123 ms | 33 ms |
| Web process memory after editing 500 blocks | 150–285 MB | 124–132 MB |
| Web processes left after 16 trips from a post to Media | one per trip | 0 |
| Conflict check before a save (siolon.com, public request) | 0.48 s | 0.34 s |

Paint and typing figures are medians. The launch figures use a proxy that delays every request alike; on siolon.com itself the same six list requests (public, so without drafts) took 0.8 to 1.05 s together and 2.4 to 2.7 s one after another. Launch to window (0.3 s) did not change: about 20 of its 450 ms of CPU is Quill's code.

## Causes

- **Body letter-spacing** of 0.05 px took WebKit off its fast text path: 82 ms to lay out 500 blocks instead of 6.
- **Whole-document work on every key**: the change bars' block tracking (quadratic), `FootnoteSync` and the container decorations.
- **The change-bar baseline** parsed and serialized the post a second time on every open.
- **Closed editors were never freed**; see "A closed editor's web view is freed by hand" in `docs/swift-gotchas.md`.
- **A stale autosave**: leaving the editor within half a second of typing wrote the old copy again 30 seconds later, even after a save had cleared it. Reproduced before the fix, gone after.
- **Requests one after another** at launch, with the list waiting for categories and tags.
- A retain cycle in `MediaGalleryView`, a formatter built per date, a regex built per title.

## Checked and left alone

- **Idle.** Zero CPU in the background. With the caret blinking the app wakes about 340 times a second, but so does an empty `contenteditable` page: it is WebKit's caret.
- **Switching posts** costs about 150 ms of CPU, spread over SwiftUI and toolbar layout. Rows that no longer rebuild took 10% of the instructions off. Splitting `AppState` might take more, but it touches every split-view workaround, and typing publishes nothing.
- **Lazy or async image loading** made no difference to memory or scrolling with 40 images of 2560 px.
- **Creating `AIResultPanel` lazily** made no measurable difference.
- **Window resizing** was already fast: WebKit keeps the text widths.

- **Editor pane squash.** Every size the web view got was logged through 4 side-panel toggles and 21 window resizes: never below its real width.

## Not measured

- Scrolling the Media grid, typing in the sidebar search, and Post Settings with a few hundred tags.
- Modifier drags (⌘ on the grip or an Outline row), dropping files, and VoiceOver, which scripted input can't do reliably.
- Reported by the source audits and not reproduced: Outline snapshot decoding on long posts, `imageItems` filtering in the media sheets, SQLite writes stalling the main thread.
- Some closed editors' coordinators still stay in memory (5 of 12), without their web view, web process or callbacks. SwiftUI holds them.

## Not done

- A list cached on disk would show posts at launch before any request returns. Chris passed on it (2026-12-30): the list could be out of date for a second.

## Measuring again

`CFFIXED_USER_HOME=<folder>` gives Quill a separate Application Support folder, but preferences are still the real ones: put back `TaxonomyCacheLastSiteURL` and the window frame afterwards. Time Profiler attaches to the WebContent process (`xctrace record --attach <pid>`), which jsdom timings can't replace: they ranked these causes wrongly. Don't time the app while reading its accessibility tree, which cost 21 s of CPU by itself.
