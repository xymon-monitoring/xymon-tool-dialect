**Title:** OpenBSD: memory from vmstat -s and sysctl hw.physmem, right above 4 GiB

On an OpenBSD host with more than 4 GiB of memory, the memory status shows a wrong total and a negative used figure, green whatever the load. The `openbsd-meminfo` helper reads `HW_PHYSMEM` into an `unsigned int` (since 30aaa45e, 2015), so a 6 GiB host shows 2031 MB total and `-1877M` used (`-92%`); `unix_memory_report()` colours only a percentage up to 100, so it stays green.

A step of #1066 (the client sends the tools' own output, the server computes the figures): the client now also sends `vmstat -s` in `[vmstat-s]` and `sysctl hw.physmem` in `[sysctl]`, and the OpenBSD handler takes memory from them. It keeps sending the helper's `[meminfo]`, which older servers read, and the handler goes back to it when a figure is missing or cannot be true. Two readers, `vmstat_s_value()` and `sysctl_value()`, go in `xymond_client.c` for the other BSD handlers to reuse (NetBSD's `vmstat -s` has the same labels; FreeBSD's sysctl prints `name: value`).

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before**: an OpenBSD 8.0 amd64 VM, 6 GiB | its helper output through `xymond_client` at main | `Real/Physical -1877M 2031M -92%`, green |
| **after**: the same VM | its own `vmstat -s` and `sysctl hw.physmem` (`hw.physmem=6425522176`) through the patched `xymond_client` | `Real/Physical 2354M 6127M 38%`, `Swap/Page 0M 6383M`; recomputed by hand from the same output: 2354, 6127, 6383 |
| old/new client x old/new server | the VM's real output, the four combinations | only new client + new server changes the figures; the other three show what they show today. A client sending only some of the new sections gets the helper's figures |
| the handler | `tests/analysis/memory-openbsd-native.sh` (new): the native sections win over `[meminfo]`; no Actual row (OpenBSD's `vmstat -s` has no page-cache counter); back to `[meminfo]` without `[sysctl]`, with a counter missing, a number and its label on two lines, a value with trailing characters, more free pages than memory, more swap in use than swap, or a counter too large to multiply; a `[meminfo]`-only client unchanged | passes; fails on main; removing each guard in turn makes it fail |
| the client | `tests/client/memory-openbsd-sections.sh` (new): the block from `[meminfo]` to `[swapctl]`, with the helper, vmstat and sysctl stubbed | the three sections in order, each as its tool prints it; fails with the two new sections removed |
| the readers on formatting variation | the reviewer's harness around the two functions, under ASan and UBSan: CR/LF, blank lines, no final newline, tabs, repeated and prefix names, numbers over 64 bits | expected result on each, no sanitizer report |
| independent review | two passes by another provider's model (Codex) | its findings are fixed, except two: `strtoll()` is already required (`lib/timefunc.c`, linked into every build), and the release note stays (see below) |
| the area tests | `tests/testsuite 'analysis/*'`, the OpenBSD client tests, `test-suite-lint.sh`, `build/releasenotes.sh --check` | pass |

**Not checked:**
- The patched client and server running on OpenBSD itself: the VM's real output was replayed through a Linux build.
- A build on a system other than Linux.
- OpenBSD on another architecture than amd64.

**Left open for the approver:** on a host above 4 GiB the memory percentage is real after the upgrade, so the memory thresholds apply where the status was always green, and such a host can turn yellow or red. The release note says so and asks to check the levels. This is what most needs a look.
