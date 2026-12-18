#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# read-xymon.sh — the ONLY xymon touchpoint. Read-only, one-way. Clone main at a
# SHA and AUTHORITATIVELY regenerate the observatory's inputs from source, so
# nothing is hand-maintained and everything traces to XYMON_SHA:
#   analysis/expected/{df,inode,ps,netstat}.tsv  <- xymond/client/*.c report calls
#   commands/<os>.list  df/inode lines           <- the client scripts' real df flag
# (A wrong command captured would compare the wrong header -- see the NetBSD
# df -k vs df -P case -- so the command MUST be the one xymon actually runs.)
set -eu

REPO=${XYMON_URL:-https://github.com/xymon-monitoring/xymon.git}
REF=${1:-main}
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
# fetch, not clone --branch: REF may be a branch or an exact commit (the capture
# workflow pins the one xymon main pointed to when its run started)
git init -q "$work/xymon"
git -C "$work/xymon" fetch -q --depth 1 "$REPO" "$REF"
git -C "$work/xymon" checkout -q FETCH_HEAD
sha=$(git -C "$work/xymon" rev-parse HEAD); echo "$sha" > "$ROOT/XYMON_SHA"
echo "read xymon $REF @ $sha"
C="$work/xymon/xymond/client"; S="$work/xymon/client"
TAB=$(printf '\t')

# xymond/client/<f>.c basename -> the uname-s key capture.sh uses
oskey() { case "$1" in hpux) echo hp-ux;; solaris) echo sunos;;
	aix|freebsd|netbsd|openbsd|darwin|linux) echo "$1";; *) echo "";; esac; }

# --- expected: column family (disk, inode): freehdr capahdr mnthdr ---
gen_cols() { # reportfn outfile free,cap,mount-arg-positions (1-based, after timestr)
	{ echo "# generated from xymon $sha: $1() calls in xymond/client/*.c"
	  echo "# match = whole-token, case-insensitive, exact-length (lib/misc.c columnmatch); '|'=alternatives"
	  echo "# os${TAB}free${TAB}capacity${TAB}mount"
	} > "$2"
	for f in "$C"/*.c; do os=$(oskey "$(basename "$f" .c)"); [ -n "$os" ] || continue
		# Merge every call of the report function, resolving a header passed as
		# a variable (char *bbuse = "Capacity|Use%") from its assignment, not
		# only the first "literal" call. A handler may read two shapes from two
		# calls -- GNU df -i's "IFree"/"IUse%" and, in a variable-args branch,
		# BusyBox df -i's "Available"/"Capacity" (#1059) -- and the column then
		# lists both, joined with '|'. Comment lines naming the function carry
		# no "timestr," and are skipped.
		r=$(awk -v fn="$1" -v pos="$3" '
			{ s = $0
			  while (match(s, /\*?[A-Za-z_][A-Za-z0-9_]*[ \t]*=[ \t]*"[^"]*"/)) {
				a = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
				nm = a; sub(/[ \t]*=.*/, "", nm); sub(/^\*/, "", nm)
				vv = a; sub(/^[^"]*"/, "", vv); sub(/"$/, "", vv)
				var[nm] = vv } }
			index($0, fn "(") && index($0, "timestr,") {
				line = $0; sub(/.*timestr,[ \t]*/, "", line)
				split(pos, ix, ",")
				if (split(line, p, /[ \t]*,[ \t]*/) > ix[3]) {
					resolve(p[ix[1]], 1); resolve(p[ix[2]], 2); resolve(p[ix[3]], 3) } }
			function resolve(tok, col,   v, k, alt, i) {
				if (tok ~ /^".*"$/) { v = tok; sub(/^"/, "", v); sub(/"$/, "", v) }
				else if (tok in var) v = var[tok]
				else return
				k = split(v, alt, /\|/)
				for (i = 1; i <= k; i++)
					if (!((col SUBSEP alt[i]) in seen)) {
						seen[col SUBSEP alt[i]] = 1
						cols[col] = cols[col] (cols[col] ? "|" : "") alt[i] } }
			END { if (cols[1] != "" && cols[2] != "" && cols[3] != "")
				printf "%s\t%s\t%s", cols[1], cols[2], cols[3] }
		' "$f")
		[ -n "$r" ] && printf '%s%s%s\n' "$os" "$TAB" "$r" >> "$2"
	done
}
gen_cols unix_disk_report  "$ROOT/analysis/expected/df.tsv"    1,2,3
# unix_inode_report takes (free, used, capacity, mount) since after xymon 441ec4e; "used" is not checked
gen_cols unix_inode_report "$ROOT/analysis/expected/inode.tsv" 1,3,4

