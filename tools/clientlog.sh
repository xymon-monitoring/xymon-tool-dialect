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
# The BSD (and HP-UX) clients read memory through a small xymon helper,
# $XYMONHOME/bin/<os>-meminfo, that a real install compiles. Without it [meminfo]
# is empty and the server cannot compute memory, so build it from the copied
# source, as an install would. If that fails, the run goes on and says so.
xh=$(mktemp -d); trap 'rm -rf "$xh"' EXIT
helper=$(printf '%s' "$OS" | tr -d -)-meminfo
if [ -f "$ROOT/xymon-client/$helper.c" ]; then
	mkdir -p "$xh/bin"
	cc -o "$xh/bin/$helper" "$ROOT/xymon-client/$helper.c" 2>/dev/null \
		|| echo "clientlog: cannot build $helper; [meminfo] will be empty" >&2
fi
XYMONHOME=$xh sh "$script" > "$ROOT/clientlog/$lane_safe.txt" 2>/dev/null || true
# Right after, the TRUE tool output for the sections the client filters (disk,
# inode), from the same commands capture.sh runs: same lane, same moment, so
# crosscheck can show what the client changed. The stored samples cannot: they
# are one per build, from whichever lane captured it first.
list="$ROOT/commands/$OS.list"
if [ -f "$list" ]; then
	# awk, not grep -E: Solaris /usr/bin/grep has no -E (portable sh, as capture.sh)
	awk -F'|' '$1 == "disk" || $1 == "inode"' "$list" | while IFS='|' read -r section tool cmd; do
		echo "[$section]"; sh -c "$cmd" 2>/dev/null || true
	done > "$ROOT/clientlog/$lane_safe.raw.txt"
fi
echo "clientlog ($LANE) -> clientlog/$lane_safe.txt ($(wc -l < "$ROOT/clientlog/$lane_safe.txt") lines)"
