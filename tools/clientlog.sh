#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# clientlog.sh — STAGE 2 of the chain: run the REAL xymon client script for this
# OS (xymon-client/xymonclient-<os>.sh, copied from source by read-xymon.sh) and
# capture what it EMITS -- the clientlog. This is the client's output after its
# own processing (df -P + filesystem filter, #1060 BusyBox handling, run=
# groups), as opposed to the raw tool output capture.sh records (stage 1). The
# diff between the two is exactly the client's transformation.
set -eu
ROOT=${FIXTURES_ROOT:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}
OS=$(uname -s | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
OSVER=$(uname -r)
LANE=${LANE:-"$OS-$OSVER"}; lane_safe=$(printf '%s' "$LANE" | tr '/: ' '---')
script="$ROOT/xymon-client/xymonclient-$OS.sh"
[ -f "$script" ] || { echo "no client script for $OS ($script); run read-xymon.sh"; exit 2; }
mkdir -p "$ROOT/clientlog"
# The client script emits all sections to stdout; sections needing binaries
# (logfetch, clientupdate) may warn on stderr -- df/ps/mem/ports are self-contained.
sh "$script" > "$ROOT/clientlog/$lane_safe.txt" 2>/dev/null || true
# Right after, the TRUE tool output for the sections the client filters (disk,
# inode), from the same commands capture.sh runs: same lane, same moment, so
# crosscheck can show what the client changed. The stored samples cannot: they
# are one per build, from whichever lane captured it first.
list="$ROOT/commands/$OS.list"
if [ -f "$list" ]; then
	grep -E '^(disk|inode)\|' "$list" | while IFS='|' read -r section tool cmd; do
		echo "[$section]"; sh -c "$cmd" 2>/dev/null || true
	done > "$ROOT/clientlog/$lane_safe.raw.txt"
fi
echo "clientlog ($LANE) -> clientlog/$lane_safe.txt ($(wc -l < "$ROOT/clientlog/$lane_safe.txt") lines)"
