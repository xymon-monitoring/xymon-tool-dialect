#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# pipeline.sh [REF] — the FULL chain, all four hops, with the REAL server:
#   tool (in client) -> clientlog -> xymond_client NORMALIZE -> xymond_client FILTER/analyse
# Builds xymon's client (xymond_client) from source at REF (default the pinned
# XYMON_SHA; set XYMON_URL for a fork/branch), runs xymonclient-<os>.sh through it
# in --local mode, and prints the SERVER's verdict: `status host.disk <color>`
# plus the per-filesystem analysis. This is hops 3-4 for real, not the static
# header proxy the cross-check uses. Needs a C toolchain, git and nc.
#
# Reuse a prebuilt tree with XYMON_SRC=<dir> to skip the clone+build.
set -eu
ROOT=${FIXTURES_ROOT:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}
OS=$(uname -s | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
REF=${1:-$(cat "$ROOT/XYMON_SHA" 2>/dev/null || echo main)}
REPO=${XYMON_URL:-https://github.com/xymon-monitoring/xymon.git}
command -v nc >/dev/null || { echo "nc required"; exit 2; }

if [ -n "${XYMON_SRC:-}" ]; then
	src=$XYMON_SRC
else
	work=$(mktemp -d); src="$work/xymon"
	git clone --depth 1 --branch "$REF" "$REPO" "$src" >/dev/null 2>&1 \
		|| git clone "$REPO" "$src" >/dev/null 2>&1 && git -C "$src" checkout -q "$REF" 2>/dev/null || true
fi

# build the client non-interactively (the recipe from .github/workflows/build.yml)
if [ ! -x "$src/client/xymond_client" ]; then
	( cd "$src"; rm -f Makefile include/config.h
	  CONFTYPE=client ENABLESSL=y ENABLELDAP=n ENABLESNMP=n USEXYMONPING=n \
	  XYMONUSER=$(id -un) XYMONTOPDIR="$src/_i" XYMONVAR="$src/_v" XYMONHOSTURL=/x \
	  CGIDIR="$src/_c" XYMONCGIURL=/c SECURECGIDIR="$src/_s" SECUREXYMONCGIURL=/s \
	  HTTPDGID=$(id -gn) XYMONLOGDIR="$src/_l" XYMONRUNDIR="$src/_r" \
	  XYMONHOSTNAME=localhost XYMONHOSTIP=127.0.0.1 MANROOT="$src/_m" \
	  ./configure --client >/dev/null 2>&1
	  make -j"$(nproc 2>/dev/null || echo 2)" >/dev/null 2>&1 ) || { echo "build failed"; exit 3; }
fi
XC="$src/client/xymond_client"
[ -x "$XC" ] || { echo "no xymond_client after build"; exit 3; }

# minimal XYMONHOME
xh="$src/_xh"; mkdir -p "$xh/etc"; echo "XYMONHOME=$xh" > "$xh/etc/xymonserver.cfg"
# A REALISTIC default analysis (not an empty one): the exact pseudo-fs IGNOREs
# that xymon ships in analysis.cfg's CLASS=linux block, so the lab filters what
# a real deployment filters -- and NO more. Notably /dev is ignored but /dev/shm
# is not (a full shm is a real signal), and /proc/* is not listed (the client
# drops it as nodev before the server; a container's tmpfs /proc/acpi reads 0%
# and stays green under the '*' threshold anyway). First match wins, so the
# IGNOREs precede the '*' catch-all.
cfg="$xh/etc/localclient.cfg"
cat > "$cfg" <<'ACFG'
DEFAULT
	UP      1h
	LOAD    5.0 10.0
	DISK	/dev IGNORE
	DISK	/lib/init/rw IGNORE
	DISK	/sys/fs/cgroup IGNORE
	DISK	/run IGNORE
	DISK	/run/lock IGNORE
	DISK	%^/run/user/\d+$ IGNORE
	INODE	/dev IGNORE
	INODE	/lib/init/rw IGNORE
	INODE	/sys/fs/cgroup IGNORE
	INODE	/run IGNORE
	INODE	/run/lock IGNORE
	INODE	%^/run/user/\d+$ IGNORE
	DISK    * 90 95
	INODE   * 90 95
	MEMPHYS 100 101
	MEMSWAP 50 80
	MEMACT  90 97
	PROC    %. 1 -1 red TEXT=any-process
	PORT    LOCAL=%[.:] REMOTE=%[.:*] STATE=%^[A-Z_0-9]+$ MIN=1 COLOR=red TEXT=any-socket
ACFG

# The server (xymond_client) built above digests a clientlog from ANY client.
# CLIENTLOG=<file> feeds a captured one (e.g. a BusyBox lane's) with its CLIENTOS/
# CLIENTCLASS; otherwise run this host's own client. The server is glibc-built
# once; the client platform (even musl/BusyBox) is irrelevant to hops 3-4.
cos=${CLIENTOS:-$OS}; cclass=${CLIENTCLASS:-obs}
if [ -n "${CLIENTLOG:-}" ]; then
	sections() { cat "$CLIENTLOG"; }
else
	sections() { sh "$src/client/xymonclient-$OS.sh" 2>/dev/null; }
fi

# capture whatever the client sends upstream (the server-bound status)
port=$(( 20000 + ($$ % 20000) )); cap="$src/_cap"
( nc -l -w 4 127.0.0.1 "$port" > "$cap" 2>/dev/null & ) 2>/dev/null; sleep 0.5

sections > "$src/_in"   # kept: the metric check below reads the rows the server got
{ echo "@@client#1|1|127.0.0.1|obs.$cos|$cos"
  echo "client obs.$cos $cclass"
  cat "$src/_in"
  echo "[clientversion]"; echo "obs-pipeline"
  echo "@@"
} | XYMONHOME="$xh" XYMSRV=127.0.0.1 XYMONDPORTNUMBER="$port" XYMONDPORT="$port" \
    "$XC" --local --debug --config="$cfg" > "$src/_dbg" 2>&1   # --debug: the metrics it extracts
sleep 4

echo "# full chain (hops 3-4): server verdict from xymond_client at $REF"
# The status header line for disk/inode/memory/procs/ports, plus the lines that
# say WHY: the &red/&yellow reasons for disk/inode, every row for memory (its
# numbers are the point), every rule line for procs/ports -- the PROC/PORT rules
# above hold on any live host, so a non-green one means the server could not
# read the section (an "!! procs:"/"!! ports:" note). A section with no status at all is said so: xymond_client skips
# a memory report it cannot compute (total or used unknown) without a word.
# A status can start mid-line: a message the server sends just before it may
# not end in a newline (raw [ifstat] data does), so cut the line there.
awk '
  match($0, /status [^ ]+\.(disk|inode|memory|procs|ports) /) {
	$0 = substr($0, RSTART)
	line = $0; sub(/ (Wed|Mon|Tue|Thu|Fri|Sat|Sun) .* - /, " - ", line); print line
	blk = $2; sub(/.*\./, "", blk); seen[blk] = 1; next }
  /^status /                                   { blk = "" }
  (blk == "disk" || blk == "inode") && /^&(red|yellow)/ { print "    " $0 }
  (blk == "procs" || blk == "ports") && /^&/ {
	print "    " $0
	if ($0 !~ /^&green/) { t = $0; sub(/^&[a-z]+ /, "", t); print "    !! " blk ": " t } }
  blk == "memory" && /^&/ {
	print "    " $0
	if ($0 ~ /Real\/Physical/) phys = 1
	pct = $NF; sub(/%$/, "", pct)
	if (pct !~ /^[0-9]+$/ || pct + 0 > 100) print "    !! memory: percentage out of range: " $NF
	used = $(NF-2); total = $(NF-1); sub(/M$/, "", used); sub(/M$/, "", total)
	if (used + 0 < 0 || ($0 ~ /Real\/Physical/ && total + 0 <= 0)) print "    !! memory: impossible values: used " $(NF-2) " of " $(NF-1) }
  END {
	n = split("disk inode memory procs ports", want, " ")
	for (i = 1; i <= n; i++) if (!(want[i] in seen)) print "status -." want[i] " none - no status produced"
	if (("memory" in seen) && !phys) print "    !! memory: no Real/Physical row" }
' "$cap" 2>/dev/null

# Level 2, metric by metric: the disk/inode values xymond_client extracted --
# its --debug lines "Disk check: FS='/w' level 40%/90848712U" -- against the
# client's own row for that mount: the % must be one of the row's % fields, the
# free value one of its numbers ("-" counts as 0). Header-free on purpose: it
# checks what the server read, not a copy of the server's column logic.
awk -v q="'" '
  FNR == NR {
	kind = ($0 ~ /Disk check: FS=/) ? "disk" : ($0 ~ /Inode check: FS=/) ? "inode" : ""
	if (kind == "" || index($0, " level ") == 0) next
	r = substr($0, index($0, "FS=") + 4); fs = substr(r, 1, index(r, q) - 1)
	v = substr(r, index(r, " level ") + 7); split(v, b, /[%\/U ]+/)
	srv[kind SUBSEP fs] = b[1] SUBSEP b[2]; next }
  /^\[/ { sec = ($0 == "[df]") ? "disk" : ($0 == "[inode]") ? "inode" : ""; hdr = 1; next }
  sec != "" {
	if (hdr) { hdr = 0; next }
	mnt = $NF; if (mnt !~ /^\//) next
	rows[sec]++; k = sec SUBSEP mnt
	if (!(k in srv)) { print "    !! " sec ": the server read no metrics for " mnt; bad[sec]++; next }
	split(srv[k], a, SUBSEP); okp = 0; okf = 0
	for (i = 1; i < NF; i++) {
		f = $i
		if (f ~ /%$/) { g = f; sub(/%$/, "", g); if (g + 0 == a[1] + 0) okp = 1 }
		if (f == "-") { if (a[1] + 0 == 0) okp = 1; if (a[2] + 0 == 0) okf = 1 }
		if (f ~ /^[0-9]+$/ && f + 0 == a[2] + 0) okf = 1 }
	if (okp && !okf) for (i = 1; i < NF; i++)        # "193G" read as 193: unit dropped
		if ($i ~ /^[0-9.]+[KMGTPkmgtpBb]i?$/ && $i + 0 == a[2] + 0) { unit = $i; break }
	if (okp && !okf && unit != "") { print "    !! " sec ": " mnt " free read as " a[2] " from \"" unit "\": human-readable df, the unit is dropped"; bad[sec]++; unit = ""; next }
	if (!okp || !okf) { print "    !! " sec ": " mnt " read as " a[1] "% used, " a[2] " free -- not what its row says: " $0; bad[sec]++ } }
  END { for (s in rows) print "    metrics " s ": " rows[s] - bad[s] "/" rows[s] " rows read as the tool printed them" }
' "$src/_dbg" "$src/_in" 2>/dev/null
