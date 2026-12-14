#!/bin/bash
# Restart the simulator in the background (open -g: it does not take focus) and load one prg from
# <project>/zoompage/bin. usage: load.sh <prg-file-name> <device>
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"   # project folder (this script is in tools/sim/)
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
T="$(cd "$(dirname "$0")" && pwd)"
PAT="ConnectIQ.app/Contents/MacOS/simulator"
pkill -f "bin/shell --transport" 2>/dev/null
pkill -f "$PAT" 2>/dev/null
for i in $(seq 1 40); do pgrep -f "$PAT" > /dev/null || break; perl -e 'select(undef,undef,undef,0.25)'; done
open -g "$SDK/bin/ConnectIQ.app"
ready=""
for i in $(seq 1 120); do
    if lsof -nP -iTCP -sTCP:LISTEN 2>/dev/null | grep -E "^simulator .*:123[4-8] " > /dev/null; then ready=1; break; fi
    perl -e 'select(undef,undef,undef,0.5)'
done
[ -n "$ready" ] || { echo "simulator did not start"; exit 1; }
perl -e 'select(undef,undef,undef,1.5)'
mkdir -p "$ROOT/.superpowers/sim-logs"
LOG="$ROOT/.superpowers/sim-logs/run-${1%.prg}.log"
(cd "$ROOT/zoompage" && nohup "$SDK/bin/monkeydo" "$ROOT/zoompage/bin/$1" "$2" > "$LOG" 2>&1 &)
perl -e 'select(undef,undef,undef,9)'
echo "loaded $1 on $2"; grep -iE "error|exception|crash" "$LOG" | head -3
