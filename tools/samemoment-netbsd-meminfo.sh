#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# samemoment-netbsd-meminfo.sh — verification only, run by capture.sh on the
# NetBSD lanes (commands/netbsd.list, section "memcmp"). Compares, at the same
# moment, the helper's memory figures with the native output the
# analysis/prototypes server reads: both helpers are built first (the compiler
# fills the page cache), then run back to back around vmstat -s and sysctl,
# the helper once before and once after, to bound the drift.
#   [meminfo-1096]        xymon PR #1096's helper (analysis/prototypes/netbsd-meminfo-1096.c)
#   [vmstat-s] [sysctl]   what the prototype server reads
#   [meminfo-1096-after]  the same helper again
set -eu
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
cc -o "$t/m" "$ROOT/analysis/prototypes/netbsd-meminfo-1096.c"
echo "[meminfo-1096]";       "$t/m"
echo "[vmstat-s]";           vmstat -s
echo "[sysctl]";             sysctl hw.physmem64
echo "[meminfo-1096-after]"; "$t/m"
