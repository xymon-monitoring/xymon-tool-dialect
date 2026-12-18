# Patches for xymon, opened as pull requests

One OS per pull request, from bonomani/xymon, each with its tests under
`tests/` and a `releasenotes.d/` entry where an administrator sees a change.
`pr-*.md` is each description, title on its first line.

| pull request | patch | applies to |
|---|---|---|
| #1097 macOS disk in KB | `xymon-darwin-df-k.patch` | main |
| #1098 FreeBSD disk in KB | `xymon-freebsd-df-k.patch` | main |
| #1099 readers for the tools' own output | `xymon-native-readers.patch` | main |
| #1104 OpenBSD memory, native; helper removed | `xymon-openbsd-memory.patch` | #1099 |
| #1100 NetBSD memory, native, Actual; helper removed | `xymon-netbsd-memory-native.patch` | #1099 |
| #1101 FreeBSD memory total, native; helper removed | `xymon-freebsd-memory-native.patch` | #1099 |
| #1102 Solaris free memory from [vmstat]; vmstat 1 2 only without a sample | `xymon-solaris-memory-native.patch` | #1099 |
| #1103 vmstat graphs read by heading (#546 (d)) | `xymon-vmstat-by-heading.patch` | main |
| #1105 (draft, held for #1066 Q2) macOS vm_stat in [vm_stat], named after the tool | `xymon-darwin-vm-stat-section.patch` | main |
| #1106 macOS memory: say which figure cannot be read | `pr-darwin-memory-missing.md` | #1099 |

#1104, #1100, #1101 and #1102 declare `Depends-on: #1099`; each has two commits:
the server reads the native output, then the client stops sending the old
section. #1104 and #1100 remove adjacent lines of client/Makefile: whichever
lands second needs a rebase there (non-blocking, stated in both).

Not done: disk, the #1066 way (the client sends every df row, the server
filters by filesystem type with [mount]): it needs an analysis.cfg syntax
and a [mount] parser per OS, decisions for the project.

| patch | what | checked |
|---|---|---|
| `xymon-darwin-df-k.patch` | macOS client: `df -P -k` instead of `-P -H` (the server dropped the unit of "103G") | the macOS client tests (4/4; `fs-sentinel-darwin.sh` fails on `-H`); new `tests/server/disk-darwin-kb.sh` (fails on a `-H` row); real macOS `df -P -k` through main and 4.3.31. Needs a 4.3.32 server (the "Available" heading). |
| `xymon-freebsd-df-k.patch` | FreeBSD client: `df -k` instead of `-H` | the FreeBSD client tests (2/2; a new assertion fails on `-H`); new `tests/server/disk-freebsd-kb.sh`; the lane's `df -k` through main and 4.3.31 |
| `xymon-openbsd-memory-native.patch` | #1066 step: the client also sends `[vmstat-s]` and `[sysctl]` (`sysctl hw.physmem`); the server takes memory from them, falling back to `[meminfo]` when a figure is missing or impossible. Fixes the wrapped 32-bit total. Adds `vmstat_s_value()` and `sysctl_value()` to `xymond_client.c` for the other backends | new `tests/analysis/memory-openbsd-native.sh` (fails on main; each guard mutation-checked) and `tests/client/memory-openbsd-sections.sh` (fails without the new sections); the lane's real output: 2354M of 6127M (38%) instead of -1877M of 2031M. Reviewed twice by Codex (another provider), findings fixed or answered below |

Not checked: the patched client scripts on the real systems (the lanes run
xymon main's client; only the output of the commands they would run).
`comment-1090.md`: the draft comment for xymon #1090 (NetBSD, #1096).
`pr-*.md`: the description of each pull request, title on its first line.
The NetBSD prototype (`../prototypes/`) predates the shared readers: a NetBSD
pull request would use `vmstat_s_value()` and `sysctl_value()` instead.

## Review of the OpenBSD patch (Codex, another provider, 2026-12-17)

Round 1 (cold) was cut off by the provider's filter; from its log: test area
(`tests/analysis/`, per tests/README.md), a number and its label on two lines
joined, junk after a sysctl value accepted, overflow on a huge counter -- all
fixed. Round 2: client side untested, `swap pages in use > swap pages`
untested, a pointer formed past a short line in `sysctl_value()`, two comments
-- fixed. Not taken: "strtoll() is blocking" (`lib/timefunc.c` already calls
it and is linked into every build), and "no release note" (the memory
thresholds start applying on hosts above 4 GiB: an administrator should know
before upgrading).

Upstream, separately: `str2ll()` (lib/misc.c) tests `HAVE_STRTOLL`, but
build/genconfig.sh defines `HAVE_STRTOLL_H`, so it never calls `strtoll()`.

## Review of #1100-#1102 (Codex, another provider, 2026-12-17)

Cut off by the provider's filter before its report; from its log: tests pass
patched and fail on the previous commit, lint passes, real-sample and
partial-section matrices as intended, NetBSD Actual equal to the #1096 helper
at the same moment on 9.5/10.2/11.1. One bug: the NetBSD bound summed the free
and cached counts before comparing, which can overflow; fixed by checking each
count against what the previous ones leave, with a test that fails on the old
bound. Not covered by it: the sentence-by-sentence check of these three.

## Review of #1103 (Codex, another provider, 2026-12-17)

Stopped by the provider's usage limit before its report; from its log: both
tests pass on the change and fail on main, lint passes. One finding, older
than the change: do_vmstat.c's loop dropping "." and "," used strcpy() over
itself (undefined behaviour, AddressSanitizer stops on "1.5G"); now memmove(),
with a test that fails on strcpy(). Not covered: the sentence check, the
consumer survey, the formatting variations beyond that one.
