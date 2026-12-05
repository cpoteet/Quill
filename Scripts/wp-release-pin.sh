#!/bin/zsh
# Pins the @wordpress test packages to what a WordPress release ships; docs/wordpress-release-audit.md, "Pin the test packages".
set -u
cd "$(dirname "$0")/.."

apply=false
version=""
for arg in "$@"; do
  case $arg in
    --apply) apply=true ;;
    -*) print -u2 "usage: Scripts/wp-release-pin.sh [version] [--apply]"; exit 2 ;;
    *) version=$arg ;;
  esac
done

json() { python3 -c "import sys,json; d=json.load(sys.stdin); print($1)" 2>/dev/null }

releases=$(curl -fsS -m 15 https://api.wordpress.org/core/stable-check/1.0/)
[[ -n $releases ]] || { print -u2 "Cannot reach api.wordpress.org; check the network."; exit 2 }
if [[ -z $version ]]; then
  version=$(curl -fsS -m 15 https://api.wordpress.org/core/version-check/1.7/ | json "d['offers'][0]['current']")
  [[ -n $version ]] || { print -u2 "Could not read the current WordPress version from api.wordpress.org."; exit 2 }
fi
# Releases are tagged x.y.z; a bare x.y in wordpress-develop is the moving branch, never a release.
parts=(${(s:.:)version})
(( ${#parts} == 2 )) && parts+=(0)
tag=${(j:.:)parts}
[[ $tag == <->.<->.<-> ]] || { print -u2 "Not a WordPress version: $version"; exit 2 }
short=$tag
[[ ${parts[3]} == 0 ]] && short=${parts[1]}.${parts[2]}
state=$(print -r -- $releases | json "d.get('$short', 'unreleased')")
if [[ $state == unreleased || -z $state ]]; then
  print -u2 "WordPress $short has not shipped: api.wordpress.org/core/stable-check does not list it."
  exit 2
fi

sha=$(curl -fsS "https://raw.githubusercontent.com/WordPress/wordpress-develop/refs/tags/$tag/package.json" 2>/dev/null | json "d['gutenberg']['sha']")
[[ -n $sha ]] || { print -u2 "The wordpress-develop tag $tag names no Gutenberg commit."; exit 2 }
print "WordPress $tag ($state), Gutenberg $sha"

direct=(block-serialization-default-parser blocks block-library format-library)
node -e 'process.exit(require("./Scripts/package.json").devDependencies?.["@wordpress/block-editor"] ? 0 : 1)' && direct+=(block-editor)
overridden=(blocks block-editor components compose data private-apis rich-text)

typeset -A want
mismatch=0
for p in ${(u)direct} ${(u)overridden}; do
  [[ -n ${want[$p]:-} ]] && continue
  want[$p]=$(curl -fsS "https://raw.githubusercontent.com/WordPress/gutenberg/$sha/packages/$p/package.json" | json "d['version']")
  [[ -n ${want[$p]} ]] || { print -u2 "Could not read @wordpress/$p at $sha."; exit 2 }
  have=$(node -p "require('./Scripts/package-lock.json').packages['node_modules/@wordpress/$p']?.version ?? '-'")
  # A nested copy at another version is the split that once loaded two private-apis and broke every validator suite.
  nested=$(node -p "[...new Set(Object.entries(require('./Scripts/package-lock.json').packages).filter(([k, v]) => k.endsWith('/node_modules/@wordpress/$p') && v.version !== '${want[$p]}').map(([, v]) => v.version))].join(' ')")
  [[ ${want[$p]} == $have && -z $nested ]] && mark="" || { mark="  MISMATCH"; mismatch=1 }
  [[ -n $nested ]] && mark+=" (nested copies at $nested)"
  print "  @wordpress/${(r:36:)p} have ${(r:10:)have} release ${want[$p]}$mark"
done

if (( ! mismatch )); then
  print "✓ Already pinned to WordPress $short."
  exit 0
fi
if ! $apply; then
  print "Not pinned to WordPress $short. Run again with --apply to pin and reinstall."
  exit 1
fi

pins=""
for p in ${(k)want}; do pins+="$p=${want[$p]} "; done
node -e '
  const fs = require("fs")
  const file = "Scripts/package.json"
  const pkg = JSON.parse(fs.readFileSync(file, "utf8"))
  const want = Object.fromEntries(process.argv[1].trim().split(" ").map(kv => kv.split("=")))
  for (const p of process.argv[2].split(" ")) pkg.devDependencies["@wordpress/" + p] = want[p]
  for (const p of process.argv[3].split(" ")) pkg.overrides["@wordpress/" + p] = want[p]
  fs.writeFileSync(file, JSON.stringify(pkg, null, 2) + "\n")
' "$pins" "${(j: :)${(u)direct}}" "${(j: :)overridden}" || exit 2

# A lockfile keeps nested copies at their old versions, so the overrides only reach them on a fresh resolve.
rm -rf Scripts/node_modules Scripts/package-lock.json
(cd Scripts && npm install --no-audit --no-fund) || { print -u2 "npm install failed."; exit 2 }

copies=$(cd Scripts && npm ls @wordpress/private-apis --all --parseable 2>/dev/null | xargs -I{} node -p "require('{}/package.json').version" | sort -u)
if [[ $(print -l $copies | wc -l | tr -d ' ') != 1 ]]; then
  print -u2 "More than one @wordpress/private-apis version installed ($copies): every validator suite will fail. Check the overrides."
  exit 1
fi
print "✓ Pinned to WordPress $short. Next: ./test.sh, then commit Scripts/package.json and Scripts/package-lock.json once the user says so."
