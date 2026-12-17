#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# verdicts.sh — feed every committed clientlog to the REAL server (pipeline.sh,
# hops 3-4) and print one markdown row per lane: the disk, inode, memory,
# procs and ports colours, "none" where the server produced no status, and pipeline.sh's "!!"
# notes (impossible memory values, a ps or netstat section the server could
# not read). Each lane's OS is read from its coverage
# file. Reuse a built tree with XYMON_SRC=<dir>; pipeline.sh builds one if not.
# A second table does the same on each lane's native copy (native.sh: the
# sections the client converts replaced by the tool's own output), to ask
# whether the server copes with native output.
# crosscheck.sh reads the committed result for its level-2 matrix:
#   XYMON_SRC=<dir> sh tools/verdicts.sh > analysis/verdicts.md
set -eu
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
verdict() { # LANE CLIENTLOG -> "| d | i | m | p | o | notes |"
	out=$(CLIENTLOG=$2 CLIENTOS=$os CLIENTCLASS=$1 sh "$ROOT/tools/pipeline.sh" 2>/dev/null || true)
	col() { printf '%s\n' "$out" | sed -nE "s/^status [^ ]+\\.$1 ([a-z]+).*/\\1/p" | head -n 1; }
	notes=$(printf '%s\n' "$out" | sed -n 's/^ *!! //p' | tr '\n' ';' | sed 's/;$//; s/;/; /g')
	echo "| $(col disk) | $(col inode) | $(col memory) | $(col procs) | $(col ports) | $notes |"
}
lanes() { for cl in "$ROOT"/clientlog/*.txt; do
	case $cl in *.raw.txt) continue;; esac
	lane=$(basename "$cl" .txt)
	os=$(awk -F'\t' 'NR == 1 { print $1 }' "$ROOT/coverage/$lane.txt" 2>/dev/null || true)
	[ -n "$os" ] && echo "$lane $os"     # no coverage file: lane unknown
done; }
echo "# server verdicts: xymond_client at $(cat "$ROOT/XYMON_SHA" 2>/dev/null || echo '?') on the committed clientlogs"
echo
echo "| lane | disk | inode | memory | procs | ports | notes |"
echo "|---|---|---|---|---|---|---|"
lanes | while read -r lane os; do
	[ "$os" = sunos ] && os=solaris      # the server's name for it
	echo "| $lane $(verdict "$lane" "$ROOT/clientlog/$lane.txt")"
done
echo
echo "## native output: the same server on each lane's native copy (tools/native.sh)"
echo
echo "| lane | disk | inode | memory | procs | ports | notes | replaced |"
echo "|---|---|---|---|---|---|---|---|"
lanes | while read -r lane os; do
	[ "$os" = sunos ] && os=solaris
	swapped=$(sh "$ROOT/tools/native.sh" "$lane" "$t/$lane.txt")
	echo "| $lane $(verdict "$lane" "$t/$lane.txt") $swapped |"
done
