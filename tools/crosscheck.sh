#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# crosscheck.sh — join coverage (os->build) x expected (os->tokens/cols) x sample
# (build->output) and report, per (os, section, build), whether the real tool
# output still carries what the xymon parser reads. A FAIL = a latent collection
# bug or a missing mapping row, for a human to carry into xymon.
#
# FAITHFUL match semantics per section (this is the point):
#   disk, inode -> whole-token, case-insensitive, exact-length (lib/misc.c columnmatch)
#   procs       -> substring of cmdhdr in the HEADER line, case-sensitive (strstr, :1153)
#   ports       -> purely positional column indices, no header (unix_ports_report)
set -eu

ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
report="$ROOT/analysis/report.md"
TAB=$(printf '\t')

exp_row() { awk -F"$TAB" -v o="$2" '$1==o{print; exit}' "$ROOT/analysis/expected/$1.tsv"; }

# --- column family (disk, inode): every wanted column present as a whole token ---
check_cols() { # expectedfile os out
	hdr=$(head -n 1 "$3"); e=$(exp_row "$1" "$2"); [ -n "$e" ] || { echo "NO-EXP|no $1 row for $2"; return; }
	free=$(printf '%s' "$e"|cut -f2); cap=$(printf '%s' "$e"|cut -f3); mnt=$(printf '%s' "$e"|cut -f4)
	m=''
	sh "$ROOT/tools/colmatch.sh" "$hdr" "$free" || m="$m free($free)"
	sh "$ROOT/tools/colmatch.sh" "$hdr" "$cap"  || m="$m cap($cap)"
	sh "$ROOT/tools/colmatch.sh" "$hdr" "$mnt"  || m="$m mount($mnt)"
	[ -z "$m" ] && echo "PASS|free/cap/mount present" || echo "FAIL|missing:$m · header: \`$hdr\`"
}

# --- ps: cmdhdr (or altcmdhdr) is a SUBSTRING of the header line (case-sensitive) ---
check_ps() { # os out
	hdr=$(head -n 1 "$2"); e=$(exp_row ps "$1"); [ -n "$e" ] || { echo "NO-EXP|no ps row for $1"; return; }
	cmd=$(printf '%s' "$e"|cut -f2); alt=$(printf '%s' "$e"|cut -f3)
	case "$hdr" in *"$cmd"*) echo "PASS|cmd col '$cmd' found"; return;; esac
	if [ "$alt" != '-' ] && [ -n "$alt" ]; then
		case "$hdr" in *"$alt"*) echo "PASS|alt cmd col '$alt' found"; return;; esac
	fi
	echo "FAIL|no '$cmd'${alt:+/$alt} in header: \`$hdr\`"
}

# --- netstat: some line has a TCP state at statecol and addresses at local/remote ---
check_ports() { # os out
	e=$(exp_row netstat "$1"); [ -n "$e" ] || { echo "NO-EXP|no netstat row for $1"; return; }
	L=$(printf '%s' "$e"|cut -f2); R=$(printf '%s' "$e"|cut -f3); S=$(printf '%s' "$e"|cut -f4)
	# getcolumn is 0-based; awk fields are 1-based and skip leading blanks.
	if awk -v L=$((L+1)) -v R=$((R+1)) -v S=$((S+1)) '
		NF>=S && $S ~ /^(LISTEN|LISTENING|ESTABLISHED|TIME_WAIT|CLOSE_WAIT|SYN_SENT|SYN_RECV|SYN_RECEIVED|FIN_WAIT_?[12]|LAST_ACK|CLOSING|CLOSED|CLOSE|IDLE|BOUND)$/ \
		&& $L ~ /[.:]/ && $R ~ /[.:]/ { ok=1; exit } END{ exit(ok?0:1) }' "$2"; then
		echo "PASS|state at col $S, addrs at $L/$R"
	# No line carries an address (digit then '.' or ':', or '::'): the table has
	# headers only -- nothing was connected (a bare container), so the columns
	# cannot be judged. A shifted table still has address-bearing rows -> FAIL.
	elif ! grep -Eq '[0-9][.:][0-9*]|::' "$2"; then
		echo "NO-ROWS|headers only, no connection rows to check"
	else
		echo "FAIL|no connection row with a TCP state at col $S (cols shifted?)"
	fi
}

