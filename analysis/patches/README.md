# Patches for xymon, ready to open as pull requests

Each applies to xymon main at dc22fa9 (`git apply`), one OS per pull request,
each with its test under `tests/` and its `releasenotes.d/` entry. Nothing here
has been sent to the xymon repo.

| patch | what | checked |
|---|---|---|
| `xymon-darwin-df-k.patch` | macOS client: `df -P -k` instead of `-P -H` (the server dropped the unit of "103G") | the macOS client tests (4/4; `fs-sentinel-darwin.sh` fails on `-H`); new `tests/server/disk-darwin-kb.sh` (fails on a `-H` row); real macOS `df -P -k` through main and 4.3.31. Needs a 4.3.32 server (the "Available" heading). |
| `xymon-freebsd-df-k.patch` | FreeBSD client: `df -k` instead of `-H` | the FreeBSD client tests (2/2; a new assertion fails on `-H`); new `tests/server/disk-freebsd-kb.sh`; the lane's `df -k` through main and 4.3.31 |
| `xymon-openbsd-memory-native.patch` | #1066 step: the client also sends `[vmstat-s]` and `[sysctl]` (`sysctl hw.physmem`); the server takes memory from them, falling back to `[meminfo]`. Fixes the wrapped 32-bit total. Adds `vmstat_s_value()` and `sysctl_value()` to `xymond_client.c` for the other backends | new `tests/server/memory-openbsd-native.sh` (passes; fails on main and on prefix-match mutants of either reader); the lane's real output: 2354M of 6127M (38%) instead of -1877M of 2031M |

Not checked: the patched client scripts on the real systems (the lanes run
xymon main's client; only the output of the commands they would run).
`comment-1090.md`: the draft comment for xymon #1090 (NetBSD, #1096).
The NetBSD prototype (`../prototypes/`) predates the shared readers: a NetBSD
pull request would use `vmstat_s_value()` and `sysctl_value()` instead.
