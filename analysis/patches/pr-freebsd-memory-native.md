**Title:** FreeBSD: the memory total from sysctl hw.physmem

Depends-on: #1099

The FreeBSD handler already takes free memory from `[vmtotal]` (`sysctl vm.vmtotal`) and swap from `[swapinfo]` (`swapinfo -k`), both as their tools print them; only the total still came from the `freebsd-meminfo` helper's `Total:` line.

A step of #1066 (the client sends the tools' own output, the server computes the figures): the client now also sends `sysctl hw.physmem` in `[sysctl]`, and the handler takes the total from it. With it, nothing is read from the helper any more; the client keeps sending `[meminfo]` for older servers, and the handler goes back to its `Total:` when `[sysctl]` is missing or not a whole number. The figures do not change, so there is no release note.

This branch is built on #1099, which adds the readers it uses, so its diff shows #1099's commit until #1099 lands.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before / after**: a FreeBSD 15.2 amd64 VM | its clientlog, with and without its own `sysctl hw.physmem` (`hw.physmem: 6395994112`), through `xymond_client` at main and patched | the same on both: `Real/Physical 387M 6099M`, `Swap/Page 0M 1024M`; `hw.physmem` is 6099 MB, the helper's `Total:` |
| the handler | `tests/analysis/memory-freebsd-native.sh` (new): the total from `[sysctl]` wins over the helper's; a prefix decoy (`hw.physmemx`); back to the helper's total without `[sysctl]`, or with `1073741824x` or `1073741824 bytes` | passes; fails on main; ignoring `[sysctl]` makes it fail |
| the client | `tests/client/memory-freebsd-sections.sh` (new): the block from `[meminfo]` to `[swapinfo]`, the helper and sysctl stubbed | `[meminfo]`, then `[sysctl]` as sysctl prints it |
| the area tests | `tests/testsuite 'analysis/*'`, `'client/*freebsd*'`, `test-suite-lint.sh` | pass |

**Not checked:**
- The patched client and server running on FreeBSD itself: the VM's output was replayed through a Linux build.
- A 32-bit FreeBSD.

**Left open for the approver:** the helper is no longer read when `[sysctl]` and `[vmtotal]` are there; removing it from the client is a later step, once servers have this.
