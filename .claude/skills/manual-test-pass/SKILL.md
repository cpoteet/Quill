---
name: manual-test-pass
description: Use when running or resuming a manual test pass of Quill against the local Studio site with full-screen computer use — the docs/testing-plan.md §7 checklists, typically after updating Quill for a new WordPress release, or a focused pass on one feature such as the editor or the Outline pane.
---

# Manual test pass (Quill)

You drive Quill with full-screen computer use, connected to the local Studio site, work through `docs/testing-plan.md` §7, and log every problem with a severity as you find it. The deliverable is a ranked list of what needs fixing.

**Studio's content is yours to use.** Open, edit, publish, schedule, trash or delete any post, page or media item on Studio, and seed whatever a check needs. The user doesn't mind what happens to it. The one hard limit is the site: Quill and every REST call must point at `http://localhost:8881`, never production. Quill's local drafts and autosaves on this Mac are not Studio content: leave the ones you didn't make.

**Announce at start:** "Running a manual test pass."

Read before the first click: "Running the manual pass with an agent" in `docs/testing-plan.md` (how to drive the UI, clipboards, Finder drags, fault injection, what needs a person). This skill does not repeat it. When resuming, read the newest `docs/manual-test-run-<date>.md` first and start from its "Resume here".

## 1. Scope

Take the scope from the user's request. If the request names none, use the editor sections, in this order:

7.3 (including the Outline items) → 7.29 → 7.23 → 7.24 → 7.28 → 7.4 → 7.5 → 7.6 → 7.18 → 7.20 → 7.22 → 7.25 → 7.19 → 7.7 → 7.9, then the remaining §7 sections in order.

Write the scope and any time limit the user gave at the top of the run log before testing.

## 2. Preconditions: Studio up, Quill on Studio

Do each step yourself. Stop and tell the user only when a step says so.

1. **Studio running.** `cd ~/Dev/Studio && studio status` and check Status. If it is Offline: `studio start --skip-browser --skip-log-details` (the flags keep the admin password out of the transcript and keep Safari closed). If Studio still won't start, stop and report the error.
2. **WordPress version.** Record `WP version` from `studio status` in the log. If the user named a release and Studio isn't on it, stop: say which version Studio runs and that `/wp-release <version>` moves it. A pass on the old version is not evidence for the new one.
3. **Back up Quill's local state.** Quit the dev build first (§6 step 1's `pkill`). Copy `~/Library/Application Support/Quill/credentials.json`, `ai_settings.json` and `drafts.db` to `<scratchpad>/orig/` and record their sha256. Quill rewrites the settings on launch, and `drafts.db` holds the user's local drafts and their unsaved-changes stashes (`autosaves`, one per site and post, including Studio posts). Opening a post with a stash and editing it overwrites that stash, so §6 puts all three files back byte-for-byte.
4. **Quill on Studio.** Run this; it prints the site and whether the saved password works, never the password:
   ```bash
   python3 -I - <<'EOF'
   import json,os,base64,urllib.request
   d=json.load(open(os.path.expanduser("~/Library/Application Support/Quill/credentials.json")))
   print(d["siteURL"])
   if d["siteURL"].rstrip("/") != "http://localhost:8881": raise SystemExit("not Studio")
   r=urllib.request.Request(d["siteURL"].rstrip("/")+"/wp-json/wp/v2/users/me")
   r.add_header("Authorization","Basic "+base64.b64encode((d["username"]+":"+d["appPassword"]).encode()).decode())
   print(urllib.request.urlopen(r,timeout=15).status)
   EOF
   ```
   It checks the site before sending anything, so the saved password never goes to production. `http://localhost:8881` and `200` → go on. Anything else → **connect it yourself:** quit Quill, then make a new application password and write it into `credentials.json` inside one script, so the value never reaches the transcript:
   ```bash
   cd ~/Dev/Studio && pw=$(studio wp user application-password create admin "Quill manual pass $(date +%F)" --porcelain 2>/dev/null | tail -1) && [ -n "$pw" ] && python3 -I -c 'import json,os,sys; p=os.path.expanduser("~/Library/Application Support/Quill/credentials.json"); json.dump({"username":"admin","siteURL":"http://localhost:8881","appPassword":sys.argv[1]},open(p,"w")); os.chmod(p,0o600)' "$pw" && echo written; unset pw
   ```
   Run the check again. If it still isn't `200`, restore both files from `orig/` and stop: tell the user to connect Quill to Studio in Settings.
5. **Build and launch** exactly as the project `CLAUDE.md` says. `request_access` for Quill (add Finder only for Finder drags, TextEdit only for rich-text clipboards), then `request_full_control`: the grant may say the user prefers background control, but background clicks don't reach the editor. If you used any `app_*` tool, call `app_release` before `computer_batch`, or it is refused.
   - Enlarge the window with **Window → Fill**. Don't double-click the title bar: on this Mac it minimizes the window (`app_list_windows` shows `is_minimized`; `app_bring_to_current_space` restores it).
   - Click coordinates are in the full-resolution frame the screenshot reports, not in a scaled image's pixels.
