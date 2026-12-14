#!/bin/bash
# B: release builds for every supported Edge (x40, x50, x60) with warnings on.
# Usage: [KEY=<key.der>] tools/build-all.sh [zoompage|datafield]   (default zoompage; works from any directory)
# Prints one line per model; exit 0 only when all build with no WARNING or ERROR.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEY="${KEY:-$ROOT/developer_key.der}"
APP="${1:-zoompage}"
NAME=Winhoo
[ "$APP" = datafield ] && NAME=WindStreaks
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
cd "$ROOT/$APP" || exit 2
mkdir -p bin
FAILS=0
for d in edge540 edge840 edge1040 edge550 edge850 edge1050 edge1060; do
    OUT=$("$SDK/bin/monkeyc" -f monkey.jungle -d "$d" -o "bin/$NAME-$d.prg" -y "$KEY" -w 2>&1)
    if echo "$OUT" | grep -q "BUILD SUCCESSFUL"; then st=OK; else st=FAIL; FAILS=$((FAILS + 1)); fi
    nw=$(echo "$OUT" | grep -c "WARNING")
    ne=$(echo "$OUT" | grep -c "ERROR")
    [ "$nw" -gt 0 ] && FAILS=$((FAILS + 1))
    echo "$d $st warnings=$nw errors=$ne size=$(stat -f %z "bin/$NAME-$d.prg" 2>/dev/null)"
    echo "$OUT" | grep -E "WARNING|ERROR" | sed "s|$ROOT/||g" | head -6
done
exit $FAILS
