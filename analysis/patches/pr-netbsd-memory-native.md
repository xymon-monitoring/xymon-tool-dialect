**Title:** NetBSD: memory from vmstat -s and sysctl hw.physmem64, with Actual

Depends-on: #1099

NetBSD fills free memory with the page cache, so its Real/Physical row sits near 100% on a host that has run for a while, and the memory status has no Actual/Virtual row to say what is really in use (#1090).

A step of #1066 (the client sends the tools' own output, the server computes the figures): the client now also sends `vmstat -s` in `[vmstat-s]` and `sysctl hw.physmem64` in `[sysctl]`, and the NetBSD handler takes memory from them: Total from `hw.physmem64`, Real/Physical from the free pages, Actual/Virtual from the free, cached file and cached executable pages (the formula of #1096), Swap/Page from `vmstat -s`. The handler goes back to `[meminfo]`, what a client sent before, when a figure is missing or cannot be true.

**Second commit:** the client sends `[vmstat-s]` and `[sysctl]` only: `[meminfo]` and the `netbsd-meminfo` helper go, from the client script, `client/Makefile` and the tree; #1096's change to the helper is then not needed. The server still reads `[meminfo]` from a client that has not been upgraded; an upgraded client needs an upgraded server, as the release note says. #1075 and #1076 did the same for the inode report in one release.

This branch is built on #1099, which adds the readers it uses, so its diff shows #1099's commit until #1099 lands.

**Order with #1104 (non-blocking):** this pull request and #1104 both remove lines next to each other in `client/Makefile` (their helpers' `EXTRATOOLS` and build rules); whichever lands second needs a rebase there.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before**: NetBSD 9.5, 10.2, 11.1 amd64 VMs | their clientlogs through `xymond_client` at main | Real/Physical and Swap/Page only |
| **after**, against #1096's helper at the same moment | on each VM, #1096's helper, then `vmstat -s` and `sysctl hw.physmem64`, then the helper again (identical before and after); the native output through the patched `xymond_client` | Actual/Virtual **286M / 336M / 337M**, equal to the helper's `Actual:` on each; Total and swap total equal; Real/Physical 1-2 MB under the helper's, whose `Free:` drops up to 1023 pages |
| the `vmstat -s` labels | the three releases' output | the seven labels read are present, spelled the same, on all three |
| the handler | `tests/analysis/memory-netbsd-native.sh` (new): the three rows from the native sections; they win over `[meminfo]`; prefix decoys (`pages freed by daemon`, `hw.physmem64x`); back to `[meminfo]` without `[sysctl]`, with a counter missing, with more free and cached pages than memory (also when their sum does not fit in 64 bits), with more swap in use than swap; a `[meminfo]`-only client unchanged, without an Actual row | passes; fails on main; removing the file pages from Actual, or either bound, or reading `hw.physmem`, makes it fail |
| the client | `tests/client/memory-netbsd-sections.sh` (new): the block from `[vmstat-s]` to `[swapctl]`, vmstat and sysctl stubbed; no `[meminfo]` nor helper anywhere in the script | `[vmstat-s]` and `[sysctl]` in order, each as its tool prints it; fails on the first commit's client, which still sends `[meminfo]` |
| the area tests | `tests/testsuite 'analysis/*'`, `'client/*netbsd*'`, `test-suite-lint.sh`, `build/releasenotes.sh --check` | pass |

**Not checked:**
- The patched client and server running on NetBSD itself: the VMs' output was replayed through a Linux build.
- A build on a system other than Linux; NetBSD on another architecture than amd64.
- A host under memory pressure, or with ZFS (the ARC is not subtracted, as in #1096).

**Left open for the approver:** with the new row, the `MEMACT` levels (90/97 by default) apply to NetBSD hosts, so one that is short of memory can change colour after the upgrade; and an upgraded client needs an upgraded server. The release note says both.
