#!/bin/zsh
# Says whether everything a WordPress release audit needs is ready; docs/wordpress-release-audit.md, "Before you start".
set -u
cd "$(dirname "$0")/.."

STUDIO=/Users/Chris/Dev/Studio
CREDS=${WP_STUDIO_CREDENTIALS:-$HOME/.claude/wordpress-studio/local-studio-credentials.json}
QUILL_CREDS="$HOME/Library/Application Support/Quill/credentials.json"

json() { python3 -c "import sys,json; d=json.load(sys.stdin); print($1)" 2>/dev/null }
# "7.2" is any 7.2.x; "7.2.1" is exactly that.
runs_release() {
  local have=(${(s:.:)1}) want=(${(s:.:)2})
  (( ${#want} > 2 )) && [[ $1 == $2 ]] && return 0
  (( ${#want} <= 2 )) && [[ ${have[1]}.${have[2]} == ${want[1]}.${want[2]} ]]
}
todo=()
ok() { print "  ✓ $1" }
need() { print "  ✗ $1"; todo+=("$2") }

version=""
renew=false
for arg in "$@"; do
  case $arg in
    --renew-password) renew=true ;;
    -*) print -u2 "usage: Scripts/wp-release-preflight.sh [version] | --renew-password"; exit 2 ;;
    *) version=$arg ;;
  esac
done

# Writes the new password straight into the credentials file, so it never reaches a terminal or a transcript.
if $renew; then
  [[ -r $CREDS ]] || { print -u2 "No credentials file at $CREDS to update."; exit 2 }
  pw=$(cd $STUDIO && studio wp user application-password create admin "Quill release audit" --porcelain 2>/dev/null | tail -1)
  [[ ${#pw} -ge 20 ]] || { print -u2 "Studio did not return a new application password."; exit 2 }
  PW=$pw python3 - "$CREDS" <<'PY'
import json, os, sys
path = sys.argv[1]
creds = json.load(open(path))
creds['application_password'] = os.environ['PW']
tmp = path + '.tmp'
with os.fdopen(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), 'w') as f:
    json.dump(creds, f, indent=2)
os.replace(tmp, path)
PY
  unset pw
  print "✓ Stored a new Studio application password in $CREDS."
  exit 0
fi

# An unreachable api.wordpress.org must not read as "not released": the audit would postpone itself.
releases=$(curl -fsS -m 15 https://api.wordpress.org/core/stable-check/1.0/)
if [[ -z $releases ]]; then
  print -u2 "Cannot reach api.wordpress.org, so whether WordPress has shipped is unknown. Check the network and run this again."
  exit 2
fi
if [[ -z $version ]]; then
  version=$(curl -fsS -m 15 https://api.wordpress.org/core/version-check/1.7/ | json "d['offers'][0]['current']")
fi
[[ $version == <->.<->(.<->|) ]] || { print -u2 "Not a WordPress version: $version"; exit 2 }
parts=(${(s:.:)version})
short=$version
[[ ${#parts} == 3 && ${parts[3]} == 0 ]] && short=${parts[1]}.${parts[2]}
print "Release audit preflight for WordPress $short"

state=$(print -r -- $releases | json "d.get('$short', 'unreleased')")
if [[ $state == unreleased || -z $state ]]; then
  need "WordPress $short has not shipped (api.wordpress.org/core/stable-check)" \
    "(wait) WordPress $short is not out yet; the audit's steps from pinning on need the release."
else
  ok "WordPress $short has shipped ($state)"
fi

site=$([[ -r $CREDS ]] && json "d['site_url']" < "$CREDS")
if [[ -z $site ]]; then
  need "no Studio credentials at $CREDS" "(you) Create an application password on Studio and save it in $CREDS (chmod 600)."
  site=http://localhost:8881
fi
generator=$(curl -fsS -m 5 "$site/" 2>/dev/null | grep -io '<meta name="generator" content="WordPress [^"]*"' | sed -E 's/.*WordPress ([^"]*)"/\1/')
installed=$(sed -nE "s/^\\\$wp_version = '([^']+)';/\1/p" $STUDIO/wp-includes/version.php 2>/dev/null)
if [[ -z $generator ]]; then
  need "Studio is not answering at $site (install is on ${installed:-?})" \
    "(Claude) Start Studio: cd $STUDIO && studio site start"
elif ! runs_release $generator $short; then
  need "Studio runs WordPress $generator, not $short" \
    "(Claude) Move Studio to $short once it has shipped: cd $STUDIO && studio site set --wp $short"
else
  ok "Studio runs WordPress $generator at $site"
fi

if [[ -n $generator ]]; then
  me=$(python3 - "$CREDS" <<'EOF' 2>/dev/null
import sys, json, base64, urllib.request
c = json.load(open(sys.argv[1]))
auth = base64.b64encode(f"{c['username']}:{c['application_password']}".encode()).decode()
req = urllib.request.Request(c['site_url'].rstrip('/') + '/wp-json/wp/v2/users/me',
                             headers={'Authorization': 'Basic ' + auth, 'Accept': 'application/json'})
try:
    print(json.load(urllib.request.urlopen(req, timeout=10)).get('id', ''))
except Exception:
    print('')
EOF
)
  if [[ -n $me ]]; then
    ok "the Studio application password works"
  else
    need "the Studio application password was not accepted" \
      "(Claude) Make a new one, stored without printing it: Scripts/wp-release-preflight.sh --renew-password"
  fi
fi

quill_site=$([[ -r $QUILL_CREDS ]] && json "d.get('siteURL', '')" < "$QUILL_CREDS")
if [[ -z $quill_site ]]; then
  need "Quill is not connected to any site" "(you) Connect Quill to $site through its browser approval."
elif [[ ${quill_site%/} == ${site%/} ]]; then
  ok "Quill is connected to Studio ($quill_site)"
else
  need "Quill is connected to $quill_site, not Studio at $site" \
    "(you) Connect Quill to $site through its browser approval, and back to production after the audit."
fi

export_file=$(Scripts/wp-release-checks.sh --find-production-export)
if [[ -n $export_file ]]; then
  ok "production export: $export_file ($(stat -f %Sm -t '%Y-%m-%d' "$export_file"))"
else
  need "no production export on the Desktop (a Studio export does not count)" \
    "(you) Export production: wp-admin → Tools → Export → All content, saved to the Desktop."
fi

binary=Quill.app/Contents/MacOS/Quill
if [[ ! -x $binary || -n $(find Sources Package.swift build.sh -newer $binary -type f 2>/dev/null | head -1) ]]; then
  print "  · the dev build is missing or older than the source; Scripts/wp-release-checks.sh rebuilds it"
else
  ok "the dev build is current"
fi

if (( ${#todo} )); then
  print "\nStill to do:"
  for t in $todo; do print "  - $t"; done
  exit 1
fi
print "\n✓ Ready for the audit."