{
	echo "# cross-check: real tool output vs parser expectations"
	echo "xymon $(cat "$ROOT/XYMON_SHA" 2>/dev/null || echo '?')"
	echo "disk/inode=whole-token · procs=substring · ports=positional (each mirrors its parser)"
	echo
	echo "## stage 1 — raw tool output (capture.sh runs the command directly)"
	echo
	echo "| os | section | build | result | detail |"
	echo "|---|---|---|---|---|"
} > "$report"

cat "$ROOT"/coverage/*.txt 2>/dev/null \
| awk -F"$TAB" -v OFS="$TAB" '$2 ~ /^(disk|inode|procs|ports)$/ && $4 != "absent" {
	# an "empty" row has no build (the tool ran, printed nothing, nothing was
	# stored): key it by its lane so each such lane gets its own EMPTY row
	print $1, $2, $3, ($4 == "empty" ? "empty:" $6 : $4 "-" $5) }' | sort -u \
| while IFS="$TAB" read -r os section tool build; do
	case "$build" in empty:*)
		echo "| $os | $section | ${build#empty:} | EMPTY | \`$tool\` ran but printed nothing; no sample to check |" >> "$report"; continue;;
	esac
	out="$ROOT/samples/$section/$tool/$build/out.txt"
	if [ ! -f "$out" ]; then
		echo "| $os | $section | $build | MISSING | no sample |" >> "$report"; continue
	fi
	case "$section" in
		disk)  r=$(check_cols df    "$os" "$out") ;;
		inode) r=$(check_cols inode "$os" "$out") ;;
		procs) r=$(check_ps        "$os" "$out") ;;
		ports) r=$(check_ports     "$os" "$out") ;;
	esac
	res=${r%%|*}; det=${r#*|}
	case $res in PASS|NO-ROWS) mark=$res;; *) mark="**$res**";; esac
	echo "| $os | $section | $build | $mark | $det |" >> "$report"
done

# lane_row OS LANE -> the matrix row: Linux is split by its userland (the df
# build the lane ran), every other OS is one row.
lane_row() {
	if [ "$1" = linux ]; then
		v=$(awk -F"$TAB" '$2 == "disk" { print $4; exit }' "$ROOT/coverage/$2.txt" 2>/dev/null || true)
		[ "$v" = busybox ] && echo linux/busybox || echo linux/gnu
	else echo "$1"; fi
}

# ---- STAGE 2: the clientlog -- what the client ACTUALLY emits (clientlog.sh ran
# the real xymonclient-<os>.sh). Here a PASS means the client normalised the raw
# output to what the server parses; a FAIL is a client-side collection bug. This
# is where #1060 (BusyBox handling) becomes verifiable. ----
{ echo
  echo "## stage 2 — clientlog (the section the real client emits)"
  echo
  echo "| os | section | lane | result | detail |"
  echo "|---|---|---|---|---|"
} >> "$report"
tmp=$(mktemp); cmp="$tmp.cmp"; : > "$cmp"; facts="$tmp.facts"; : > "$facts"
cat "$ROOT"/coverage/*.txt 2>/dev/null \
| awk -F"$TAB" '{ls=$6; gsub(/[\/: ]/,"-",ls); print $1 "\t" ls}' | sort -u \
| while IFS="$TAB" read -r os lane_safe; do
	cl="$ROOT/clientlog/$lane_safe.txt"; [ -f "$cl" ] || continue
	for pair in df:disk inode:inode ports:ports ps:procs; do
		sec=${pair%:*}; datum=${pair#*:}
		awk -v s="[$sec]" '$0==s{f=1;next} f&&/^\[/{exit} f{print}' "$cl" > "$tmp"
		if [ ! -s "$tmp" ]; then
			echo "| $os | $datum | $lane_safe | EMPTY | client sent no [$sec] rows |" >> "$report"
			continue
		fi
		case "$datum" in
			disk)  r=$(check_cols df    "$os" "$tmp") ;;
			inode) r=$(check_cols inode "$os" "$tmp") ;;
			ports) r=$(check_ports     "$os" "$tmp") ;;
			procs) r=$(check_ps        "$os" "$tmp") ;;
		esac
		res=${r%%|*}; det=${r#*|}
		case $res in PASS|NO-ROWS) mark=$res;; *) mark="**$res**";; esac
		echo "| $os | $datum | $lane_safe | $mark | $det |" >> "$report"
		# stage 1 vs 2: the same lane's raw output, taken right after the client
		raw="$ROOT/clientlog/$lane_safe.raw.txt"
		case $datum in disk|inode) ;; *) continue;; esac
		[ -f "$raw" ] || continue
		awk -v s="[$datum]" '$0==s{f=1;next} f&&/^\[/{exit} f{print}' "$raw" > "$tmp.raw"
		[ -s "$tmp.raw" ] || continue
		r=$(sh "$ROOT/tools/clientcmp.sh" "$tmp.raw" "$tmp"); res=${r%%|*}; det=${r#*|}
		[ "$res" = SAME ] && mark=SAME || mark="**$res**"
		echo "| $os | $datum | $lane_safe | $mark | $det |" >> "$cmp"
		[ "$res" = SAME ] && l=✅ || l=◐
		printf '%s\t%s\t1\t%s\n' "$(lane_row "$os" "$lane_safe")" "$datum" "$l" >> "$facts"
		[ "$res" = SAME ] || printf '%s\t%s\t%s: %s\n' "$(lane_row "$os" "$lane_safe")" "$datum" "$lane_safe" "$det" >> "$tmp.gap1"
	done
done
{ echo
  echo "## stage 1 vs 2 — did the client send the tool's true output? (same lane, same run)"
  echo
  echo "| os | section | lane | result | detail |"
  echo "|---|---|---|---|---|"
  cat "$cmp"
} >> "$report"

# ---- LEVELS: per OS and metric, does the chain hold? ----
#   1 native tool: the client sends a standard tool's output as is
#   2 server normalizes: the server turns it into the metrics it needs
# Level 1 is measured for disk/inode (stage 1 vs 2 above) and read from
# analysis/level1.tsv for procs/ports/memory, each row checked against its
# evidence in the client script. Level 2 is the stage-2 parser check for
# procs/ports and the real server's verdict (analysis/verdicts.md, written by
# tools/verdicts.sh) for disk/inode/memory.
if [ -f "$ROOT/analysis/level1.tsv" ]; then
	grep -v '^#' "$ROOT/analysis/level1.tsv" | while IFS="$TAB" read -r os var metric lvl ev why change; do
		row=$os; [ "$var" = - ] || row="$os/$var"
		grep -qF -- "$ev" "$ROOT/xymon-client/xymonclient-$os.sh" 2>/dev/null || lvl='?'
		printf '%s\t%s\t1\t%s\n' "$row" "$metric" "$lvl" >> "$facts"
		case $lvl in
			'?') printf '%s\t%s\t?\tthe client changed: \`%s\` is gone\tre-read the client and update analysis/level1.tsv\n' "$row" "$metric" "$ev" >> "$tmp.hand1";;
			✅) ;;
			*) printf '%s\t%s\t%s\t%s\t%s\n' "$row" "$metric" "$lvl" "$why" "$change" >> "$tmp.hand1";;
		esac
	done
fi
vd="$ROOT/analysis/verdicts.md"
if [ -f "$vd" ]; then
	# both tables: "2" the server on the client's output, "2n" on the native copy
	awk -F'|' '/^## native/ { n = 1 }
		/^\| [a-z0-9.-]+ \|/ { for (i = 2; i <= 8; i++) gsub(/^ +| +$/, "", $i)
			if ($2 != "lane") print (n ? "2n" : "2") "\t" $2 "\t" $3 "\t" $4 "\t" $5 "\t" $6 "\t" $7 "\t" $8 }' "$vd" \
	| while IFS="$TAB" read -r tag lane dcol icol mcol pcol ocol notes; do
		os=$(awk -F"$TAB" 'NR == 1 { print $1 }' "$ROOT/coverage/$lane.txt" 2>/dev/null || true)
		[ -n "$os" ] || continue
		cl="$ROOT/clientlog/$lane.txt"
		if [ "$tag" = 2n ]; then sh "$ROOT/tools/native.sh" "$lane" "$tmp.nat" > /dev/null; cl="$tmp.nat"; fi
		for m in disk:$dcol:df inode:$icol:inode memory:$mcol:free+meminfo+memory+freemem procs:$pcol:ps ports:$ocol:ports; do
			metric=${m%%:*}; colour=${m#*:}; colour=${colour%%:*}; secs=${m##*:}
			has=0
			for sec in $(printf '%s' "$secs" | tr + ' '); do
				# data, not just a heading: a ps row under its header, a netstat row
				# carrying an address (a bare container has no sockets)
				awk -v s="[$sec]" -v m="$metric" '$0==s{f=1;next} f&&/^\[/{exit}
					f && NF && (m != "ports" || /[0-9][.:][0-9*]|::/) {n++}
					END{exit(n > (m == "procs") ? 0 : 1)}' "$cl" 2>/dev/null && has=1
			done
			sym=''
			case $colour in
				none) if [ "$has" = 1 ]; then l=❌; sym="no $metric status, though the client sent data"; else l=·; fi;;
				*) if printf '%s' "$notes" | grep -q "$metric:"; then
				     if [ "$has" = 1 ]; then l=❌; sym="$colour: $(printf '%s' "$notes" | tr ';' '\n' | grep "$metric:" | sed 's/^ *//' | tr '\n' ';' | sed 's/;$//')"
				     else l=·; fi
				   elif [ "$has" = 0 ]; then l=n/a
				   else l=✅; fi;;
			esac
			[ -z "$sym" ] || printf '%s\t%s\t%s: %s\n' "$(lane_row "$os" "$lane")" "$metric" "$lane" "$sym" >> "$tmp.gap$tag"
			printf '%s\t%s\t%s\t%s\n' "$(lane_row "$os" "$lane")" "$metric" "$tag" "$l" >> "$facts"
		done
	done
