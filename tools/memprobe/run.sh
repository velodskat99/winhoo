#!/bin/bash
# Task 12 memory probe: scratch copy of zoompage/ (shared/ linked from the project), patched by patch.py,
# built per model into <project>/zoompage/bin/WinhooMem-<model>.prg (the simulator only loads prgs
# from inside the project), then run 35 s per model on a freshly restarted simulator.
# usage: [KEY=<key.der>] [COPY=<name>] [EXTRA="patch_x.py ..."] run.sh [models...]   (default: all 7)
#   COPY: copy folder under .superpowers (default memprobe-copy); EXTRA: more patches from this folder,
#   e.g. COPY=memprobe-blue EXTRA=patch_i3.py run.sh edge1040  (blue-streak wind cell).
# The copy is refreshed from the current tree on every run, so it never measures stale code.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"   # project folder (this script is in tools/<name>/)
KEY="${KEY:-$ROOT/developer_key.der}"   # signing key; KEY=... overrides
T="$(cd "$(dirname "$0")" && pwd)"
C="$ROOT/.superpowers/${COPY:-memprobe-copy}"
L="$C-logs"
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
MODELS="${*:-edge540 edge840 edge1040 edge550 edge850 edge1050 edge1060}"
mkdir -p "$C" || exit 1
rsync -a --delete -I --exclude bin "$ROOT/zoompage/" "$C/zoompage/" || exit 1
[ -L "$C/shared" ] || ln -s "$ROOT/shared" "$C/shared" || exit 1
python3 -I "$T/patch.py" "$C/zoompage" || exit 1
for p in $EXTRA; do python3 -I "$T/$p" "$C/zoompage" || exit 1; done
mkdir -p "$L"
for d in $MODELS; do
    OUT="$ROOT/zoompage/bin/WinhooMem-$d.prg"
    "$SDK/bin/monkeyc" -f "$C/zoompage/monkey.jungle" -d "$d" -o "$OUT" -y "$KEY" > "$L/build-$d.log" 2>&1
    if ! grep -q "BUILD SUCCESSFUL" "$L/build-$d.log"; then
        echo "$d BUILD FAILED"; grep -E "ERROR" "$L/build-$d.log" | sed "s|$ROOT/||g; s|$C/||g" | head -5; continue
    fi
    "$ROOT/tools/sim/sim-restart.sh" > /dev/null || { echo "$d simulator did not start"; continue; }
    LOG="$L/run-$d.log"
    (cd "$ROOT/zoompage" && nohup "$SDK/bin/monkeydo" "$OUT" "$d" > "$LOG" 2>&1 &)
    sleep 35
    pkill -f "bin/shell --transport" 2>/dev/null
    pkill -f "monkeydo" 2>/dev/null
    echo "$d $(grep -c MEMPEAK "$LOG") peaks; last: $(grep MEMPEAK "$LOG" | tail -1)"
    grep -iE "error|crash|stack|out of memory" "$LOG" | head -3
done