# --- expected: ps cmdhdr + altcmdhdr (alt may be NULL) ---
{ echo "# generated from xymon $sha: unix_procs_report() calls in xymond/client/*.c"
  echo "# match = substring of cmdhdr in the ps header line, case-sensitive (xymond_client.c strstr)"
  echo "# os${TAB}cmdhdr${TAB}altcmdhdr   ('-' = none)"
} > "$ROOT/analysis/expected/ps.tsv"
for f in "$C"/*.c; do os=$(oskey "$(basename "$f" .c)"); [ -n "$os" ] || continue
	# The call may span lines, and its alternative may be an expression, as on
	# Linux: (linux_hdr_has(psstr, "CMD", 1) ? NULL : "COMMAND"). Read the call up
	# to its ';'; cmdhdr is the first string after timestr, altcmdhdr the last
	# string in the call that differs from it ('-' if none).
	r=$(awk '
		index($0, "unix_procs_report(") && index($0, "timestr,") { on = 1; call = "" }
		on { call = call " " $0; if (index($0, ";")) { on = 0; done = 1 } }
		done { sub(/.*timestr,/, "", call); n = 0
			while (match(call, /"[^"]*"/)) { lit[++n] = substr(call, RSTART + 1, RLENGTH - 2); call = substr(call, RSTART + RLENGTH) }
			if (n) { alt = "-"; for (i = 2; i <= n; i++) if (lit[i] != lit[1]) alt = lit[i]; printf "%s\t%s", lit[1], alt }
			exit }' "$f")
	[ -n "$r" ] || continue
	printf '%s%s%s\n' "$os" "$TAB" "$r" >> "$ROOT/analysis/expected/ps.tsv"
done

# --- expected: ports local/remote/state column indices ---
{ echo "# generated from xymon $sha: unix_ports_report() calls in xymond/client/*.c"
  echo "# match = positional 0-based column indices, no header (unix_ports_report)"
  echo "# os${TAB}localcol${TAB}remotecol${TAB}statecol"
} > "$ROOT/analysis/expected/netstat.tsv"
for f in "$C"/*.c; do os=$(oskey "$(basename "$f" .c)"); [ -n "$os" ] || continue
	r=$(grep -h "unix_ports_report(" "$f" | sed -n 's/.*unix_ports_report([^;]*timestr, *\([0-9]*\), *\([0-9]*\), *\([0-9]*\),.*/\1'"$TAB"'\2'"$TAB"'\3/p' | head -1)
	[ -n "$r" ] && printf '%s%s%s\n' "$os" "$TAB" "$r" >> "$ROOT/analysis/expected/netstat.tsv"
done

