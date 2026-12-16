# Capturing Quill for the fidelity check

The stage rebuilds Quill's window; these captures of the real app at the same moments are what it is compared against (`compare.html`). They are references only: they live in `video/out/references/` (gitignored) and are never shipped. Each is the window alone at 2 pixels per point, `video/out/references/<still>.png` and `<still>-dark.png`, where `<still>` is a name from `video/stills.js`.

Captures run against the showcase Studio site ("Slow Miles", `http://localhost:8883`, seeded by `video/seed/seed.mjs`), never the testing site (`8881`) or a live site. Quill holds one site at a time, so it is switched to the showcase site for the session and switched back at the end. Chris keeps Quill closed while the capture runs: the restore puts its files back byte for byte and would drop anything written meanwhile.

## Before and after

```bash
B="$HOME/Library/Application Support/Quill-showcase-backups/$(date +%F-%H%M%S)"   # durable: not a scratch folder
pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"
video/fidelity/backup-quill.sh "$B"        # credentials.json, ai_settings.json, drafts.db, site_profiles.json + SHA256SUMS
video/fidelity/connect-showcase.sh "$B"    # new application password → credentials.json (never printed); story draft
open "$PWD/Quill.app"
```

`connect-showcase.sh` also installs a working `drafts.db` that holds one local draft, the story post as stored on the showcase site (so its images have real attachment URLs), and nothing else. Chris's own drafts stay in the backup and come back with it; the stage's Drafts list shows one row, and so does the reference.

While Quill is switched, the backup is the only copy of Chris's credentials and drafts, so it goes somewhere a reboot doesn't clear. `connect-showcase.sh` changes nothing until every step that can fail has passed, and refuses a backup that doesn't match Quill's files as they are now. It then writes `.showcase-backup` in Quill's folder, naming the backup: `backup-quill.sh` refuses while that marker exists, and `restore-quill.sh` restores from the folder it names and no other.

At the end, and before any question to Chris that leaves Quill idle:

```bash
video/fidelity/restore-quill.sh            # quits the dev build, restores the four files, checks them, revokes the passwords
```

It must print `OK` for all four files and `credentials -> http://localhost:8881`, and exit 0: it exits non-zero if a file doesn't check out or a "Quill showcase" password is left on the showcase site. Keep the backup folder until then; delete it afterwards.

`video/fidelity/test-switch.sh` runs the three scripts against a throwaway home folder with `studio` stubbed (failed connects, stale backups, a full session, a failed revocation). Run it after changing any of them.

## Tools

- `winid.swift` → the window ID for `screencapture -o -l<id>` (`-o`: no system shadow; the stage draws its own). Build: `swiftc -O video/fidelity/winid.swift -o "$B/winid"`.
- Size and place the window from the shell (needs no computer use):
  `osascript -e "tell application \"System Events\" to tell (first process whose unix id is $(pgrep -f "$PWD/Quill.app/Contents/MacOS/Quill")) to set size of window 1 to {1186, 652}"` (and `set position … to {60, 60}`).
