#!/bin/bash
# T: build an app's unit-test prg for edge1040 with warnings on, restart the simulator, run the tests.
# Prints build warnings/errors and the test summary. Exit 0 only when the build has no WARNING and the
# tests print PASSED.
# Usage: [KEY=<key.der>] tools/test.sh [zoompage|datafield]   (default zoompage; works from any directory)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEY="${KEY:-$ROOT/developer_key.der}"
APP="${1:-zoompage}"
NAME=WinhooTest
[ "$APP" = datafield ] && NAME=WindStreaksTest
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
mkdir -p "$ROOT/.superpowers/logs"
LOG="$ROOT/.superpowers/logs/test-$APP-$(date +%Y%m%d-%H%M%S).log"
cd "$ROOT/$APP" || exit 2
mkdir -p bin
"$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o "bin/$NAME.prg" -y "$KEY" --unit-test -w > "$LOG" 2>&1
grep -E "WARNING|ERROR" "$LOG" | sed "s|$ROOT/||g" | head -40
if ! grep -q "BUILD SUCCESSFUL" "$LOG"; then
    echo "BUILD FAILED (full log: $LOG)"
    exit 1
fi
"$ROOT/tools/sim/sim-restart.sh" || exit 3
perl -e 'alarm shift; exec @ARGV' 120 "$SDK/bin/monkeydo" "$PWD/bin/$NAME.prg" edge1040 -t >> "$LOG" 2>&1
grep -E "^(PASSED|FAILED)|Ran [0-9]+ tests|^.{0,60}(FAIL|ERROR)" "$LOG" | tail -40
echo "full log: $LOG"
if grep -q "WARNING" "$LOG"; then
    echo "WARNINGS PRESENT"
    exit 4
fi
grep -q "^PASSED" "$LOG"
