#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# native.sh LANE OUT — write OUT, a "native" copy of clientlog/LANE.txt: every
# section the client converts is replaced by the tool's own output, so the real
# server can be asked whether it copes with native output (the levels matrix,
# level 2 on native output). Prints what it replaced.
#   [df] [inode]  <- clientlog/LANE.raw.txt: same run, every row, df's own header
#   [ports]       <- the netstat -an sample (BSD, macOS: the client greps it)
#   [ps]          <- BusyBox: its header as ps prints it (the client seds CMD in);
#                    Solaris: the ps sample, unsorted
#   [vmstat-s] [sysctl] <- NetBSD: the vmstat -s and sysctl hw.physmem64
#                    samples, and no [meminfo] (analysis/prototypes)
#   [meminfo]     <- FreeBSD/OpenBSD: the sysctl / vmstat -s sample, in place of the output
#                    of the xymon helper the client runs
#   [memory]      <- Solaris: vmstat 1 2 whole (the client keeps its last line)
# Samples are one per build, from another moment than the clientlog: that does
# not matter here, only their format is under test.
set -eu
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
lane=$1 out=$2
cl="$ROOT/clientlog/$lane.txt" raw="$ROOT/clientlog/$lane.raw.txt" cov="$ROOT/coverage/$lane.txt"
os=$(awk -F'\t' 'NR == 1 { print $1 }' "$cov")
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT

build() { awk -F'\t' -v s="$1" -v x="$2" '$2 == s && $3 == x && $4 != "absent" && $4 != "empty" { print $4 "-" $5; exit }' "$cov"; }
section() { awk -v s="[$2]" '$0 == s { f = 1; next } f && /^\[/ { exit } f' "$1"; }
cp "$cl" "$t/log"; swapped=''
swap() { # SECTION FILE WHY: replace SECTION's lines by FILE's (append it if absent)
	[ -s "$2" ] || return 0
	awk -v s="[$1]" -v f="$2" '
		$0 == s { print; while ((getline l < f) > 0) print l; skip = 1; found = 1; next }
		skip && /^\[/ { skip = 0 }
		!skip { print }
		END { if (!found) { print s; while ((getline l < f) > 0) print l } }' "$t/log" > "$t/new"
	mv "$t/new" "$t/log"; swapped="$swapped${swapped:+; }[$1] <- $3"
}
drop() { awk -v s="[$1]" '$0 == s { skip = 1; next } skip && /^\[/ { skip = 0 } !skip' "$t/log" > "$t/new"; mv "$t/new" "$t/log"; }
sample() { b=$(build "$1" "$2"); [ -n "$b" ] && [ -f "$ROOT/samples/$1/$2/$b/out.txt" ] && echo "$ROOT/samples/$1/$2/$b/out.txt" || true; }

if [ -f "$raw" ]; then
	section "$raw" disk > "$t/disk";   swap df    "$t/disk"  "raw df"
	section "$raw" inode > "$t/inode"; swap inode "$t/inode" "raw df -i"
fi
case $os in freebsd|netbsd|openbsd|darwin)
	f=$(sample ports netstat); [ -z "$f" ] || swap ports "$f" "netstat -an, whole";;
esac
case $os in freebsd) f=$(sample memstat sysctl); [ -z "$f" ] || swap meminfo "$f" "native sysctl, not the helper";;
	netbsd) f=$(sample memstat vmstat); m=$(sample physmem sysctl)   # physmem: the helper's Total
		# as analysis/prototypes proposes: no [meminfo], one section per tool
		[ -z "$f" ] || { drop meminfo; swap vmstat-s "$f" "vmstat -s"; swap sysctl "$m" "sysctl hw.physmem64"
			swapped="$swapped, not the helper's [meminfo]"; };;
	openbsd) f=$(sample memstat vmstat); [ -z "$f" ] || swap meminfo "$f" "native vmstat -s, not the helper";;
	sunos) f=$(sample procs ps);     [ -z "$f" ] || swap ps     "$f" "ps, unsorted"
	       f=$(sample memory vmstat); [ -z "$f" ] || swap memory "$f" "vmstat 1 2, whole";;
esac
if [ "$(build disk df | cut -d- -f1)" = busybox ]; then
	section "$cl" ps | awk 'NR == 1 && $NF == "CMD" { sub(/CMD[ \t]*$/, "COMMAND"); n = 1 } { print } END { exit !n }' > "$t/ps" \
		&& swap ps "$t/ps" "ps header as BusyBox prints it"
fi
cp "$t/log" "$out"
echo "${swapped:-nothing to replace}"
