#!/bin/bash
# Quit and reopen the Connect IQ simulator, then wait (at most 60 s) until it listens on port 1234.
# The plan requires a fresh simulator before every monkeydo run (a reused one hangs).
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
PAT="ConnectIQ.app/Contents/MacOS/simulator"
pkill -f "$PAT" 2>/dev/null
for i in $(seq 1 40); do
    pgrep -f "$PAT" > /dev/null || break
    perl -e 'select(undef, undef, undef, 0.25)'
done
open "$SDK/bin/ConnectIQ.app"
for i in $(seq 1 120); do
    if lsof -nP -iTCP:1234 -sTCP:LISTEN 2>/dev/null | grep -q simulator; then
        # Give the simulator a moment to finish starting after it opens the port.
        perl -e 'select(undef, undef, undef, 1.5)'
        echo "simulator ready"
        exit 0
    fi
    perl -e 'select(undef, undef, undef, 0.5)'
done
echo "simulator did not start within 60 s"
exit 1