# --- commands: the REAL df disk/inode flag per OS, from the client scripts ---
# emit_df clients expose it directly; the few bespoke ones are read from their df line.
df_flag() { # os kind(disk|inode)  -> prints the df args, or empty if unknown
	os=$1 kind=$2 f="$S/xymonclient-$os.sh"; [ -f "$f" ] || return 0
	label=$([ "$kind" = disk ] && echo Disk || echo Inode)
	if grep -q "emit_df $kind $label" "$f" 2>/dev/null; then
		# emit_df <kind> <label> [df-flag ...] [fs-type ...]: the df flags are
		# the dash tokens before the ';'; bare words after them are fs-type
		# filters passed to the exclusion helper (run_df), not df arguments.
		# The inode call carries -i explicitly on the BSD clients and omits it
		# on Darwin (whose run_df adds it), so ensure it is present exactly once.
		fl=$(grep -h "emit_df $kind $label" "$f" 2>/dev/null \
			| sed -n 's/.*emit_df '"$kind"' '"$label"' *\([^;]*\);.*/\1/p' | head -1 \
			| tr ' \t' '\n\n' | sed -n '/^-/p' | tr '\n' ' ' | sed 's/ *$//')
		# No flags on the call (Darwin): they live in run_df's own literal
		# "df -P ..." line -- take that, -i for inode, the other for disk.
		if [ -z "$fl" ]; then
			if [ "$kind" = inode ]; then fl=$(grep -oE 'df -P -i' "$f" | head -1)
			else fl=$(grep -oE 'df -P -[A-HJ-Za-z]+' "$f" | head -1); fi
			fl=${fl#df }
		fi
		if [ "$kind" = inode ]; then
			case " $fl " in
				*" -i "*) ;;
				*) fl=$([ -n "$fl" ] && echo "$fl -i" || echo "-i");;
			esac
		fi
		echo "df${fl:+ $fl}"
		return 0
	fi
	# bespoke fallbacks: derive the DISK df line from the literal command. The
	# inode command on a bespoke Unix is irregular -- /usr/ucb/df -i on Solaris,
	# df -o i elsewhere, often a compound piped through awk -- and not reliably
	# greppable, so deriving it just copied the disk line (wrong: Solaris df -k
	# reports blocks, not inodes). Leave the curated inode line for these.
	[ "$kind" = inode ] && return 0
	grep -hE "^[[:space:]]*(/[a-z/]*)?df -" "$f" 2>/dev/null | sed -n 's/^[[:space:]]*//; s/|.*//; s/`.*//; p' | head -1
}
for os in aix darwin freebsd hp-ux linux netbsd openbsd sunos; do
	list="$ROOT/commands/$os.list"; [ -f "$list" ] || continue
	d=$(df_flag "$os" disk); i=$(df_flag "$os" inode)
	# rewrite only the disk/inode lines; keep the rest of the curated list
	tmp="$list.tmp"; : > "$tmp"
	while IFS= read -r ln; do
		case $ln in
			disk\|df\|*) [ -n "$d" ] && echo "disk|df|$d" >> "$tmp" || echo "$ln" >> "$tmp";;
			inode\|df\|*) [ -n "$i" ] && echo "inode|df|$i" >> "$tmp" || echo "$ln" >> "$tmp";;
			*) echo "$ln" >> "$tmp";;
		esac
	done < "$list"
	mv "$tmp" "$list"
done

echo "regenerated analysis/expected/{df,inode,ps,netstat}.tsv and df/inode commands from xymon $sha"

# stage 2 (clientlog): copy the generated per-OS client scripts; clientlog.sh
# runs the matching one on each lane to capture what the client actually emits.
mkdir -p "$ROOT/xymon-client"
cp "$S"/xymonclient-*.sh "$ROOT/xymon-client/" 2>/dev/null || true
# and the memory helpers the BSD/HP-UX clients run as $XYMONHOME/bin/<os>-meminfo
# (a real install compiles them; clientlog.sh does the same)
cp "$S"/*-meminfo.c "$ROOT/xymon-client/" 2>/dev/null || true
echo "copied $(ls "$ROOT"/xymon-client/xymonclient-*.sh 2>/dev/null | wc -l) client scripts to xymon-client/"

# the server half, cited by analysis/level2.tsv: the OS handlers, the shared
# reports they call, and the graph readers that parse client sections again
X="$work/xymon/xymond"
mkdir -p "$ROOT/xymon-server/client" "$ROOT/xymon-server/rrd"
cp "$X/xymond_client.c" "$ROOT/xymon-server/"
for h in linux darwin freebsd netbsd openbsd solaris aix hpux; do cp "$X/client/$h.c" "$ROOT/xymon-server/client/"; done
cp "$X/rrd/do_vmstat.c" "$X/rrd/do_memory.c" "$ROOT/xymon-server/rrd/"
echo "copied the server handlers to xymon-server/"