6. **REST helper.** Write one in the scratchpad that reads `credentials.json` inside the script, like the check above, and exits without a request unless `siteURL` is `http://localhost:8881`. Use it to read what a post saved (`/wp-json/wp/v2/posts/<id>?context=edit`) and to seed posts from `Scripts/fixtures/*.html`.

## 3. The loop, one check at a time

For each `- [ ]` check in scope:

1. Use whatever the check needs on Studio: a new local draft, a post you seed, or any existing post, page or media item there, published or not.
2. Check the result the way the check describes. Where it saves something, also verify it from outside the app: SQLite for a local draft, REST for a remote post, then `Scripts/wp-validator.js`.
3. **Write the result into the run log before you start the next check.** If the session ends, the log is the only record of what you did.
4. A check you can't do (it needs a person, a system setting, a ⌘-drag, VoiceOver) is `BLOCKED (reason)`. Log it and move on. A blocked check never ends the pass.
5. When something looks wrong, reproduce it a second time from fresh steps before you log it as an issue. If it doesn't reproduce, log it as an observation with what you saw.
   - A shortcut that does nothing: return to the starting state and repeat the exact steps first. Only after that, try its menu item, and note that opening a menu may itself change the state. Only a failure that repeats is an issue.
   - Close a menu with one Esc per open level. An extra Esc reaches the focused view (in the Outline it hands focus to the editor) and changes what the next key does.
   - Before judging a key's effect, know where keyboard focus is: press ↓ and see whether the list row or the caret moves.

Keep going until the scope is done, the user's time limit is up, or a stop condition below applies. When you pause, the log's "Resume here" must say exactly where to pick up.

**Stop conditions** (log the state, then report): Studio goes down and `studio start` doesn't bring it back; Quill crashes twice on the same step; full-screen control is revoked; Quill or the REST helper points at a site that isn't local Studio. The second Studio site at `http://localhost:8882` counts as Studio, but only for the checks that need two sites (the plan's agent section says how to start it).

## 4. Severity

| Sev | Meaning | Example |
|---|---|---|
| **S1 Critical** | Loses or corrupts content, saves something different from what the editor shows, or crashes | A move drops a block from the saved post |
| **S2 High** | A feature doesn't work, or works wrong with no workaround | ⌃⌘O doesn't open the Outline |
| **S3 Medium** | Works wrong, but there's an easy workaround or it recovers by itself | The Outline row stays stale until the next click |
| **S4 Low** | Cosmetic, wording, a small rough edge | A row's text truncated one character early |
| **Q** | The plan doesn't say what's right, or the plan and the app disagree | |

When torn between two levels, pick the higher one and say why in the row.

## 5. Run log: `docs/manual-test-run-<YYYY-MM-DD>.md`

Create it at the start in this order and keep it current:

1. **Header**: date, scope and time limit, build sha (`git rev-parse --short HEAD`, plus "dirty" if the tree has changes), the Studio WordPress version.
2. **Progress**: one row per section: `Section | Status (Done / Partial / Not started) | Notes`.
3. **Resume here**: where you stopped, what is open in Quill, what still needs a person.
4. **Issues**: `# | Sev | Area | What happens | Repro | Seen`. Repro is numbered steps with the exact input. Seen is how many times out of how many tries. If you read the source for a cause, add `file:line` marked "read, not confirmed". Number rows in order; never renumber.
5. **Observations**: correct or arguable behaviour worth keeping: plan wording that's wrong (fix the plan and say so), WordPress or macOS behaviour, harness limits.
6. **Results**: per section, one line per check: `PASS`, `FAIL (#n)`, `BLOCKED (reason)` or `SKIP (reason)`, and how it was verified (screenshot, SQLite, REST, validator).
7. **Final state**, filled in at §6.

Don't fix code during a pass, and don't commit.

## 6. Finish

1. Quit the dev build with `pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"` from the project root (it leaves the copy in `/Applications` alone; `pgrep -x Quill` checks nothing is left). Restore `credentials.json`, `ai_settings.json` and `drafts.db` from `orig/` and check them with `cmp`. Don't relaunch Quill afterwards; it would rewrite them.
2. Revoke the application passwords the pass created (`studio wp user application-password list admin`, then `… delete admin <uuid>`). Remove anything from the plan's fault-injection techniques if you used it.
3. Restoring `drafts.db` removed the local drafts and stashes the pass made and brought back the user's. Don't delete rows by hand. Content on Studio can stay as it is; list what you created or changed there.
4. Overwrite the clipboard if a secret was on it.
5. Fill in "Final state" and report to the user:
   - **What needs fixing**: the issues, S1 first, one line each with its number in the log.
   - **What was covered**: the Progress table in short, with the blocked checks that need a person.
   - **Plan fixes made** and what you created or changed on Studio.
