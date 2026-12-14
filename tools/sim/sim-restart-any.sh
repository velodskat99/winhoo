#!/bin/bash
# Like sim-restart.sh, but accepts the simulator on any port 1234-1238 (it moves off 1234 when that port is still held).
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
PAT="ConnectIQ.app/Contents/MacOS/simulator"
pkill -f "$PAT" 2>/dev/null
for i in $(seq 1 40); do pgrep -f "$PAT" > /dev/null || break; perl -e 'select(undef, undef, undef, 0.25)'; done
perl -e 'select(undef, undef, undef, 2)'
open "$SDK/bin/ConnectIQ.app"
for i in $(seq 1 120); do
    if lsof -nP -iTCP -sTCP:LISTEN 2>/dev/null | grep simulator | grep -qE ':123[4-8] '; then
        perl -e 'select(undef, undef, undef, 1.5)'
        echo "simulator ready on $(lsof -nP -iTCP -sTCP:LISTEN 2>/dev/null | grep simulator | grep -oE ':123[4-8] ' | head -1)"
        exit 0
    fi
    perl -e 'select(undef, undef, undef, 0.5)'
done
echo "simulator did not start within 60 s"; exit 1
