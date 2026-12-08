#!/bin/bash
# Tests backup-quill.sh, connect-showcase.sh and restore-quill.sh against a throwaway home folder, with
# `studio`, `pgrep` and `pkill` stubbed: nothing touches the real Quill files or the showcase site.
#   video/fidelity/test-switch.sh
set -uo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
pass=0; fail=0
ok() { echo "  ✔ $1"; pass=$((pass + 1)); }
no() { echo "  ✘ $1"; fail=$((fail + 1)); }
check() { if eval "$2"; then ok "$1"; else no "$1"; fi }

# A fresh fake home: Quill's four files pointing at the testing site, two of Chris's drafts, stubs on PATH.
setup() {
  T="$(mktemp -d)"; export HOME="$T/home"; Q="$HOME/Library/Application Support/Quill"
  mkdir -p "$Q" "$HOME/Studio/quill-showcase" "$T/bin"
  echo '{"username":"chris","siteURL":"http://localhost:8881","appPassword":"real-testing-password"}' > "$Q/credentials.json"
  echo '{"model":"x"}' > "$Q/ai_settings.json"
  echo '{"sites":{}}' > "$Q/site_profiles.json"
  sqlite3 "$Q/drafts.db" "create table local_drafts (id integer primary key, title text not null, content text not null, excerpt text not null, created_at real not null, updated_at real not null, type text not null default 'post', footnotes text not null default ''); create table autosaves (id integer primary key, body text); insert into local_drafts (title, content, excerpt, created_at, updated_at) values ('Chris one','a','',1,1),('Chris two','b','',1,1);"
  cp "$Q/drafts.db" "$T/original-drafts.db"
  : > "$T/passwords"
  cat > "$T/bin/studio" <<'STUB'
#!/bin/bash
# Stub of `studio wp --path <site> …` with just what the scripts call.
shift 3
case "$*" in
  "user application-password create admin"*) [ -n "${STUB_NO_PASSWORD:-}" ] && exit 1; echo "uuid-$RANDOM,${@: -2:1}" >> "$STUB_STATE/passwords"; echo "secret-$RANDOM" ;;
  "user application-password list"*) [ -n "${STUB_LIST_FAILS:-}" ] && exit 1; echo "uuid,name"; sed 's/,/,/' "$STUB_STATE/passwords" ;;
  "user application-password delete admin"*) [ -n "${STUB_DELETE_FAILS:-}" ] && exit 1; grep -v "^${@: -1}," "$STUB_STATE/passwords" > "$STUB_STATE/p2"; mv "$STUB_STATE/p2" "$STUB_STATE/passwords" ;;
  "post list"*) echo "ID,post_name"; [ -z "${STUB_NO_POST:-}" ] && echo "39,tree-line" ;;
  "post get"*) echo "<!-- wp:paragraph --><p>Story</p><!-- /wp:paragraph -->" ;;
  "post meta get"*) echo "[]" ;;
  *) echo "stub: unexpected: $*" >&2; exit 1 ;;
esac
STUB
  printf '#!/bin/bash\nexit 1\n' > "$T/bin/pgrep"; printf '#!/bin/bash\nexit 0\n' > "$T/bin/pkill"
  chmod +x "$T/bin/"*
  export PATH="$T/bin:$PATH" STUB_STATE="$T"
  unset STUB_NO_POST STUB_NO_PASSWORD STUB_LIST_FAILS STUB_DELETE_FAILS
}
site() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["siteURL"])' "$Q/credentials.json"; }
drafts() { sqlite3 "$Q/drafts.db" 'select group_concat(title, "|") from local_drafts'; }

echo "connect fails partway (no story post on the site)"
setup
"$DIR/backup-quill.sh" "$T/b" >/dev/null 2>&1
out=$(STUB_NO_POST=1 "$DIR/connect-showcase.sh" "$T/b" 2>&1); code=$?
check "exits non-zero" '[ $code -ne 0 ]'
check "says why" '[[ "$out" == *"story post not found"* ]]'
check "Quill still points at the testing site" '[ "$(site)" = http://localhost:8881 ]'
check "Chris's drafts are untouched" 'cmp -s "$Q/drafts.db" "$T/original-drafts.db"'

echo "backup refuses while Quill points at the showcase site"
setup
echo '{"username":"admin","siteURL":"http://localhost:8883","appPassword":"x"}' > "$Q/credentials.json"
"$DIR/backup-quill.sh" "$T/b" >/dev/null 2>&1; code=$?
check "refuses" '[ $code -ne 0 ] && [ ! -e "$T/b/SHA256SUMS" ]'

echo "connect refuses a backup that no longer matches Quill's files"
setup
"$DIR/backup-quill.sh" "$T/b" >/dev/null 2>&1
sqlite3 "$Q/drafts.db" "insert into local_drafts (title, content, excerpt, created_at, updated_at) values ('Written later','c','',2,2)"
"$DIR/connect-showcase.sh" "$T/b" >/dev/null 2>&1; code=$?
check "refuses" '[ $code -ne 0 ]'
check "the new draft is still there" '[[ "$(drafts)" == *"Written later"* ]]'
check "Quill still points at the testing site" '[ "$(site)" = http://localhost:8881 ]'

echo "a full session: backup, connect, restore (relative backup path)"
setup
cd "$T" && "$DIR/backup-quill.sh" b >/dev/null 2>&1 && "$DIR/connect-showcase.sh" b >/dev/null 2>&1; code=$?
check "connects" '[ $code -eq 0 ] && [ "$(site)" = http://localhost:8883 ]'
check "the working drafts.db holds only the story draft" '[ "$(drafts)" = "Above the Tree Line" ]'
check "backup refuses while switched" '! "$DIR/backup-quill.sh" "$T/b2" >/dev/null 2>&1'
check "restore refuses a different backup folder" '! "$DIR/restore-quill.sh" "$T/elsewhere" >/dev/null 2>&1 && [ "$(site)" = http://localhost:8883 ]'
out=$("$DIR/restore-quill.sh" 2>&1); code=$?
check "restores" '[ $code -eq 0 ] && [ "$(site)" = http://localhost:8881 ]'
check "Chris's drafts are back byte for byte" 'cmp -s "$Q/drafts.db" "$T/original-drafts.db"'
check "every showcase password is revoked" '! grep -q "Quill showcase" "$T/passwords"'
check "restore refuses to run twice" '! "$DIR/restore-quill.sh" >/dev/null 2>&1'

echo "restore reports a revocation it couldn't do"
setup
"$DIR/backup-quill.sh" "$T/b" >/dev/null 2>&1 && "$DIR/connect-showcase.sh" "$T/b" >/dev/null 2>&1
out=$(STUB_DELETE_FAILS=1 "$DIR/restore-quill.sh" 2>&1); code=$?
check "exits non-zero" '[ $code -ne 0 ]'
check "still restores the files first" '[ "$(site)" = http://localhost:8881 ] && cmp -s "$Q/drafts.db" "$T/original-drafts.db"'
check "says a password is left" '[[ "$out" == *"still"* ]]'

echo "$pass passed, $fail failed"
[ $fail -eq 0 ]
