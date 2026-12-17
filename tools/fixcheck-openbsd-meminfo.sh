#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# fixcheck-openbsd-meminfo.sh — verification only, run by capture.sh on the
# OpenBSD lane (commands/openbsd.list, section "memory-fix"). Builds xymon's
# own openbsd-meminfo.c from the synced client (xymon-client/) with the fix
# NetBSD's helper got in 2008 (f2aa7ebf): read HW_PHYSMEM64 into an int64_t
# instead of HW_PHYSMEM into an unsigned int, which wraps above 4 GiB. Prints
# the patched helper's output, to be fed to the server as [meminfo].
set -eu
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
sed -e 's/{ CTL_HW, HW_PHYSMEM }/{ CTL_HW, HW_PHYSMEM64 }/' \
    -e 's/unsigned int physmem;/int64_t physmem;/' \
    "$ROOT/xymon-client/openbsd-meminfo.c" > "$t/m.c"
# the patch must have applied: no silent check of the unpatched helper
grep -q 'HW_PHYSMEM64' "$t/m.c" && grep -q 'int64_t physmem;' "$t/m.c" \
	|| { echo "fixcheck: patch did not apply to openbsd-meminfo.c" >&2; exit 1; }
cc -o "$t/m" "$t/m.c"
"$t/m"
