# Patches for xymon, ready to open as pull requests

Each applies to xymon main at dc22fa9 (`git apply`), one OS per pull request,
each with its test under `tests/` and its `releasenotes.d/` entry. Nothing here
has been sent to the xymon repo.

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
