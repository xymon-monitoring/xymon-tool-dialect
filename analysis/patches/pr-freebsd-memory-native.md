**Title:** FreeBSD: the memory total from sysctl hw.physmem

Depends-on: #1099

The FreeBSD handler already takes free memory from `[vmtotal]` (`sysctl vm.vmtotal`) and swap from `[swapinfo]` (`swapinfo -k`), both as their tools print them; only the total still came from the `freebsd-meminfo` helper's `Total:` line.

A step of #1066 (the client sends the tools' own output, the server computes the figures): the client now also sends `sysctl hw.physmem` in `[sysctl]`, and the handler takes the total from it. With it, nothing is read from the helper any more; the handler goes back to `[meminfo]`'s `Total:`, what a client sent before, when `[sysctl]` is missing or not a whole number. The figures do not change.

**Second commit:** the client no longer sends `[meminfo]` nor runs the `freebsd-meminfo` helper; both go, from the client script, `client/Makefile` and the tree. `[meminfo]`'s `Free:` was also where free memory came from when `[vmtotal]` was missing; without it, a total and swap alone were enough to send a status showing nothing used, so the handler now sends one only with both the total and free memory. The server still reads `[meminfo]` from a client that has not been upgraded; an upgraded client needs an upgraded server, as the release note says.

This branch is built on #1099, which adds the readers it uses, so its diff shows #1099's commit until #1099 lands.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before / after**: a FreeBSD 15.2 amd64 VM | its clientlog, with and without its own `sysctl hw.physmem` (`hw.physmem: 6395994112`), through `xymond_client` at main and patched | the same on both: `Real/Physical 387M 6099M`, `Swap/Page 0M 1024M`; `hw.physmem` is 6099 MB, the helper's `Total:` |
| the handler | `tests/analysis/memory-freebsd-native.sh` (new): the total from `[sysctl]` wins over the helper's; a prefix decoy (`hw.physmemx`); back to the helper's total without `[sysctl]`, or with `1073741824x` or `1073741824 bytes` | passes; fails on main; ignoring `[sysctl]` makes it fail |
| the client | `tests/client/memory-freebsd-sections.sh` (new): the `[sysctl]` block, sysctl stubbed; no `[meminfo]` nor helper anywhere in the script | `[sysctl]` as sysctl prints it; fails on the first commit's client, which still sends `[meminfo]` |
| without `[meminfo]` | the real FreeBSD 15.2 clientlog with `[meminfo]` taken out, and a message with `[sysctl]` and `[swapinfo]` only | `Real/Physical 382M 6099M`, `Swap/Page 0M 1024M`; without `[vmtotal]`, no memory status rather than 0 used, and the test fails with that check removed |
| the area tests | `tests/testsuite 'analysis/*'`, `'client/*freebsd*'`, `test-suite-lint.sh` | pass |

**Not checked:**
- The patched client and server running on FreeBSD itself: the VM's output was replayed through a Linux build.
- A 32-bit FreeBSD.

**Left open for the approver:** an upgraded client needs an upgraded server; the release note says so.
