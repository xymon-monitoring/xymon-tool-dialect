**Title:** Solaris: free memory from [vmstat] by its heading, in a global zone

Depends-on: #1099

The Solaris client runs vmstat twice: `vmstat 300 2` in the background, sent whole with its headings in `[vmstat]` for the graphs, and `vmstat 1 2` cut to its last row in `[memory]`, from which the handler takes free memory by position: the fifth number.

A step of #1066 (the client sends the tools' own output, the server computes the figures): the handler now takes free memory from `[vmstat]`, its `free` column found by its heading, on the last row. Free memory is a current value, not an average over the interval, so that row is as good as `[memory]`'s. A new reader, `vmstat_column()`, does it; AIX sends the same table, and #546's per-OS positional layouts of `[vmstat]` could be read the same way. **The client does not change.**

Only from a global zone, the one that sends `[swaplist]`: in a non-global zone, vmstat's free is the whole system's, and `[memory]` carries the zone's, computed by the client. Without `[vmstat]` (the first run after the client starts), or with a table it cannot read, the handler goes back to `[memory]`. The figures do not change.

**Second commit:** a global zone no longer runs `vmstat 1 2` for `[memory]`, which made every run a second longer. It sends `[memory]` only when no `vmstat` sample is waiting: on its first run, or when the last sample has not finished in time, in which case `[vmstat]` is missing from that run as well. A non-global zone sends `[memory]` as before. An upgraded global zone needs an upgraded server, as the release note says.

This branch is built on #1099, which adds the readers it uses, so its diff shows #1099's commit until #1099 lands.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before / after**: a Solaris 11.4 VM (global zone) | its clientlog, with its own `vmstat` output as `[vmstat]`, through `xymond_client` at main and patched | main reads `[memory]` (1768M used of 6144M), the patched build the last row of `[vmstat]` (1757M); each matches the figure computed by hand from its row (the two rows were captured at different moments) |
| the handler | `tests/analysis/memory-solaris-native.sh` (new): global zone, free from the last row by heading wins over `[memory]`; `[vmstat]` alone is enough; the `free` column moved; no `[swaplist]` (a non-global zone) keeps `[memory]`; no `[vmstat]` (first run), no `free` heading, or a short last row, back to `[memory]` | passes; fails on main; dropping the `[swaplist]` check, reading the first row, skipping the width check, or reading by position makes it fail |
| the client | `tests/client/memory-solaris-sections.sh` (new): the block from `[prtconf]` to `[swap]`, vmstat, prtconf, swap and prstat stubbed | global zone with a sample waiting: no `[memory]`, vmstat not run; without one: `[memory]` is vmstat's last row, vmstat run once; non-global zone: `[memory]`. Fails on the first commit's client |
| the area tests | `tests/testsuite 'analysis/*'`, the Solaris client tests, `test-suite-lint.sh`, `build/releasenotes.sh --check` | pass |

**Not checked:**
- A `[vmstat]` from `vmstat 300 2` itself: the lane runs the client once, so the VM's `vmstat 1 2` stood in; it prints the same columns, and free memory is a current value in both.
- The patched server running on Solaris itself, and a non-global zone on a real system.
- AIX, which `vmstat_column()` is meant for next.
