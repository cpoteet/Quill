#!/usr/bin/env bash
set -euo pipefail

PASS=0
FAIL=0

run() {
  local label="$1"
  shift
  echo ""
  echo "▶ $label"
  if "$@"; then
    echo "✓ $label passed"
    PASS=$((PASS + 1))
  else
    echo "✗ $label FAILED"
    FAIL=$((FAIL + 1))
  fi
}

run "Swift tests"  swift test
run "JS block parser tests"  node --test Scripts/test-block-parser.js
run "JS block serializer tests"  node --test Scripts/test-block-serializer.js
run "JS preservation tests"  node --test Scripts/test-editor-preservation.js
run "JS editor tests"  node --test Scripts/test-editor.js
run "JS editor bridge tests"  node --test Scripts/test-editor-bridge.js
run "JS editor keyboard tests"  node --test Scripts/test-editor-keyboard.js
run "JS gallery tests"  node --test Scripts/test-editor-gallery.js
run "JS container tests"  node --test Scripts/test-editor-containers.js
run "JS block move tests"  node --test Scripts/test-editor-block-move.js
run "JS outline tests"  node --test Scripts/test-editor-outline.js
run "JS change bar tests"  node --test Scripts/test-editor-change-bars.js
run "JS passthrough tests"  node --test Scripts/test-editor-passthrough.js
run "JS footnote tests"     node --test Scripts/test-editor-footnotes.js
run "JS paste tests"  node --test Scripts/test-editor-paste.js
run "JS paste source tests"  node --test Scripts/test-editor-paste-sources.js
run "JS inline format tests"  node --test Scripts/test-editor-inline-formats.js
run "JS settings registry tests"  node --test Scripts/test-block-settings-registry.js
run "JS block settings tests"  node --test Scripts/test-editor-block-settings.js
run "JS AI output validity tests"  node --test Scripts/test-ai-output-validity.js
run "JS evaluate tests"  node --test Scripts/test-editor-evaluate.js
run "JS fixture validity sweep"  node --test Scripts/test-fixture-validity.js
run "JS click seat tests"  node --test Scripts/test-click-seat.js
run "JS showcase story tests"  node --test Scripts/test-showcase-story.js
run "JS live demo build tests"  node --test Scripts/test-live-demo-build.js
run "JS live demo model tests"  node --test Scripts/test-live-demo-model.js
run "JS live demo outline tests"  node --test Scripts/test-live-demo-outline.js

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "✓ All test suites passed ($PASS/$((PASS + FAIL)))"
else
  echo "✗ $FAIL suite(s) failed — $PASS/$((PASS + FAIL)) passed"
  exit 1
fi
