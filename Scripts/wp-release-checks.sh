#!/bin/zsh
# Runs every automated check of a WordPress release audit, in order, with one summary; docs/wordpress-release-audit.md, "Automated checks".
set -u
cd "$(dirname "$0")/.."

STUDIO=/Users/Chris/Dev/Studio
CREDS=${WP_STUDIO_CREDENTIALS:-$HOME/.claude/wordpress-studio/local-studio-credentials.json}
site=$([[ -r $CREDS ]] && python3 -c "import sys,json; print(json.load(open(sys.argv[1]))['site_url'])" "$CREDS" 2>/dev/null)
site=${site:-http://localhost:8881}
# The newest WordPress export on the Desktop that is not of a local site.
find_production_export() {
  local f base
  for f in $HOME/Desktop/*.xml(N.om); do
    grep -q "wxr_version" "$f" || continue
    base=$(sed -nE 's|.*<wp:base_blog_url>([^<]*)<.*|\1|p' "$f" | head -1)
    [[ $base == http://localhost* || $base == http://127.0.0.1* || $base == *.local* ]] && continue
    print -r -- $f
    return
  done
}

expect=""
export_file=""
while (( $# )); do
  case $1 in
    --find-production-export) find_production_export; exit 0 ;;
    --expect) expect=${2:-}; shift ;;
    -*) print -u2 "usage: Scripts/wp-release-checks.sh [--expect <version>] [export.xml]"; exit 2 ;;
    *) export_file=$1 ;;
  esac
  shift
done
[[ -z $export_file ]] && export_file=$(find_production_export)

# With --expect, a Studio still on the old release must not pass checks as evidence for the new one.
studio_ok=1
studio_why=""
if [[ -n $expect ]]; then
  generator=$(curl -fsS -m 5 "$site/" 2>/dev/null | grep -io '<meta name="generator" content="WordPress [^"]*"' | sed -E 's/.*WordPress ([^"]*)"/\1/')
  want=(${(s:.:)expect})
  have=(${(s:.:)generator})
  if (( ${#want} > 2 )); then
    [[ $generator == $expect ]] || studio_ok=0
  else
    [[ ${have[1]:-}.${have[2]:-} == ${want[1]}.${want[2]} ]] || studio_ok=0
  fi
  (( studio_ok )) || studio_why="Studio runs WordPress ${generator:-nothing}, not $expect"
fi

logs=${TMPDIR:-/tmp}/wp-release-checks-$(date +%Y%m%d-%H%M%S)
mkdir -p $logs
results=()
failed=0
skipped=0

# check <name> <exit code that means "did not fully run", or -> <command…>
check() {
  local name=$1 incomplete=$2 log=$logs/${#results}-${1// /-}.log code
  shift 2
  print "▶ $name"
  "$@" > $log 2>&1
  code=$?
  if (( code == 0 )); then
    results+=("✓ $name")
  elif [[ $code == $incomplete ]]; then
    results+=("– $name did not fully run (exit $code) — $log")
    skipped=1
  else
    results+=("✗ $name (exit $code) — $log")
    failed=1
  fi
  tail -3 $log | sed 's/^/    /'
}

skip() {
  results+=("– $1 skipped: $2")
  skipped=1
  print "– $1 skipped: $2"
}

check "parser comparison" - node --test Scripts/test-block-parser.js

if (( ! studio_ok )); then
  skip "whole-site export through both WordPress parsers" "$studio_why"
elif [[ -n $export_file ]]; then
  check "whole-site export through both WordPress parsers" 3 node Scripts/compare-export.js "$export_file" $STUDIO
else
  skip "whole-site export through both WordPress parsers" "no production export on the Desktop and none given"
fi

check "full test suite" - ./test.sh

if (( ! studio_ok )); then
  skip "REST calls Quill makes (with writes)" "$studio_why"
elif curl -fsS -m 5 "$site/" > /dev/null 2>&1; then
  check "REST calls Quill makes (with writes)" 2 node Scripts/check-rest-api.js --write "$CREDS"
else
  skip "REST calls Quill makes (with writes)" "Studio is not answering at $site"
fi

built=0
build_and_check_fixtures() {
  pkill -f "^$PWD/Quill.app/Contents/MacOS/Quill"
  sleep 2
  ./build.sh || return
  built=1
  ./Quill.app/Contents/MacOS/Quill --check-fixtures "$PWD/Scripts/fixtures"
}
check "real WebKit fixtures (rebuilds Quill)" - build_and_check_fixtures
(( built )) && open Quill.app

print "\nSummary (logs in $logs):"
for r in $results; do print "  $r"; done
(( failed )) && exit 1
(( skipped )) && exit 3
exit 0
