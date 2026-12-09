# Test suite review — 2026-12-09

A review of every automated test, in the app and on the website, asking whether the count can be cut and whether that would make the checks faster. Nothing was deleted or changed.

## Bottom line

- **There are 4,125 tests:** 1,026 in Swift and 3,099 in JS, about 35,000 lines of test code. The count has grown fifteen-fold since June (264 tests on 2026-06-07).
- **The count is not what makes the checks slow.** `./test.sh` takes **51 seconds**. Swift runs all 1,026 tests in **1.0 s**, plus about 3 s to rebuild after a source change. A JS test costs 1–4 ms; the 763 container tests run in 3.8 s.
- **Halving the tests would save about 5 seconds.** Most of the 51 seconds goes to two things that don't depend on the count:
  1. 26 JS suites run **one after another**, and most start their own jsdom and Tiptap, which takes 1–2 s each.
  2. Two suites wait on **real timers**: about 15 s of `setTimeout` waits for the hover delay and the 250 ms Outline throttle.
- **Running the JS suites in parallel cuts the JS stage from ~47 s to 10–12 s** with no loss of coverage. I checked this four times, with no timing flakes and the same results as the one-after-another run.
- **The cost that does grow with the count is paperwork.** `docs/testing-plan.md` is 6,378 lines with about 3,700 table rows, roughly one row per test. The wrap-up skill adds rows by hand for every new test, and 44 of the last 58 commits touched the file. This is probably why the checks *feel* slower in sessions, but I did not time the wrap-up itself.
- **My recommendation is not to cut the tests drastically.** I found one suite worth deleting and one worth collapsing (below), but nothing like the large-scale redundancy the count suggests. The big win is the runner and the paperwork, not deletion.

## Where the 51 seconds go

| Stage | Time | Notes |
|---|---|---|
| Swift build (incremental, after touching one file) | ~3 s | `swift build --build-tests` |
| Swift tests (1,026) | 1.0 s | Slowest: `LinkPickerModelTests` at about 1 s; everything else runs alongside it |
| `test-editor-outline.js` (89) | 7.8 s | Real `wait(300)` calls against the 250 ms throttle |
| `test-editor-change-bars.js` (103) | 7.6 s | `wait(750)` calls for the hover tooltip; "overlay behaviour" alone takes 3.9 s |
| `test-editor-containers.js` (763) | 3.8 s | Generated from host × insert loops; 5 ms per test |
| `test-editor-block-move.js` (136) | 3.3 s | |
| 22 other JS suites | 0.1–2.9 s each | Mostly the jsdom and Tiptap start-up |
| **Total, one after another** | **~51 s** | |
| JS suites in parallel (`--test-concurrency=10`) | **10.3–14.9 s** | 4 runs; outline and change-bars set the pace |
| `--check-fixtures` (real WebKit, not in `test.sh`) | 1.6 s | |

There is no CI test job: `.github/workflows/pages.yml` only deploys the site. "The checks" are `./test.sh` plus the wrap-up skill.

## What I'd change, by payoff

1. **Run the JS suites in parallel in `test.sh`**, either with one `node --test --test-concurrency=$(sysctl -n hw.ncpu) Scripts/test-*.js` call or by running the existing `run` lines in the background and waiting on them. This saves about 36 s per run (measured). The catch is that the output interleaves. Node's summary still names each failing test and file, but you lose the tidy per-suite ✓ lines unless you keep the background approach.
2. **Fake the timers in the outline and change-bar suites**, with `mock.timers` from `node:test` or a delay the test can shorten. These two suites are the slowest in the parallel run, so this would take another ~4–6 s off. That figure is an estimate; I didn't measure it.
3. **Stop documenting every test in `docs/testing-plan.md`.** Keep:
   - one paragraph per suite
   - the regression matrix (389 rows linking guards to real bugs, which is the valuable part)
   - the manual checklists
   - the test-suite gotchas

   Use the runners' own output as the list of tests (`swift test list`, `node --test`). Then change wrap-up step 8a, which currently requires "a row per new test", and update its stale "~3,300 lines" note. The hand counts already drift: the header says 3,015 JS tests, while the per-suite counts and the runner both say 3,099. This is likely the largest saving in agent time and tokens, though I can't put a number on it.