fi
{ echo
  echo "## levels — native tool (1) / server normalizes (2), per OS"
  echo
  echo "Each cell is level 1 / level 2 / level 2 on native output. The third asks the real"
  echo "server the target question: fed the tool's own output in place of the client's"
  echo "conversion (tools/native.sh), does it still get its metrics?"
  echo "1: ✅ the client sends the tool's output as is, ◐ trimmed"
  echo "(rows or header dropped, sorted), ❌ computed or rewritten on the client. 2: ✅ the"
  echo "server gets its metrics, ❌ it cannot (both from the real xymond_client, fed each clientlog)."
  echo "· not measured (no data rows: e.g. no socket in a bare container) · n/a no such data (APFS, ZFS)"
  echo "· ? the evidence in analysis/level1.tsv is gone from the client: re-read it."
  echo "Several lanes of one OS: the worst wins. Server verdicts: $(head -n 1 "$vd" 2>/dev/null | sed 's/^# server verdicts: //')"
  echo
  echo "| os | disk | inode | procs | ports | memory |"
  echo "|---|---|---|---|---|---|"
  awk -F"$TAB" '
	{ k = $1 SUBSEP $2 SUBSEP $3; if (!(k in v) || rank($4) < rank(v[k])) v[k] = $4 }
	function rank(x) { return x == "?" ? 0 : x == "❌" ? 1 : x == "◐" ? 2 : x == "✅" ? 3 : x == "n/a" ? 4 : 5 }
	function get(r, m, l) { return ((r SUBSEP m SUBSEP l) in v) ? v[r SUBSEP m SUBSEP l] : "·" }
	function cell(r, m) { return get(r, m, 1) " / " get(r, m, 2) " / " get(r, m, "2n") }
	END {
		n = split("linux/gnu:Linux (GNU) linux/busybox:Linux (BusyBox) darwin:macOS freebsd:FreeBSD netbsd:NetBSD openbsd:OpenBSD sunos:Solaris aix:AIX hp-ux:HP-UX", rows, " ")
		# names with a space were split: rejoin "Linux (GNU)" etc.
		j = 0; for (i = 1; i <= n; i++) { if (rows[i] ~ /:/) r[++j] = rows[i]; else r[j] = r[j] " " rows[i] }
		for (i = 1; i <= j; i++) { key = r[i]; sub(/:.*/, "", key); name = r[i]; sub(/^[^:]*:/, "", name)
			printf "| %s | %s | %s | %s | %s | %s |\n", name, cell(key, "disk"), cell(key, "inode"), cell(key, "procs"), cell(key, "ports"), cell(key, "memory") }
	}' "$facts"
} >> "$report"

