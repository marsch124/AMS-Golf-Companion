#!/bin/bash
# A round played while a newer version has the shared file, on the real path.  Tools/update-check.sh <simulator id> <derived data>
# Needs a finished build-for-testing. Wipes THIS app on THAT simulator (which has no iCloud): use a simulator of your own.
set -eu
cd "$(dirname "$0")/.."
ID="$1"; DD="$2"; BID=com.schabbauer.AMSGolfCompanion
xcrun simctl uninstall "$ID" $BID 2>/dev/null || true
xcrun simctl install "$ID" "$DD/Build/Products/Debug-iphonesimulator/"*Golf*Companion.app
where_() { echo "$(xcrun simctl get_app_container "$ID" $BID data)/Library/Application Support/AMSGolfCompanion"; }
HOME_DIR="$(where_)"
mkdir -p "$HOME_DIR"
python3 - "$HOME_DIR/golf.json" <<'PY'
import json, sys
t = "2026-12-01T10:00:00.000Z"
json.dump({"format": 99, "rounds": [], "handicaps": [], "courses": [{"id": "c1", "meta": {"createdAt": t, "modifiedAt": t}, "name": "Test Nine", "holeCount": 9,
  "newThing": "added by a newer version", "tees": [{"id": "t1", "name": "Yellow"}], "holes": [{"number": n, "par": 4, "index": n} for n in range(1, 10)]}]}, open(sys.argv[1], "w"))
PY
BEFORE=$(shasum "$HOME_DIR/golf.json" | cut -c1-40)
TEST_RUNNER_NEEDS_UPDATE=1 xcodebuild test-without-building -project AMSGolfCompanion.xcodeproj -scheme AMSGolfCompanion -destination "id=$ID" -derivedDataPath "$DD" \
  -only-testing:AMSGolfCompanionUITests/GolfUITests/testRealRoundWhileTheAppNeedsAnUpdate 2>&1 | grep -E "error:|Executed|skipped" | sort -u
xcrun simctl terminate "$ID" $BID 2>/dev/null || true
HOME_DIR="$(where_)"     # the test run installs the app again: its folder moves, with everything in it
[ "$BEFORE" = "$(shasum "$HOME_DIR/golf.json" | cut -c1-40)" ] || { echo "FAILED: the newer version's file was written over"; exit 1; }
[ -f "$HOME_DIR/golf-waiting.json" ] || { echo "FAILED: no waiting round"; exit 1; }
echo "the newer file is untouched, the round waits"
# The app is updated: the same file in a format this version knows.
python3 - "$HOME_DIR/golf.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1])); d["format"] = 3; json.dump(d, open(sys.argv[1], "w"))
PY
xcrun simctl launch "$ID" $BID >/dev/null
for _ in $(seq 1 30); do sleep 1; [ -f "$HOME_DIR/golf-waiting.json" ] || break; done
sleep 2
python3 - "$HOME_DIR" <<'PY'
import json, os, sys
d = json.load(open(sys.argv[1] + "/golf.json"))
assert len(d["rounds"]) == 1 and d["rounds"][0]["holes"][0]["strokes"] == 5, "the round did not reach the shared file"
assert not os.path.exists(sys.argv[1] + "/golf-waiting.json"), "the waiting file is still there"
print("UPDATE CHECK PASSED: the round is in the shared file")
PY