4. **Don't collapse the loop-generated tests.** The container matrix (763 tests from 360 `test()` calls) runs in 3.8 s, and each cell is a real host × block combination. Merging them would lower the count without saving time, and would make failures harder to read.

## Deletion candidates

These are the tests I read in full; only those are named here.

| Tests | Verdict | Why |
|---|---|---|
| `SidebarSectionTests` (8, `AppStateTests.swift:81`) | **Delete** | Each one restates a constant (`posts.icon == "doc.text"`, and so on). None is in the regression matrix. |
| `MimeTypeTests` (12) | **Collapse to one parameterized test** | One lookup table split into 12 tests. Keep the coverage: it is regression-matrix row 79. |
| `AppStateLoadingTests` (2) | Keep | Regression-matrix row 49 (the empty state flashing before the first load). |
| `StatusBadgeTests` (5) | Keep | Stops the two parallel `switch` statements drifting apart. |
| Swift tests that read source files (5 files) | Keep | They check that the bridge names match between Swift and `editor.html`, and that fixture files stay in step. |
| `test-live-demo-outline.js` (41) | Keep | It mirrors `OutlineModelTests`, but it tests the website's own separate JS copy of the code. It only shares names with the Swift tests. |
| The 5 suites that run over the fixture corpus | Keep | Each checks something different (details below). |
| The 1 skipped test (`block-settings`, `KNOWN_DIFFERENCES`) | Keep | It records a known save difference on purpose and starts running once that is fixed. |

Each fixture sweep checks a different property:

- `test-fixture-validity.js` checks that WordPress's validator accepts the saved post and that the comment attributes survive an edit.
- `test-editor-block-settings.js` checks untouched, idempotent and byte-identical saves of the `settings-*` fixtures.
- `test-editor-containers.js` checks that the attribute carrier never leaks, on 4 fixtures.
- `test-editor-change-bars.js` checks the baseline.
- `test-editor-paste.js` checks copy and paste. I didn't read that loop, so this is a guess.

The only overlap I found is small: the containers suite round-trips 4 fixtures untouched, which the other sweeps nearly cover too.

Not tests, but related: `.superpowers/sdd/` holds 38 MB of old baseline copies from past sessions, including 6 test files. They are gitignored and nothing runs them, so deleting them would tidy the folder but not speed anything up.

## How far this review went

- **Measured:** every suite separately, the full `test.sh`, 4 parallel runs, the Swift build and run, and `--check-fixtures`.
- **Searched across every test file:**
  - repeated test names (only loop-generated or parameterized ones)
  - skipped tests
  - tests that read source files
  - real sleeps
  - fixture loops
  - migration tests
  - regression-matrix references
- **Read in full:** `SidebarSectionTests`, `MimeTypeTests`, `StatusBadgeTests`, `AppStateLoadingTests`, and the fixture loops of the validity, block-settings and containers suites.
- **Sampled:** the change-bar and outline sleeps, and the 5 Swift tests that read source files.
- **Not read line by line:** most of the ~35,000 lines. So I can't say that every single test is still needed. But the arithmetic above rules out deletion as a way to make the checks faster, so a test-by-test audit would cost far more than it saves.

## State of the tree during the review

The working tree changed while I worked, from your uncommitted gallery work or another session in this folder:

- The gallery suite failed in one run (in the middle of an edit) and then passed.
- `test-live-demo-build.js` failed in four runs because `site/demo/` was out of date after the `editor-transforms.js` change, then passed once something rebuilt it.

I changed nothing apart from adding this report.
