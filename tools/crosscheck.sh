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
	echo "xymon $(cat "$ROOT/XYMON_SHA" 2>/dev/null || echo '?') · $(date -u +%F)"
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
tmp=$(mktemp); cmp="$tmp.cmp"; : > "$cmp"
cat "$ROOT"/coverage/*.txt 2>/dev/null \
| awk -F"$TAB" '{ls=$6; gsub(/[\/: ]/,"-",ls); print $1 "\t" ls}' | sort -u \
| while IFS="$TAB" read -r os lane_safe; do
	cl="$ROOT/clientlog/$lane_safe.txt"; [ -f "$cl" ] || continue
	for pair in df:disk inode:inode ports:ports ps:procs; do
		sec=${pair%:*}; datum=${pair#*:}
		awk -v s="[$sec]" '$0==s{f=1;next} f&&/^\[/{exit} f{print}' "$cl" > "$tmp"
		if [ ! -s "$tmp" ]; then
			echo "| $os | $datum | $lane_safe | EMPTY | client sent no [$sec] rows |" >> "$report"; continue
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
	done
done
{ echo
  echo "## stage 1 vs 2 — did the client send the tool's true output? (same lane, same run)"
  echo
  echo "| os | section | lane | result | detail |"
  echo "|---|---|---|---|---|"
  cat "$cmp"
} >> "$report"
rm -f "$tmp" "$tmp".*

cat "$report"
