#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# clientcmp.sh RAW CLIENT -> "SAME|..." or "CHANGED|...": did the client send the
# tool's true output? RAW is one section of the tool's own output, CLIENT the same
# section as the client sent it, from the same lane and run. Compares the header
# words and the set of mount points.
# ponytail: a mount point is a row's last field starting with '/' -- a mount
# with a space, or a Solaris row wrapped after a /dev name, is misread.
set -eu
t=$(mktemp); trap 'rm -f "$t" "$t.r" "$t.c"' EXIT
hr=$(head -n 1 "$1" | tr -s ' \t' '  ' | sed 's/ *$//')
hc=$(head -n 1 "$2" | tr -s ' \t' '  ' | sed 's/ *$//')
awk '$NF ~ /^\// {print $NF}' "$1" | sort -u > "$t.r"
awk '$NF ~ /^\// {print $NF}' "$2" | sort -u > "$t.c"
dropped=$(comm -23 "$t.r" "$t.c" | tr '\n' ' ' | sed 's/ *$//')
added=$(comm -13 "$t.r" "$t.c" | tr '\n' ' ' | sed 's/ *$//')
d=''
[ "$hr" = "$hc" ] || d="$d header: tool \`$hr\` → client \`$hc\` ·"
[ -z "$dropped" ] || d="$d dropped $(wc -l < "$t.r" | tr -d ' ')→$(wc -l < "$t.c" | tr -d ' '): $dropped ·"
[ -z "$added" ] || d="$d added: $added ·"
if [ -z "$d" ]; then echo "SAME|header words and mounts as the tool printed them"
else d=${d# }; echo "CHANGED|${d% ·}"; fi
