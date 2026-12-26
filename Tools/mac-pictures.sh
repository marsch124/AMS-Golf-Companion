#!/bin/bash
# Quiet pictures of the Mac app with invented sample data: each page opens by itself (launch arguments),
# behind the other windows, and closes again. Needs no click and no fingerprint.
#   Tools/mac-pictures.sh <built .app> <out-folder>          (ONLY="41,49" in front: just those pictures)
# Build the copy under its own name and without the sandbox first (a copy with the real name shares the
# real app's folder):
#   xcodebuild build -project AMSGolfCompanion.xcodeproj -scheme AMSGolfCompanion -destination 'platform=macOS' \
#     -derivedDataPath <dd> PRODUCT_BUNDLE_IDENTIFIER=com.schabbauer.AMSGolfCompanion.lookcheck \
#     CODE_SIGN_IDENTITY=- CODE_SIGN_ENTITLEMENTS="" CODE_SIGNING_REQUIRED=NO
set -e
APP="$1"; OUT="$2"; HERE="$(cd "$(dirname "$0")" && pwd)"
[ -d "$APP" ] && [ -n "$OUT" ] || { echo "usage: mac-pictures.sh <built .app> <out-folder>"; exit 1; }
mkdir -p "$OUT"
WINID="${TMPDIR:-/tmp}/AMSGolfCompanion-winid"
swiftc -O "$HERE/winid.swift" -o "$WINID"
[ -x "$WINID" ] || { echo "window finder not built"; exit 1; }
caffeinate -d -t 300 & CAF=$!
shot() {
  n=$1; shift
  # ONLY="41,49,50" takes just those pictures (a release looks at its changed pages only).
  if [ -n "${ONLY:-}" ] && ! echo ",$ONLY," | grep -q ",${n%%-*},"; then return; fi
  # Joined arguments (-open:hole): a bare word would be taken for a file to open, and no window would show.
  # WAIT=9 in front gives a satellite picture the time to load.
  # FRONT=1 opens the window in front for once: a map draws nothing in a window that lies behind others.
  # Only when nobody is at the Mac.
  if [ -n "${FRONT:-}" ]; then HOW="-n"; else HOW="-g -n"; fi
  open $HOW "$APP" --args -ApplePersistenceIgnoreState YES -demo "$@" || { echo "not opened: $n"; return; }
  sleep "${WAIT:-4}"
  PID=$(pgrep -n -f "$APP/Contents/MacOS/AMSGolfCompanion" || true)
  [ -n "$PID" ] || { echo "not started: $n"; return; }
  # A sheet is its own window: take the biggest id last, so the page and its sheet both get a picture.
  i=0
  for WID in $("$WINID" "$PID" | cut -d' ' -f1); do i=$((i+1)); screencapture -x -o -l"$WID" "$OUT/$n-$i.png" || echo "no picture: $n"; done
  [ $i -gt 0 ] || echo "no window: $n"
  kill "$PID" 2>/dev/null || true; sleep 1
}
shot 41-home -look:light
shot 42-hole -look:light -open:hole
shot 43-round18 -look:light -open:round18
shot 44-course -look:dark -open:course
shot 45-settings -look:dark -open:settings
shot 46-start -look:light -noRound -sheet:start
shot 47-handicap -look:dark -sheet:handicap
shot 48-editor -look:light -open:course -sheet:editor
shot 49-rules -look:light -open:rules
shot 50-rule -look:dark -open:rule
# 0.3: the hole's picture, picked up, the big picture, Place the holes, a hole's note.
shot 51-hole-picked -look:dark -open:hole -picked
shot 52-bigmap -look:light -open:hole -sheet:bigmap
shot 53-place -look:light -open:course -sheet:place
shot 54-holenote -look:dark -open:hole -sheet:holenote
# 0.4: the course search (invented answers, never the internet), the course found, the key page, the editor filled.
shot 55-find -look:light -noRound -open:courses -sheet:find -find:results
shot 56-found -look:dark -noRound -open:courses -sheet:find -find:course
shot 57-key -look:light -open:settings -sheet:key
shot 58-filled -look:light -noRound -open:courses -sheet:find -find:use
shot 59-nokey -look:dark -noRound -open:courses -sheet:find -find:nokey
shot 60-failed -look:light -noRound -open:courses -sheet:find -find:used
shot 61-offline -look:dark -noRound -open:courses -sheet:find -find:offline
# 0.5: a course checked against the internet, the editor with the club's page and each nine's rating, the holes
# fetched from OpenStreetMap (an invented answer, never the internet).
shot 62-check -look:light -open:course -sheet:check -find:check
shot 63-filled-map -look:dark -noRound -open:courses -sheet:find -find:use
shot 64-place-fetch -look:dark -noPlaces -open:course -sheet:place
kill $CAF 2>/dev/null || true
ls "$OUT" | wc -l
