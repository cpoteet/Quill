#!/bin/bash
# Points Quill at the showcase Studio site (localhost:8883) with a new application password, and installs a
# working drafts.db holding only the story post as a local draft (the user's own drafts stay in the backup).
# Quit Quill first. Run backup first:  video/fidelity/connect-showcase.sh <backup dir>
# The password is written inside the script and never printed. Undo with restore-quill.sh.
#
# Everything that can fail happens before Quill's files change. The switch then starts by writing
# .showcase-backup in Quill's folder, naming the backup: restore-quill.sh restores from that folder and
# no other, and backup-quill.sh refuses while it exists.
set -euo pipefail
SP="${1:?usage: $0 <backup dir>}"
SP="$(cd "$SP" && pwd)"
Q="$HOME/Library/Application Support/Quill"
MARK="$Q/.showcase-backup"
SITE="$HOME/Studio/quill-showcase"
pgrep -f "Quill.app/Contents/MacOS/Quill" >/dev/null && { echo "Quill is running; quit it first"; exit 1; }
[ -e "$MARK" ] && { echo "Quill is already switched (backup in $(cat "$MARK")); run restore-quill.sh first"; exit 1; }
(cd "$SP" && shasum -a 256 -c SHA256SUMS >/dev/null) || { echo "backup check failed"; exit 1; }
# The backup must be of Quill's files as they are now, or restoring it would roll them back.
(cd "$Q" && shasum -a 256 -c "$SP/SHA256SUMS" >/dev/null 2>&1) || { echo "the backup in $SP doesn't match Quill's files now; make a new one"; exit 1; }
WORK="$(mktemp -d)"

# The story post as stored on the showcase site (real media URLs), as a local draft.
id=$(studio wp --path "$SITE" post list --post_type=post --post_status=any --fields=ID,post_name --format=csv 2>/dev/null | grep ',tree-line$' | cut -d, -f1) || true
[ -n "$id" ] || { echo "story post not found on the showcase site (re-seed it); Quill is unchanged"; exit 1; }
studio wp --path "$SITE" post get "$id" --field=post_content 2>/dev/null > "$WORK/story-content.html"
studio wp --path "$SITE" post meta get "$id" footnotes 2>/dev/null > "$WORK/story-footnotes.json" || echo '[]' > "$WORK/story-footnotes.json"
cp "$SP/drafts.db" "$WORK/work-drafts.db"
python3 -I - "$WORK/work-drafts.db" "$WORK/story-content.html" "$WORK/story-footnotes.json" <<'PY'
import sqlite3, sys, time
db, content, footnotes = sys.argv[1:]
c = sqlite3.connect(db)
c.execute("delete from local_drafts")
c.execute("delete from autosaves")
now = time.time()
c.execute("insert into local_drafts (title, content, excerpt, created_at, updated_at, type, footnotes) values (?,?,?,?,?,?,?)",
          ("Above the Tree Line", open(content).read().strip("\n"), "", now, now, "post", open(footnotes).read().strip()))
c.commit(); c.close()
PY
name="Quill showcase $(date +%F-%H%M%S)"
pw=$(studio wp --path "$SITE" user application-password create admin "$name" --porcelain 2>/dev/null | tail -1) || true
[ -n "$pw" ] || { echo "no password; Quill is unchanged"; exit 1; }

# The switch. From here on, restore-quill.sh undoes whatever happened.
echo "$SP" > "$MARK"
rm -f "$Q/drafts.db-wal" "$Q/drafts.db-shm"
cp "$WORK/work-drafts.db" "$Q/drafts.db"
python3 -I -c 'import json,os,sys; p=os.path.expanduser("~/Library/Application Support/Quill/credentials.json"); json.dump({"username":"admin","siteURL":"http://localhost:8883","appPassword":sys.argv[1]},open(p,"w")); os.chmod(p,0o600)' "$pw"
unset pw
python3 -I -c 'import json,os; d=json.load(open(os.path.expanduser("~/Library/Application Support/Quill/credentials.json"))); assert d["siteURL"]=="http://localhost:8883"; print("credentials ->", d["siteURL"])'
echo "story post $id; draft installed ($(sqlite3 "$Q/drafts.db" 'select count(*) from local_drafts') local draft); backup in $SP"
