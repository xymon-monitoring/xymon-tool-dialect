#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# capture.sh — run this lane's parsed-section commands and store ONE sample per
# (tool, impl, version). Portable POSIX sh: must run on AIX/HP-UX/Solaris too,
# so no bashisms, no GNU-only flags. NO xymon dependency — reads the committed
# commands/<os>.list produced by tools/read-xymon.sh.
#
# LANE identifies the environment for the coverage map. In a container,
# `uname -r` is the HOST kernel (containers share it), so pass LANE=<image>
# (e.g. LANE=alpine:3.20). It defaults to uname when unset (real machines).
#
# ONLY=<section> captures that section alone, for one that needs a run of its own.
set -eu

ROOT=${FIXTURES_ROOT:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}
OS=$(uname -s | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
OSVER=$(uname -r)
LANE=${LANE:-"$OS-$OSVER"}
lane_safe=$(printf '%s' "$LANE" | tr '/: ' '---')
LIST="$ROOT/commands/$OS.list"
[ -f "$LIST" ] || { echo "no command list for $OS ($LIST); run read-xymon.sh"; exit 2; }

cov="$ROOT/coverage/$lane_safe.txt"
mkdir -p "$ROOT/coverage"
: > "$cov"

# detect_build TOOL  ->  prints "impl<TAB>version"   (TOOL must exist on PATH)
detect_build() {
	tool=$1
	v=$("$tool" --version 2>/dev/null | head -n 1 || true)
	# first whole version-like TOKEN in the --version line (portable: tr+sed, no
	# grep -o; token-based so a 3-part version like 3.3.17 is not truncated).
	fv=$(printf '%s\n' "$v" | tr ' \t' '\n\n' | sed -n 's/^[vV]//; /^[0-9][0-9]*\.[0-9]/p' | head -n 1)
	# iproute2: its ip takes -V only, and the version is glued to the name
	# ("ip utility, iproute2-6.1.0, libbpf 1.1.0").
	case $tool in ip|ss)
		ipr=$("$tool" -V 2>/dev/null | sed -n 's/.*iproute2-\([0-9A-Za-z.]*[0-9A-Za-z]\).*/\1/p' | head -n 1)
		if [ -n "$ipr" ]; then printf 'iproute2\t%s' "$ipr"; return 0; fi;;
	esac
	case $v in
		*coreutils*)   printf 'gnu-coreutils\t%s' "${fv:-unknown}"; return 0;;
		*procps*)      printf 'procps\t%s'        "${fv:-unknown}"; return 0;;
		*psmisc*)      printf 'psmisc\t%s'        "${fv:-unknown}"; return 0;;
		*inetutils*)   printf 'inetutils\t%s'     "${fv:-unknown}"; return 0;;
		*net-tools*)   printf 'net-tools\t%s'     "${fv:-unknown}"; return 0;;
		*util-linux*)  printf 'util-linux\t%s'    "${fv:-unknown}"; return 0;;
	esac
	# BusyBox: ask the APPLET itself -- its --help header is "BusyBox vX.Y.Z ...".
	# Reliable even when no bare `busybox` is on PATH (only applet symlinks are),
	# which otherwise mis-read the shell's not-found text as a version-less busybox.
	bb=$("$tool" --help 2>&1 | sed -n 's/.*[Bb]usy[Bb]ox v\([0-9][0-9.]*\).*/\1/p' | head -n 1)
	if [ -z "$bb" ] && command -v busybox >/dev/null 2>&1; then
		bb=$(busybox 2>&1 | sed -n 's/.*[Bb]usy[Bb]ox v\([0-9][0-9.]*\).*/\1/p' | head -n 1)
	fi
	if [ -n "$bb" ]; then printf 'busybox\t%s' "$bb"; return 0; fi
	# Present but unrecognised. A base-OS Unix tool IS the OS (version = uname);
	# a Linux userland tool comes from a package, so an unknown one is 'unknown'
	# -- never the (shared, in a container) host kernel.
	case $OS in
		aix)   printf 'aix\t%s.%s' "$(uname -v)" "$(uname -r)";;
		linux) printf 'unknown\tunknown';;
		*)     printf '%s\t%s' "$OS" "$OSVER";;
	esac
}

# read section|tool|command lines (skip comments / unresolved '?')
grep -v '^[[:space:]]*#' "$LIST" | grep -v '^[[:space:]]*$' | while IFS='|' read -r section tool cmd; do
	[ "$section" = '?' ] && continue        # not yet curated
	[ -n "${ONLY:-}" ] && [ "$section" != "$ONLY" ] && continue
	[ -n "${tool:-}" ] || continue
	# a tool not installed on this lane is legitimate data (that lane cannot
	# collect this section) -- record it absent, do NOT fabricate a sample.
	if ! command -v "$tool" >/dev/null 2>&1; then
		printf '%s\t%s\t%s\tabsent\t-\t%s\n' "$OS" "$section" "$tool" "$LANE" >> "$cov"
		echo "absent   $tool (lane $LANE)"
		continue
	fi
	build=$(detect_build "$tool")
	impl=$(printf '%s' "$build" | cut -f1)
	ver=$(printf  '%s' "$build" | cut -f2)
	# key by SECTION too: one tool can serve several sections with different
	# commands (df -> disk and inode; netstat -> ports, routes, ifstat), whose
	# outputs must not collide.
	dir="$ROOT/samples/$section/$tool/$impl-$ver"

	# one sample per (section, build): skip one we already have (format is stable)
	if [ ! -f "$dir/out.txt" ]; then
		mkdir -p "$dir"
		printf '%s\n' "$cmd" > "$dir/cmd.txt"
		# shellcheck disable=SC2086
		sh -c "$cmd" > "$dir/out.txt" 2> "$dir/err.txt" || true
		# The tool ran but printed nothing: this command cannot produce that
		# section on this build (busybox netstat has no -i, ZFS has no fixed
		# inodes, ...). Keeping an empty sample would clutter the corpus AND,
		# since the capture above is skipped once out.txt exists, freeze it so a
		# later run that COULD fill it (a transient failure, a fixed command)
		# never retries. Drop it and record the fact in the coverage map.
		if [ ! -s "$dir/out.txt" ]; then
			rm -rf "$dir"
			printf '%s\t%s\t%s\tempty\t-\t%s\n' "$OS" "$section" "$tool" "$LANE" >> "$cov"
			echo "empty    $section/$tool (lane $LANE) -- no output, not stored"
			continue
		fi
		printf '{"section":"%s","tool":"%s","impl":"%s","version":"%s","lane":"%s","host_os":"%s","host_osver":"%s","captured":"%s"}\n' \
			"$section" "$tool" "$impl" "$ver" "$LANE" "$OS" "$OSVER" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$dir/meta.json"
		echo "captured $section/$tool/$impl-$ver (lane $LANE)"
	fi
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$OS" "$section" "$tool" "$impl" "$ver" "$LANE" >> "$cov"
done

echo "coverage -> $cov"
