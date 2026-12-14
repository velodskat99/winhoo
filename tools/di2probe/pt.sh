#!/bin/bash
# Di2 Probe unit tests: build the test prg for edge1040 with warnings on, restart the simulator, run.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"   # project folder (this script is in tools/<name>/)
KEY="${KEY:-$ROOT/developer_key.der}"   # signing key; KEY=... overrides
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
mkdir -p "$ROOT/.superpowers/di2probe-logs"
LOG="$ROOT/.superpowers/di2probe-logs/pt-$(date +%H%M%S).log"
cd "$ROOT/di2probe" || exit 2
mkdir -p bin
"$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/Di2ProbeTest.prg -y "$KEY" --unit-test -w > "$LOG" 2>&1
grep -E "WARNING|ERROR" "$LOG" | sed "s|$ROOT/||g" | head -40
if ! grep -q "BUILD SUCCESSFUL" "$LOG"; then echo "BUILD FAILED (log: $LOG)"; exit 1; fi
"$ROOT/tools/sim/sim-restart-any.sh" || exit 3; sleep 5
perl -e 'alarm shift; exec @ARGV' 120 "$SDK/bin/monkeydo" "$PWD/bin/Di2ProbeTest.prg" edge1040 -t >> "$LOG" 2>&1
grep -E "^(PASSED|FAILED)|Ran [0-9]+ tests|^.{0,60}(FAIL|ERROR)" "$LOG" | tail -30
echo "log: $LOG"
grep -q "WARNING" "$LOG" && { echo "WARNINGS PRESENT"; exit 4; }
grep -q "^PASSED" "$LOG"
