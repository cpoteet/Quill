---
name: update-dependencies
description: Use when checking or updating Quill's dependencies — before a release, when asked "are our dependencies up to date", "check for new versions of Tiptap", after an npm audit warning, or when updating esbuild, jsdom, marked, ProseMirror, the @wordpress test packages or SQLite.swift.
---

# Update dependencies (Quill)

Reports what is out of date, decides what should move, and moves it one tool at a time with the full suite between each. The report alone is not the answer: twice it has pointed the wrong way (see Traps).

**Working directory:** `/Users/Chris/Documents/Claude/WP Mac App`

## What Quill depends on

| Dependency | Where pinned | Ships in Quill.app | Rule |
|---|---|---|---|
| SQLite.swift | `Package.swift`, `Package.resolved` | Yes | Update within its major |
| Tiptap 3.x (14 packages) + ProseMirror via `@tiptap/pm` | `Scripts/tiptap-bundle/` | Yes, as `tiptap-bundle.js` | Update within v3, one minor range at a time. Before and after any update, diff `node Scripts/dump-editor-schema.js`; every changed line needs an explanation |
| marked | `Scripts/marked-bundle/` | Yes, as `marked-bundle.js` | Update within its major |
| esbuild | both bundle folders | No, but it writes both bundles | Update both folders together |
| jsdom | `Scripts/package.json` | No | Update freely, fix the harnesses |
| `@wordpress/*` test references | `Scripts/package.json` (devDependencies + overrides) | No | Match the current WordPress release, never npm's latest |

Swift Testing comes from the toolchain; there is no package dependency for it.

## Step 1 — Report

```bash
./Scripts/check-dependencies.sh
```

It prints, per npm folder, each direct dependency's pinned version, the newest in its current range and the newest overall, then `npm audit`; ProseMirror packages behind their latest; the @wordpress versions the current WordPress release ships beside the ones pinned (`MISMATCH` marks a difference); and the Swift pins. It changes nothing.

Present the report to the user grouped as **ships in the app** / **build and test only**, and say which updates you recommend and which are major migrations to defer. Wait for their go-ahead before Step 2.

## Step 2 — Verify every advisory before acting on it

For each `npm audit` advisory, read the advisory (`gh api /advisories/<GHSA-id>`) and then the installed source of the flagged function. An advisory's version range can be wrong for a backported fix. If the claim matters, write a jsdom probe that feeds the payload through the real `editor.html`, with a positive control that proves the probe can detect a leak.

## Step 3 — Update one tool at a time

After each one: `./test.sh`, and stop to fix before moving on, so a failure points at one tool.

- **ProseMirror patches:** `cd Scripts/tiptap-bundle && npm update --package-lock-only <packages>`, check that the lockfile diff names only those packages, then `./Scripts/bundle-tiptap.sh`.
- **esbuild:** read the release notes of every minor version crossed (0.x minors break). Change the version in both bundle folders' `package.json`, `npm install --package-lock-only` in each, regenerate both bundles. Copy each bundle aside first and compare after: explain every byte that changed, or revert.
- **jsdom:** `cd Scripts && npm install --save-dev jsdom@^<version>`. Expect harness failures, not app bugs; see Traps.
- **@wordpress test references:** `Scripts/wp-release-pin.sh` (no version: the current release) reports whether they match; `--apply` pins them and reinstalls, then run `./test.sh`. Details: "Pin the test packages" in `docs/wordpress-release-audit.md`. A minor WordPress release can mean no change at all.
- **marked / SQLite.swift:** within the major only; a major goes to the user as its own task.

## Step 4 — Finish

```bash
./test.sh
pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"; sleep 2 && ./build.sh 2>&1 && ./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"
```

Then update: test counts in `docs/testing-plan.md` if they moved; `CLAUDE.md` Requirements if a toolchain version changed; any gotcha whose workaround changed. Summarize what moved, what was deferred and why, and wait for the user to ask for a commit.

## Traps

- **The @wordpress packages look outdated on purpose.** npm runs ahead of WordPress; the validator suites must check against the release users run. On 2026-10-08 aligning them meant moving *down*.
- **A lockfile can hide a broken fresh install.** In 2026-10 newer `@wordpress/rich-text`, `data`, `compose` and `components` moved to `private-apis` 2.x; the pinned packages' `^` ranges pulled them in, two `private-apis` copies loaded, and every validator suite died with "Cannot unlock an object that was not locked before". The fix is the transitive overrides in audit step 4 plus a fresh resolve (delete `Scripts/node_modules` and `Scripts/package-lock.json`).
- **jsdom 30:** `FileReader` is ~20× slower, so harnesses wait for a condition, never a fixed delay; and blurring the view no longer keeps ProseMirror's scroll-into-view off `getClientRects`, so container suites stub it (`docs/editor-gotchas.md`).
- **jsdom 31 moved closer to WebKit, and tests that asserted jsdom 30's output broke.** It serializes `<` and `>` in attribute values as `&lt;`/`&gt;`, substitutes `var()` in computed styles, and writes `scroll(self x)` for `scroll(x self)`. On 2026-11-14 a WKWebView probe showed WebKit on macOS 27 doing all three, so the tests changed and the app did not. When jsdom changes a serialization, probe WebKit before deciding which side is wrong.
- **`prosemirror-view` is held at 1.42.9 (2026-12-08).** 1.43.0 moved mouse selection into the library: a plain click now sets the selection on mousedown and runs the `handleClick` prop only when the press might start a drag, so Quill's `handleClick` (click seat, ⌘-click on a link) would no longer run for ordinary clicks — read from 1.44.2's `MouseDown`, not yet reproduced with a real click. It also changed `transformPasted`'s third argument to mean an explicit plain-text paste, which `test-editor-paste-sources.js` catches ("plain text pasted into an empty formatted paragraph keeps that formatting"). Update the other ProseMirror packages without it (`npm update --package-lock-only <the others>`); moving it is its own task, with a real-click pass (cpoteet/Quill#36). 1.43.1–1.44.2 were regression fixes inside 19 days, so re-read the mouse handling in whatever version is current before relying on this.
- **`swift package clean` after removing a Swift package**, or the test build fails on a stale module such as `_TestingInternals`.
- **npm may warn about install scripts** (`npm install-scripts`) for esbuild; the platform binary installs through optional dependencies, so the bundles build without approving it.
