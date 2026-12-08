#!/bin/bash
# Quits the dev build, puts Quill's four files back byte-for-byte from the backup connect-showcase.sh
# switched from, checks them, and revokes every "Quill showcase" application password on the showcase site.
#   video/fidelity/restore-quill.sh [backup dir]
# The backup comes from .showcase-backup in Quill's folder; a folder given here must be that one.
# Exits non-zero if the files don't check out or a showcase password is left.
set -uo pipefail
Q="$HOME/Library/Application Support/Quill"
MARK="$Q/.showcase-backup"
SITE="$HOME/Studio/quill-showcase"
[ -e "$MARK" ] || { echo "Quill isn't switched to the showcase site ($MARK is missing); nothing to restore"; exit 1; }
SP="$(cat "$MARK")"
if [ -n "${1:-}" ]; then
  given="$(cd "$1" 2>/dev/null && pwd)"
  [ "$given" = "$SP" ] || { echo "Quill was switched with the backup in $SP, not $1"; exit 1; }
fi
pkill -f "^$(cd "$(dirname "$0")/../.." && pwd)/Quill.app/Contents/MacOS/Quill"; sleep 2
pgrep -fl "Quill.app/Contents/MacOS/Quill" && { echo "a Quill is still running"; exit 1; }
rm -f "$Q/drafts.db-wal" "$Q/drafts.db-shm"
for f in credentials.json ai_settings.json drafts.db site_profiles.json; do cp -p "$SP/$f" "$Q/$f"; done
(cd "$Q" && shasum -a 256 -c "$SP/SHA256SUMS") || { echo "RESTORE MISMATCH: the originals are still in $SP"; exit 1; }
rm -f "$MARK"
python3 -I -c 'import json,os; print("credentials ->", json.load(open(os.path.expanduser("~/Library/Application Support/Quill/credentials.json")))["siteURL"])'

showcase_passwords() {
  studio wp --path "$SITE" user application-password list admin --fields=uuid,name --format=csv 2>/dev/null | grep "Quill showcase" | cut -d, -f1
}
for uuid in $(showcase_passwords); do
  studio wp --path "$SITE" user application-password delete admin "$uuid" >/dev/null 2>&1 && echo "revoked $uuid"
done
if ! studio wp --path "$SITE" user application-password list admin --fields=uuid,name --format=csv >/dev/null 2>&1; then
  echo "couldn't list the showcase site's passwords: check that none named \"Quill showcase\" is still there"; exit 1
fi
left=$(showcase_passwords | wc -l | tr -d ' ')
[ "$left" -eq 0 ] || { echo "$left \"Quill showcase\" password(s) still on the showcase site; delete them"; exit 1; }
