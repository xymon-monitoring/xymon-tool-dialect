**Title:** OpenBSD: memory from vmstat -s and sysctl hw.physmem, right above 4 GiB

Depends-on: #1099

On an OpenBSD host with more than 4 GiB of memory, the memory status shows a wrong total and a negative used figure, green whatever the load. The `openbsd-meminfo` helper reads `HW_PHYSMEM` into an `unsigned int` (since 30aaa45e, 2015), so a 6 GiB host shows 2031 MB total and `-1877M` used (`-92%`); `unix_memory_report()` colours only a percentage up to 100, so it stays green.

A step of #1066 (the client sends the tools' own output, the server computes the figures), in two commits:

1. The OpenBSD handler takes memory from `vmstat -s` in `[vmstat-s]` and `sysctl hw.physmem` in `[sysctl]`, with the readers of #1099, and goes back to `[meminfo]` when a figure is missing or cannot be true.
2. The client sends those two only: `[meminfo]` and the `openbsd-meminfo` helper go, from the client script, `client/Makefile` and the tree. The server still reads `[meminfo]` from a client that has not been upgraded; an upgraded client needs an upgraded server, as the release note says. #1075 and #1076 did the same for the inode report in one release.

This branch is built on #1099, which adds the readers it uses, so its diff shows #1099's commit until #1099 lands.

**Order with #1100 (non-blocking):** this pull request and #1100 both remove lines next to each other in `client/Makefile` (their helpers' `EXTRATOOLS` and build rules); whichever lands second needs a rebase there.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before**: an OpenBSD 8.0 amd64 VM, 6 GiB | its helper output through `xymond_client` at main | `Real/Physical -1877M 2031M -92%`, green |
| **after**: the same VM | its own `vmstat -s` and `sysctl hw.physmem` (`hw.physmem=6425522176`) through the patched `xymond_client` | `Real/Physical 2354M 6127M 38%`, `Swap/Page 0M 6383M`; recomputed by hand from the same output: 2354, 6127, 6383 |
| old/new client x old/new server | the VM's real output, the four combinations | new client and new server: the figures above. Old client and new server: as today, from `[meminfo]`. New client and old server: no memory status, as the release note says |
| the handler | `tests/analysis/memory-openbsd-native.sh` (new): the native sections; no Actual row (OpenBSD's `vmstat -s` has no page-cache counter); back to `[meminfo]` without `[sysctl]`, with a counter missing, a number and its label on two lines, a value with trailing characters, more free pages than memory, more swap in use than swap, or a counter too large to multiply; a `[meminfo]`-only client read as before | passes; fails on main; removing each guard in turn makes it fail |
| the client | `tests/client/memory-openbsd-sections.sh` (new): the block from `[vmstat-s]` to `[swapctl]`, vmstat and sysctl stubbed; no `[meminfo]` nor helper anywhere in the script | `[vmstat-s]` and `[sysctl]` in order, each as its tool prints it; fails on the first commit's client, which still sends `[meminfo]` |
| the area tests | `tests/testsuite 'analysis/*'`, the OpenBSD client tests, `test-suite-lint.sh`, `build/releasenotes.sh --check` | pass |

**Not checked:**
- The patched client and server running on OpenBSD itself: the VM's real output was replayed through a Linux build, and the helper's removal from `client/Makefile` was not built on OpenBSD.
- OpenBSD on another architecture than amd64.

**Left open for the approver:** on a host above 4 GiB the memory percentage is real after the upgrade, so the memory thresholds apply where the status was always green, and such a host can turn yellow or red. The release note says so and asks to check the levels, and to upgrade the server first.
