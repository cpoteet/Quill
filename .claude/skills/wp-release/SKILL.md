---
name: wp-release
description: Use when a WordPress major release is coming or has just shipped and Quill must be checked against it — preparing for the release, the release-morning preflight, the post-release markup and REST audit, or questions like "is Quill ready for WordPress 7.3".
---

# WordPress release (Quill)

Checks Quill against a new WordPress release. The user runs it by hand when they are free, usually `/wp-release <version> prep` ahead of the release and `/wp-release <version>` once it is out; scheduled runs are an option only when they ask for them. The procedure lives in `docs/wordpress-release-audit.md`; what one release claims and what its audit found live in `docs/wp-releases/<version>.md`. This skill decides which phase runs and does the work around the checklist.

**Announce at start:** "Running the WordPress `<version>` release `<phase>` for Quill."

```
/wp-release 7.3 prep        # before the release: the release file and the baseline
/wp-release 7.3             # on or after release day: the audit, which starts with the preflight
/wp-release 7.3 audit       # the same, by name
/wp-release 7.3 preflight   # only what is ready and what is left, changing nothing in the project
/wp-release                 # no version: ask for one
```

Invoking this skill is the user's request to:
- change the local Studio site through its CLI: start it, `studio site set --wp <version>`, make an application password
- create and delete scratch content on Studio
- pin the `@wordpress` test packages, which reinstalls `Scripts/node_modules`
- rebuild and relaunch the dev build of Quill
- when the user asks for scheduled runs, create them, and move them when the release slips

It does not cover commits (the normal git rules apply, Codex review included), commenting on GitHub issues, or anything on the production site.

**Working directory:** `/Users/Chris/Documents/Claude/WP Mac App`. **Studio:** `/Users/Chris/Dev/Studio` at `http://localhost:8881`.

| Script | Does | Exit |
|---|---|---|
| `Scripts/wp-release-preflight.sh <version>` | Release shipped, Studio up and on it, password works, Quill on Studio, production export on the Desktop | 0 ready, 1 with a "Still to do" list |
| `Scripts/wp-release-pin.sh <version> [--apply]` | Compares (or pins) the `@wordpress` test packages to the release | 0 pinned, 1 not pinned, 2 not shipped or error |
| `Scripts/wp-release-checks.sh [--expect <version>] [export.xml]` | Parser comparison, export comparison, `./test.sh`, REST check, real WebKit (rebuilds Quill) | 0 all passed, 1 a failure, 3 something skipped or incomplete |

---

## Prep

Safe to run more than once: a later run updates the release file rather than starting a new one. Run it once when the date is known and again in the week before the release, when the Field Guide is out and the baseline is on the release the audit will follow.

1. **Release date and time.** Take them from the user, or from the release's schedule on make.wordpress.org (search "WordPress `<version>` release schedule"). Releases go out at a UTC time; convert to the user's local time for that date, minding daylight saving. If the time is not published, ask. `curl -s https://api.wordpress.org/core/stable-check/1.0/` must not list the version yet.
2. **Claims.** Read the release's Field Guide (`make.wordpress.org/core/…/wordpress-<x>-<y>-field-guide/`, published around RC1) and the dev notes it links, through the `web-fetch` agent. Pull every item about block markup, block supports or attributes, new or changed blocks, media and uploads, the REST API, post meta, revisions and autosave, and application passwords. With no Field Guide yet, use the dev notes published so far. With neither, leave the claims table with one row saying "Not listed yet: run prep again once the Field Guide is out".
3. **The release file.** Write or update `docs/wp-releases/<version>.md` in the shape of the latest file in that folder:
   - a header: the release time in UTC and local time, the Field Guide URL and the date you read it, the baseline, and the scheduled task IDs and times if there are any
   - a **Claims to check** table with the columns `#`, `Claim`, `Why it matters to Quill`, `Result` (left empty); expected no-ops may share one row
   - a **Run log** section that says "Filled in by the audit."

   For "Why it matters", find the Quill code each claim could touch — a modeled block (`modelsBlockName` in `block-descriptors.js`), a block setting (`block-settings.js`), a REST call (`WordPressClient`), the upload path — and name the check that would catch it. Mark expected no-ops as such, with the reason.
