#!/usr/bin/env bash
# Runs Quill in a VMPal macOS VM, so testing it leaves this Mac's screen free. See docs/testing-plan.md, "Testing in a VM".
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: ./vm-test.sh             Build here, open Quill in the VM and leave the VM running.
       ./vm-test.sh --suspend   Suspend the VM when you're done.

  QUILL_VM=<name or ID>   Another VM than the one called macOS.
USAGE
}

cd "$(dirname "$0")"
vm="${QUILL_VM:-macOS}"
helper=/Applications/VMPal.app/Contents/Helpers/VMPalMachine.app/Contents/MacOS/VMPalMachine
if [ ! -x "$helper" ]; then echo "VMPal isn't installed." >&2; exit 2; fi
vmpal() { "$helper" --cli "$@"; }
in_vm() { vmpal exec "$vm" -- /bin/zsh -c "$1"; }

case "${1:-}" in
  "") ;;
  --suspend) vmpal suspend "$vm" > /dev/null; echo "Suspended: $vm"; exit 0 ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac

QUILL_BUILD_ONLY=1 ./build.sh

vmpal start "$vm" --wait > /dev/null
in_vm 'pkill -x Quill; while pgrep -qx Quill; do sleep 0.1; done
  mkdir -p ~/Applications && rm -rf ~/Applications/Quill.app'
vmpal cp "$PWD/Quill.app" "$vm:Applications/" > /dev/null

# Without a site Quill shows only the connect panel. This one never answers, which local drafts don't need.
in_vm 'dir=~/Library/"Application Support"/Quill
  [ -e "$dir/credentials.json" ] && exit 0
  mkdir -p "$dir" && umask 077
  print -r -- "{\"username\":\"vm\",\"siteURL\":\"http://localhost:8881\",\"appPassword\":\"none\"}" > "$dir/credentials.json"'

in_vm 'open ~/Applications/Quill.app'
echo "Opened in $vm: ~/Applications/Quill.app. Run ./vm-test.sh --suspend when you're done."
