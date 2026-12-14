#!/bin/bash
# Usage: pull-run.sh <outdir>. Lists the Edge's files, then pulls the probe log, crash logs,
# Debug/inr.log and the three newest Debug/EventLogs files into <outdir>. Masks the serial.
# libmtp tools: MTP_BIN (folder with mtp-files etc.), else mtp-files on PATH (brew install libmtp).
# For an unpacked libmtp bottle also set MTP_LIB to its lib folder.
if [ -z "$MTP_BIN" ] && command -v mtp-files > /dev/null; then MTP_BIN="$(dirname "$(command -v mtp-files)")"; fi
[ -n "$MTP_BIN" ] && [ -x "$MTP_BIN/mtp-files" ] || { echo "libmtp tools not found: set MTP_BIN, or brew install libmtp"; exit 1; }
B="$MTP_BIN"
[ -n "$MTP_LIB" ] && export DYLD_FALLBACK_LIBRARY_PATH="$MTP_LIB:/opt/homebrew/opt/libusb/lib"
export LANG=en_US.UTF-8
OUT="$1"; mkdir -p "$OUT"
# Folder IDs change between connections: look them up by name (indentation = depth).
"$B/mtp-folders" > "$OUT/folders.txt" 2>&1 || { echo "mtp-folders failed"; exit 1; }
fid() { awk -v pat="$1" '$0 ~ pat {print $1; exit}' "$OUT/folders.txt"; }
APPS=$(fid "^[0-9]+\t  Apps$"); LOGS=$(fid "^[0-9]+\t    LOGS$"); MEDIA=$(fid "^[0-9]+\t    Media$")
DEBUG=$(fid "^[0-9]+\t  Debug$"); EVENTS=$(fid "^[0-9]+\t    EventLogs$")
echo "folders: Apps=$APPS LOGS=$LOGS Media=$MEDIA Debug=$DEBUG EventLogs=$EVENTS"
[ -n "$APPS" ] && [ -n "$LOGS" ] && [ -n "$MEDIA" ] && [ -n "$DEBUG" ] && [ -n "$EVENTS" ] || { echo "folder lookup failed"; exit 1; }
"$B/mtp-files" > "$OUT/files.txt" 2>&1 || { echo "mtp-files failed"; exit 1; }
awk '/^File ID:/{id=$3} /Filename:/{fn=$0; sub(/.*Filename: /,"",fn)} /File size/{sz=$3} /Parent ID:/{print $3"\t"id"\t"fn"\t"sz}' "$OUT/files.txt" > "$OUT/index.tsv"
echo "files indexed: $(wc -l < "$OUT/index.tsv" | tr -d ' ')"
echo "--- LOGS, Media, Apps:"; awk -F'\t' -v a="$APPS" -v l="$LOGS" -v m="$MEDIA" '$1==l || $1==m || $1==a' "$OUT/index.tsv" | sort -n
echo "--- .SEN markers:"; grep -i "\.SEN" "$OUT/index.tsv" | cut -f3
pull() { "$B/mtp-getfile" "$1" "$OUT/$2" > /dev/null 2>&1 && echo "pulled $2 ($(stat -f %z "$OUT/$2") B)" || echo "FAILED $2"; }
awk -F'\t' -v l="$LOGS" '$1==l' "$OUT/index.tsv" | while IFS=$'\t' read p id fn sz; do pull "$id" "$fn"; done
awk -F'\t' -v d="$DEBUG" '$1==d && $3=="inr.log"' "$OUT/index.tsv" | while IFS=$'\t' read p id fn sz; do pull "$id" "inr.log"; done
awk -F'\t' -v e="$EVENTS" '$1==e' "$OUT/index.tsv" | sort -t$'\t' -k3 | tail -3 | while IFS=$'\t' read p id fn sz; do pull "$id" "EV_$fn"; done
