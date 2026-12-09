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

# Every @wordpress package npm installed, at any depth. Pinning only the ones the tests name left the
# other fifty at npm's latest, ahead of the release: 7.2's private-apis then refused npm's newer dom.
installed() {
  [[ -f Scripts/package-lock.json ]] || return 0
  node -p "[...new Set(Object.keys(require('./Scripts/package-lock.json').packages).filter(k => k.includes('node_modules/@wordpress/')).map(k => k.slice(k.lastIndexOf('node_modules/@wordpress/') + 24)))].sort().join(' ')"
}
# Every version of @wordpress/$1 in the lockfile, nested copies included.
copies() {
  node -p "[...new Set(Object.entries(require('./Scripts/package-lock.json').packages).filter(([k]) => k.endsWith('node_modules/@wordpress/$1')).map(([, v]) => v.version))].sort().join(' ')"
}

typeset -A want
absent=()
fetch_want() {
  local p=$1 url="https://raw.githubusercontent.com/WordPress/gutenberg/$sha/packages/$1/package.json" code
  [[ -n ${want[$p]:-} ]] && return 0
  (( ${absent[(Ie)$p]} )) && return 0
  want[$p]=$(curl -fsS --retry 3 --retry-all-errors -m 20 "$url" 2>/dev/null | json "d['version']")
  [[ -n ${want[$p]} ]] && return 0
  unset "want[$p]"
  code=$(curl -sS -o /dev/null -w '%{http_code}' --retry 3 -m 20 "$url")
  # Not a Gutenberg package at this commit: nothing to pin it to.
  [[ $code == 404 ]] && { absent+=($p); return 0 }
  print -u2 "Could not read @wordpress/$p at $sha (HTTP $code)."
  exit 2
}

compare() {
  local p have mismatched=0 matched=0
  for p in ${(u)direct} ${(z)$(installed)}; do fetch_want $p; done
  for p in ${(ok)want}; do
    have=$( [[ -f Scripts/package-lock.json ]] && copies $p )
    if [[ $have == ${want[$p]} ]]; then
      (( matched++ ))
    else
      (( mismatched++ ))
      print "  @wordpress/${(r:36:)p} have ${(r:16:)${have:--}} release ${want[$p]}  MISMATCH"
    fi
  done
  local other=""
  (( mismatched )) && other="other "
  (( matched )) && print "  $matched $other@wordpress package(s) match the release"
  (( ${#absent} )) && print "  not in Gutenberg at this commit, left as npm resolves them: ${absent[*]}"
  return $(( mismatched > 0 ))
}

if compare; then
  print "✓ Already pinned to WordPress $short."
  exit 0
fi
if ! $apply; then
  print "Not pinned to WordPress $short. Run again with --apply to pin and reinstall."
  exit 1
fi

# A new pin can pull in a @wordpress package the old install lacked, so pin and reinstall until nothing new appears.
for round in 1 2 3; do
  pins=""
  for p in ${(k)want}; do pins+="$p=${want[$p]} "; done
  node -e '
    const fs = require("fs")
    const file = "Scripts/package.json"
    const pkg = JSON.parse(fs.readFileSync(file, "utf8"))
    const want = Object.fromEntries(process.argv[1].trim().split(" ").map(kv => kv.split("=")))
    for (const p of process.argv[2].split(" ")) pkg.devDependencies["@wordpress/" + p] = want[p]
    const kept = Object.fromEntries(Object.entries(pkg.overrides ?? {}).filter(([k]) => !k.startsWith("@wordpress/")))
    pkg.overrides = { ...kept, ...Object.fromEntries(Object.keys(want).sort().map(p => ["@wordpress/" + p, want[p]])) }
    fs.writeFileSync(file, JSON.stringify(pkg, null, 2) + "\n")
  ' "$pins" "${(j: :)${(u)direct}}" || exit 2

  # A lockfile keeps nested copies at their old versions, so the overrides only reach them on a fresh resolve.
  rm -rf Scripts/node_modules Scripts/package-lock.json
  (cd Scripts && npm install --no-audit --no-fund) || { print -u2 "npm install failed."; exit 2 }

  before=${#want}
  for p in ${(z)$(installed)}; do fetch_want $p; done
  (( ${#want} == before )) && break
done

print "After pinning:"
if ! compare; then
  print -u2 "Some @wordpress packages still differ from the release: every validator suite would test the wrong code. Check the overrides."
  exit 1
fi
print "✓ Pinned to WordPress $short. Next: ./test.sh, then commit Scripts/package.json and Scripts/package-lock.json once the user says so."
