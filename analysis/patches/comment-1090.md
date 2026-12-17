On the question at the end: the direction is #1066. The clientlog carries the tool's own output, and the server turns it into figures. #1096 gets the figure right, but computes it in the client helper; here is the same figure computed on the server from native output, measured against #1096.

**#1096 as it is** (NetBSD 11.1 amd64 VM, client and server from 71a0e16): the Actual/Virtual row appears (`Actual:331`, 5% of 6143M). An old client on the new server and the new client on an old server both keep their two rows as today.

**The same figure from native output.** `vmstat -s` already has every counter the helper reads: `bytes per page`, `pages free`, `cached file pages`, `cached executable pages`, and swap. Only physmem is missing (`pages managed` is a few % lower: 5929 against 6143 MB), and `sysctl hw.physmem64` gives it. A prototype reader in `xymond/client/netbsd.c` (about 40 lines, on top of #1096) takes the two outputs and applies the helper's formulas:

Same moment, on NetBSD 9.5, 10.2 and 11.1 amd64 VMs: #1096's helper, then `vmstat -s` and `sysctl hw.physmem64`, then the helper again (identical before and after on all three), both fed to the same server:

| NetBSD (amd64) | Real/Physical, helper / native | Actual/Virtual, helper / native | Total, Swap total |
|---|---|---|---|
| 9.5 | 347M / 345M | **286M / 286M** | 6143, 6142: equal |
| 10.2 | 407M / 406M | **336M / 336M** | 6143, 6143: equal |
| 11.1 | 415M / 414M | **337M / 337M** | 6143, 6143: equal |

The 1–2 MB on Real/Physical fits the helper's rounding: its `Free:` is `(pagesize / 1024) * (t_free / 1024)`, which drops up to 1023 pages (4 MB). The seven `vmstat -s` labels the reader uses are the same on the three releases.

**A transition that breaks nothing.** The client sends each tool's output in its own section, next to `[meminfo]` for a while:

```
[meminfo]      helper output, unchanged, for older servers
[vmstat-s]     vmstat -s
[sysctl]       sysctl hw.physmem64
```

An older server reads `[meminfo]` and ignores the two new sections (checked on today's main). A newer server prefers them, and goes back to `[meminfo]` if a counter is missing. The helper can go once servers have the reader. Server first, client later, the way #1075 started on the inode columns.

**What that means for #1096:** keep its formula and its test, move the computation to `netbsd.c`, and have the client send `[vmstat-s]` and `[sysctl]` next to `[meminfo]` instead of adding `Actual:` to the helper. The figures are the ones above, so nothing changes for users; the helper can be removed in a later step. The server side of the prototype below is built on #1096 and can be taken as is; the client side is four lines in `xymonclient-netbsd.sh`.

Meanwhile, a small one in the same file: `printf("Total:%d\n", (physmem / (1024 * 1024)))` passes an `int64_t` to `%d` (gcc warns). It works on amd64 and i386, but on a 32-bit big-endian port it would likely print the wrong half; the new `Actual:` line already does it right with `%lld` and a cast.

The prototype, its test and the captures: https://github.com/xymon-monitoring/xymon-tool-dialect/tree/main/analysis/prototypes (the test passes with the patch and fails without it).
