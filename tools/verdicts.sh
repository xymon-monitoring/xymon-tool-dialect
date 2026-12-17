#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# verdicts.sh — feed every committed clientlog to the REAL server (pipeline.sh,
# hops 3-4) and print one markdown row per lane: the disk, inode, memory,
# procs and ports colours, "none" where the server produced no status, and pipeline.sh's "!!"
# notes (impossible memory values, a ps or netstat section the server could
# not read). Each lane's OS is read from its coverage
# file. Reuse a built tree with XYMON_SRC=<dir>; pipeline.sh builds one if not.
# crosscheck.sh reads the committed result for its level-2 matrix:
#   XYMON_SRC=<dir> sh tools/verdicts.sh > analysis/verdicts.md
set -eu
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
echo "# server verdicts: xymond_client at $(cat "$ROOT/XYMON_SHA" 2>/dev/null || echo '?') on the committed clientlogs"
echo
echo "| lane | disk | inode | memory | procs | ports | notes |"
echo "|---|---|---|---|---|---|---|"
for cl in "$ROOT"/clientlog/*.txt; do
	case $cl in *.raw.txt) continue;; esac
	lane=$(basename "$cl" .txt)
	os=$(awk -F'\t' 'NR == 1 { print $1 }' "$ROOT/coverage/$lane.txt" 2>/dev/null || true)
	case $os in
		'')    continue;;          # no coverage file: lane unknown
		sunos) os=solaris;;        # the server's name for it
	esac
	out=$(CLIENTLOG=$cl CLIENTOS=$os CLIENTCLASS=$lane sh "$ROOT/tools/pipeline.sh" 2>/dev/null || true)
	col() { printf '%s\n' "$out" | sed -nE "s/^status [^ ]+\\.$1 ([a-z]+).*/\\1/p" | head -n 1; }
	notes=$(printf '%s\n' "$out" | sed -n 's/^ *!! //p' | tr '\n' ';' | sed 's/;$//; s/;/; /g')
	echo "| $lane | $(col disk) | $(col inode) | $(col memory) | $(col procs) | $(col ports) | $notes |"
done