# ---- WHAT XYMON MAIN SHOULD CHANGE, per level: every gap of the matrix with
# what the client or server does now and what it should do. Generated from the
# same facts, so it follows xymon as the clientlogs and level1.tsv do. ----
osname() { case $1 in linux/gnu) echo "Linux (GNU)";; linux/busybox) echo "Linux (BusyBox)";;
	darwin) echo macOS;; freebsd) echo FreeBSD;; netbsd) echo NetBSD;; openbsd) echo OpenBSD;;
	sunos) echo Solaris;; aix) echo AIX;; hp-ux) echo HP-UX;; *) echo "$1";; esac; }
DFCHANGE="server first: filter by filesystem type, joining [df]/[inode] with [mount] (DISK/INODE rules match mount paths only, and df -P has no type); then client: send every df row (keep df -l, which avoids hanging on remote mounts)"
{ echo
  echo "## what xymon main should change, per level"
  echo
  echo "Generated from the matrix above, against the xymon commit in XYMON_SHA."
  echo
  echo "### level 1 — the client should send the native tool's output"
  echo
  echo "(A) $DFCHANGE"
  echo
  echo "| os | metric | now | change |"
  echo "|---|---|---|---|"
  { [ -f "$tmp.gap1" ] && sort -u -t "$TAB" -k1,2 "$tmp.gap1" | while IFS="$TAB" read -r row metric det; do
	# one lane's detail, cut short: the full list is in the stage 1 vs 2 table
	[ ${#det} -le 90 ] || det="$(printf '%s' "$det" | cut -c1-90)…"
	printf '%s\t%s\t◐ client changes the rows (%s)\t(A)\n' "$row" "$metric" "$det"; done
    [ -f "$tmp.hand1" ] && cat "$tmp.hand1" | while IFS="$TAB" read -r row metric lvl why change; do
	printf '%s\t%s\t%s %s\t%s\n' "$row" "$metric" "$lvl" "$why" "$change"; done
    true; } | sort -t "$TAB" -k1,1 -k2,2 | while IFS="$TAB" read -r row metric now change; do
	echo "| $(osname "$row") | $metric | $now | $change |"; done
  echo
  echo "### level 2 — the server should get its metrics"
  echo
  echo "| os | metric | symptom |"
  echo "|---|---|---|"
  [ -f "$tmp.gap2" ] && sort -u "$tmp.gap2" | while IFS="$TAB" read -r row metric sym; do
	echo "| $(osname "$row") | $metric | ❌ $sym |"; done
  echo
  echo "### level 2 on native output — what the server must read before the client can send it"
  echo
  echo "| os | metric | symptom |"
  echo "|---|---|---|"
  [ -f "$tmp.gap2n" ] && sort -u "$tmp.gap2n" | while IFS="$TAB" read -r row metric sym; do
	echo "| $(osname "$row") | $metric | ❌ $sym |"; done
  echo
  echo "### the server's own stages — normalize once, then filter and judge"
  echo
  echo "Read in xymond/ at dc22fa9 (written by hand: re-read when XYMON_SHA moves past it)."
  echo "The intended server is (1) parse each section once into metrics, (2) apply IGNORE"
  echo "and thresholds to those metrics, (3) let the status and the graphs read the same"
  echo "metrics. Today:"
  echo
  echo "1. **No normalize stage.** unix_disk_report()/unix_inode_report() read the mount, look"
  echo "   up its rules (IGNORE included), read the values and judge, row by row in one pass;"
  echo "   the values are kept nowhere and sent nowhere (the status is the df text pasted"
  echo "   back; only --debug prints them)."
  echo "2. **Two parsers for one section.** xymond_client reads [df] by header name for the"
  echo "   status; xymond_rrd (rrd/do_disk.c) reads it again by column position for the graphs."
  echo "3. **Units are not normalized.** atol() reads \"193G\" as 193: a human-readable df"
  echo "   (FreeBSD's -H, macOS's -P -H) gives a free value without its unit, so absolute"
  echo "   thresholds (DISK /x 1024U) and the graphed used value are wrong there."
  echo "4. **A malformed row vanishes silently.** A row shorter than its header has no mount"
  echo "   column, so the row is skipped: no metric, no status line, no warning."
  echo "5. **Memory is read, not computed, on the BSDs and HP-UX:** the server takes the"
  echo "   Total:/Free: the client computed; it cannot read the native sysctl or vmstat -s."
  echo
  echo "Change: one parse per section into records (mount, type from [mount], size, used,"
  echo "free in one unit, %), checked for shape (a malformed row is reported, not skipped);"
  echo "then IGNORE and thresholds on the records; status and graphs both from them."
  true
} >> "$report"
rm -f "$tmp" "$tmp".*

cat "$report"