4. **Baseline.** Run `Scripts/wp-release-checks.sh` on the current release (with no production export, use a Studio export as the checklist's step 3 describes) and `Scripts/wp-release-preflight.sh <version>`. Record the result, and the release it ran on, in the header; a later prep run replaces it. A failure now is not the new release's: fix it or record it before release day, or it will be blamed on the release.
5. **Scheduled runs, only if the user asks for them** and the date and time are confirmed. By default the user runs the audit by hand. Check `list_scheduled_tasks` first and update an existing task rather than adding one. Each is one-time (`fireAt` with the local offset), and its prompt holds nothing release-specific, because the release file does.
   - `wp-<x>-<y>-preflight`, 45 minutes after the release:
     > Run the WordPress `<version>` release preflight for Quill: read /Users/Chris/Documents/Claude/WP Mac App/.claude/skills/wp-release/SKILL.md and follow its Preflight section for `<version>`.
   - `wp-<x>-<y>-audit`, three hours after the release:
     > Run the WordPress `<version>` release audit for Quill: read /Users/Chris/Documents/Claude/WP Mac App/.claude/skills/wp-release/SKILL.md and follow its Audit section for `<version>`. This is a scheduled run that nobody is watching. Do not commit.
6. **Tell the user**, in a short list:
   - to run `/wp-release <version>` once the release is out, when they have about an hour; it asks for what it needs as it goes
   - what is theirs: export production to the Desktop (any time before the audit; it does not depend on the release), and connect Quill to Studio (and back to production after the audit)
   - only if tasks were scheduled: their times, that a task runs only while the app is open and the Mac awake, and that setting a permission mode on each task's page keeps an unattended run from stalling
   - if the Field Guide was not out, or the next WordPress release ships first: run `/wp-release <version> prep` again in the week before the release

## Preflight

For a look at what is ready without starting the audit; the audit runs the same steps itself.

1. **If an audit task is scheduled and its time in the release file's header has passed, stop and say so:** that run does its own preflight, and two runs at once would both drive Studio.
2. `Scripts/wp-release-preflight.sh <version>`.
3. Do every **(Claude)** item it lists, using the command it prints. Run `studio site set --wp <version>` only when the release has shipped. Then run the preflight again.
4. Report to the user: ready, or the **(you)** and **(wait)** items as a short list. Change nothing in the project.

## Audit

Run after the release.

1. **Read first:** the root `CLAUDE.md`, `Sources/QuillKit/Resources/CLAUDE.md`, `docs/gutenberg-html-output.md`, the test-suite gotchas in `docs/testing-plan.md` (the Edit tool turns quotes curly in `Scripts/test-editor*.js`), `docs/wordpress-release-audit.md`, `docs/wp-releases/<version>.md`, and the previous release file's run log.
2. **Run the preflight script and do its (Claude) items.**
   - **(wait), the release has not shipped, and the user started this run:** stop, tell them, and change nothing; they run it again once the release is out.
   - **(wait) in a scheduled run:** stop, and add "delayed" to the header's **Release** line. Move the task 24 hours later with `update_scheduled_task` (the preflight task too, if its `lastRunAt` is empty), put the new times on the header's **Scheduled** line, and tell the user.
   - **The script cannot reach api.wordpress.org (exit 2):** stop and report it; do not move the tasks, since the release may well be out.
   - **Studio still does not run the release** after its (Claude) item: stop and report the `studio site set` error. Pinning or checking against the old version would record it as evidence for the new one.
   - **(you) items left, and the user started this run:** ask them to do each one now (the production export takes a minute in wp-admin), and run the preflight again once they say it is done. If they would rather not, carry on without it.
   - **(you) items left in a scheduled run, or after the user declines:** carry on with what the checklist allows without them, and list each as not verified in the report. Never skip the audit for one.
3. **Follow the checklist, steps 1–11.** Where the checklist and this skill disagree, the checklist wins; fix the skill afterwards.
   - Step 2: `Scripts/wp-release-pin.sh <the exact version Studio runs, x.y.z>`, then `--apply` if it reports a mismatch. The preflight has already confirmed it is the release.
   - Step 3: `Scripts/wp-release-checks.sh --expect <version>`, so the Studio-backed checks are skipped rather than passed if Studio is not on the release.
   - Step 4: re-read the Field Guide for items added after the release file's read date and add them to its table. With more than three claims that need `block-library.js` reading, dispatch one subagent per claim with the claim, the Quill files its "Why it matters" names, and the checklist's evidence order; each returns the result category and the markup or behaviour it found.
   - Step 3: the export comparison takes only a production export. Without one it is skipped (exit 3) and reported as not verified; a Studio export is for baselines.
   - Steps 6 and 9 run in the app with computer use. Quill's editor needs full-screen control (`docs/testing-plan.md`, "Running the manual pass with an agent"); when the user started the run, ask for it. In a run nobody is watching — a scheduled task's prompt says so — request no access, since an unanswered request stalls the run: record both steps as not verified and list them for the user to run with `/wp-release <version> audit`. When the user declines, record them the same way.
4. **Record** each claim's result in the release file's table and the run under **Run log** (checklist step 11).
5. **Report** to the user:
   - what was verified live versus inferred
   - each claim and its result
   - what changed in Quill, and which tests and builds confirmed it
   - what is not verified, and why
   - the GitHub issues the release made out of date, if any, to comment on if the user wants
   - the files changed
   - a reminder to delete the production export and to reconnect Quill to production

   If nothing needed changing, say so plainly. Do not commit.

---

## Common mistakes

| Mistake | Instead |
|---|---|
| Auditing from release notes before the release ships | Prep lists claims; only the shipped `block-library.js` and the live site are evidence |
| Reading exit 3 from the checks script as a pass | Something was skipped or did not fully run; say what and why |
| Blaming the release for a failure that was already there | Compare with the baseline in the release file's header |
| Writing release-specific notes into a scheduled prompt or the checklist | They go in `docs/wp-releases/<version>.md`. The checklist's procedure is the same every release; only its **Open items** carries what outlives one release |
| Adding a REST call to Quill without a probe | `Scripts/check-rest-api.js` gets one, or the audit cannot see it break |