- `frames.py pick on|off <out> <frames…>` keeps the frame of a burst whose caret is fully on or off; `frames.py stable a b` says whether two captures differ by no more than a caret.
- `scroll.swift` scrolls by exact points at a screen position (it moves the pointer; Quill's window must be under it). Computer-use scrolling moves about 38 points a notch, which is close enough for most references.
- `capture-when-ready.sh <scratch> <still> [on|off]`, in the background: waits for Quill to come to the front and settle, captures, waits for the appearance to flip, captures again. For a reference Chris frames by hand.

**Background control reaches the editor's toolbar and scrolling, not its text:** `app_click` on a toolbar button (Evaluate) and `app_scroll` in the editor work; placing the caret or typing needs full-screen control. To change the draft's text without typing, quit Quill and edit `local_drafts.content` in `drafts.db` (after `connect-showcase.sh`, before opening Quill). Re-find a toolbar button with `app_ax_find` after hiding the sidebar: everything shifts left as it animates. The sidebar, the tab bar and the Media grid answer background clicks. The window must be the active window when captured (coloured traffic lights, amber row selection); a background window draws grey. Using System Settings (the Dark switch) deactivates it: `open "$PWD/Quill.app"` brings it back before the capture.

## Appearance

Launching with `open Quill.app --args -AppleInterfaceStyle Dark` does **not** switch Quill to Dark (tried 2026-12-06: chrome and editor stayed Light). Dark references need the system appearance set to Dark, which only Chris changes. So capture every Light reference first, then Chris switches to Dark once, every Dark reference is captured with the same steps, and Chris switches back. The system accent must be Multicolor (Quill's amber shows only then).

## The five references

Sizes are each still's `points` in `stills.js`. Move the pointer out of the window in small steps before capturing: a jump leaves a block grip showing.

| Still | Window | State |
|---|---|---|
| `hero` | 1040×680 | Posts; open **Above the Tree Line** (the showcase site's draft); editor scrolled so the "Three days on the loop" heading sits near the top; no caret (click nothing in the editor). |
| `editor` | 1290×710 | Drafts; open the local draft; scroll to the end, click right after "seems sensible." in the Accordion's panel (the settings row shows), scroll up until the gallery thumbnails are just below the toolbar; burst, `pick on`. |
| `claude` | 1094×663 | Sidebar hidden; the post at "By the numbers" with the table; Evaluate finished. Needs an Evaluate run on Chris's API key, with his approval (and it gives the text Task 6 records). |
| `offline` | 1186×652 | Drafts; the local draft. **Save it once first (⌘S):** a draft inserted into `drafts.db` shows no change bars until Quill itself has saved it. Then triple-click the first paragraph and type `Story.ai.shorter.result`; scroll so the paragraph sits about 30 points below the toolbar; pointer out; burst, `pick off`. The change bar shows beside the paragraph. |
| `media` | 1186×652 | Media, All Media; click **Upper basin at first light** (the last tile: the grid is newest first); open the inspector with the toolbar button. |

Capture each with `screencapture -o -l<id> -x video/out/references/<still>[-dark].png` and check the size is exactly 2 × the still's points.

## The live demo

The live demo's own panes have references too, at its 1040×680 window: `outline` (the trip post with the Outline open), `masthead` (Pages, nothing open) and `masthead-drafts` (Drafts, nothing open: Quill's Pages masthead lists nothing here, because the only local draft is the story post), each Light and Dark, captured as above. The demo side comes from a WKWebView, not a screenshot, served by the `site` launch entry:

```bash
swiftc -O video/fidelity/demo-capture.swift -o video/out/demo-capture
video/out/demo-capture http://localhost:8771/demo/window.html video/out/demo/outline.png light "toggleInspector('outline'); await new Promise(r => setTimeout(r, 800))"
video/out/demo-capture http://localhost:8771/demo/window.html video/out/demo/masthead-drafts-dark.png dark "showTab('drafts')"
```

The script is run in the page once the demo has drawn, so it can call the demo's own functions. Compare any pair with `compare.html?image=../out/demo/outline.png&reference=../out/references/outline.png`; both are the window alone, so they need no offset.

## What the references showed (for the fidelity pass)

- The real sidebar is wider than the stage's 236 points, and the content column starts further right.
- The toolbar has an **Outline** button left of the inspector button, in its own glass group; the stage has none. The remote post's toolbar shows Preview and Save Draft; the local draft's shows Save Locally and Save to WordPress.
- The Media grid has six square tiles per row at 1186 points with the inspector closed (four with it open), each with its title under it, newest first. The stage has four 4:3 tiles with no titles, in story order.
- The media inspector also shows **File Size** and **Uploaded**.
- A list row's selection is the pale amber wash while the list has focus, and flat grey once the editor has it (the editor and offline references show grey).
