#!/bin/bash
# Captures one reference in both appearances from a single framing (video/fidelity/capture.md).
# Run it in the background once the still's state is set; then Chris brings Quill to the front, holds
# still, flips Light/Dark in System Settings, and comes back to Quill.
#
#   bash video/fidelity/capture-when-ready.sh <scratch dir> <still> [on|off]
#
# <still> is a name from video/stills.js; on|off is whether the frame keeps the caret (default off).
# Writes video/out/references/<still>.png and <still>-dark.png, the window alone at 2x.
set -u
S="$1"; STILL="$2"; CARET="${3:-off}"
F="$(cd "$(dirname "$0")" && pwd)"
OUT="$F/../out/references"; mkdir -p "$OUT" "$S/burst"
frontmost() { osascript -e 'tell application "System Events" to get name of first application process whose frontmost is true'; }
appearance() { [ "$(defaults read -g AppleInterfaceStyle 2>/dev/null)" = Dark ] && echo dark || echo light; }
ID=$("$S/winid" Quill | head -1 | cut -d' ' -f1)

wait_until_settled() {   # Quill in front and the window unchanged (but for a caret) for ~3 seconds
  local still=0
  for _ in $(seq 1 400); do
    screencapture -o -l"$ID" -x "$S/watch-a.png"; sleep 1.5; screencapture -o -l"$ID" -x "$S/watch-b.png"
    if [ "$(frontmost)" = "Quill" ] && python3 "$F/frames.py" stable "$S/watch-a.png" "$S/watch-b.png"; then
      still=$((still + 1)); [ $still -ge 2 ] && return 0
    else
      still=0
    fi
  done
  echo "Quill never settled; nothing captured."; exit 1
}

capture() {   # $1 = light|dark
  rm -f "$S"/burst/*.png
  for i in $(seq 1 16); do screencapture -o -l"$ID" -x "$S/burst/$i.png"; done
  python3 "$F/frames.py" pick "$CARET" "$OUT/$STILL$([ "$1" = dark ] && echo -dark).png" "$S"/burst/*.png
}

# Fire on Quill *coming* to the front, so Chris has time to switch to it and frame.
while [ "$(frontmost)" = "Quill" ]; do sleep 1; done
for _ in $(seq 1 600); do [ "$(frontmost)" = "Quill" ] && break; sleep 1; done
wait_until_settled
FIRST=$(appearance)
echo "== $FIRST"; capture "$FIRST"
echo "Captured $FIRST. Waiting for the appearance to flip…"
for _ in $(seq 1 600); do [ "$(appearance)" != "$FIRST" ] && break; sleep 1; done
[ "$(appearance)" != "$FIRST" ] || { echo "The appearance never flipped."; exit 1; }
sleep 2
wait_until_settled
SECOND=$(appearance)
echo "== $SECOND"; capture "$SECOND"
