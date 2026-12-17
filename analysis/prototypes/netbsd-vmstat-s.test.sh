#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# netbsd-vmstat-s.test.sh — checks the reader in netbsd-vmstat-s.patch.
#   XYMON_SRC=<xymon tree with the patch applied> sh analysis/prototypes/netbsd-vmstat-s.test.sh
# Feeds xymond_client (via tools/pipeline.sh) small NetBSD clientlogs and checks
# the memory rows. Fails on a server without the patch (native input: no status).
# Round figures, 4 KiB pages: physmem 1024 MB, managed 250000 pages (976 MB),
# free 512 MB, file 100 MB, exec 50 MB, swap 1024 MB with 102 MB in use.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
: "${XYMON_SRC:?set XYMON_SRC to a xymon tree with the patch applied}"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fail=0

vmstat_s() {   # "pages freed by daemon" first: "pages free" must not match it
	cat <<'EOF'
     4096 bytes per page
      999 pages freed by daemon
   250000 pages managed
   131072 pages free
    25600 cached file pages
    12800 cached executable pages
   262144 swap pages
EOF
	[ "${1:-}" = noswapused ] || echo "    26214 swap pages in use"
}

# case_ NAME EXPECTED-REGEX... < $t/log   ("none" = no memory status). Not on the
# right of a pipe: that is a subshell, and its fail=1 would be lost.
case_() {
	name=$1; shift
	XYMON_SRC=$XYMON_SRC CLIENTLOG="$t/log" CLIENTOS=netbsd sh "$ROOT/tools/pipeline.sh" > "$t/out" 2>&1
	for re in "$@"; do
		if [ "$re" = none ]; then grep -q 'memory none' "$t/out"; else grep -Eq "$re" "$t/out"; fi \
			&& echo "ok   $name: $re" || { echo "FAIL $name: $re"; sed -n '/memory/,+4p' "$t/out" | sed 's/^/     /'; fail=1; }
	done
}

{ echo '[meminfo]'; echo 'hw.physmem64 = 1073741824'; vmstat_s; } > "$t/log"; case_ "native + physmem" \
	'Real/Physical +512M +1024M' 'Actual/Virtual +362M +1024M' 'Swap/Page +102M +1024M'
{ echo '[meminfo]'; vmstat_s; } > "$t/log"; case_ "native, no physmem: Total = pages managed" \
	'Real/Physical +464M +976M' 'Actual/Virtual +314M +976M'
{ echo '[meminfo]'; echo 'hw.physmem64 = 1073741824'; vmstat_s noswapused; } > "$t/log"; case_ "a counter missing" none
printf '[meminfo]\nTotal:1024\nFree:512\nSwaptotal:1024\nSwapused:102\n' > "$t/log"; case_ "old helper lines, unchanged" \
	'Real/Physical +512M +1024M' 'Swap/Page +102M +1024M'
grep -q 'Actual/Virtual' "$t/out" && { echo "FAIL old helper lines: an Actual row appeared"; fail=1; }

[ $fail = 0 ] && echo PASS || { echo FAIL; exit 1; }
