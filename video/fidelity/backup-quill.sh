#!/bin/bash
# Copies Quill's four local files into <backup dir> with their checksums, before connect-showcase.sh.
#   video/fidelity/backup-quill.sh <backup dir>
# Use a folder that survives a reboot (capture.md): it holds the only copy of your own credentials and
# drafts while Quill is switched. Refuses while Quill is switched, so a backup is always of your own setup.
set -euo pipefail
SP="${1:?usage: $0 <backup dir>}"
Q="$HOME/Library/Application Support/Quill"
MARK="$Q/.showcase-backup"
pgrep -f "Quill.app/Contents/MacOS/Quill" >/dev/null && { echo "Quill is running; quit it first"; exit 1; }
[ -e "$MARK" ] && { echo "Quill is switched to the showcase site (backup in $(cat "$MARK")); run restore-quill.sh first"; exit 1; }
site=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["siteURL"])' "$Q/credentials.json")
[ "$site" = "http://localhost:8883" ] && { echo "Quill points at the showcase site, not your own; put your own credentials back first"; exit 1; }
[ -e "$SP/SHA256SUMS" ] && { echo "$SP already holds a backup; use a new folder"; exit 1; }
mkdir -p "$SP"
SP="$(cd "$SP" && pwd)"
cp -p "$Q"/{credentials.json,ai_settings.json,drafts.db,site_profiles.json} "$SP/"
(cd "$SP" && shasum -a 256 credentials.json ai_settings.json drafts.db site_profiles.json > SHA256SUMS)
echo "backed up to $SP; credentials -> $site"
