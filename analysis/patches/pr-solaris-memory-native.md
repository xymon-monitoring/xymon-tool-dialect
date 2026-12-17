**Title:** Solaris: free memory from vmstat 1 2 as it prints, read by its heading

The Solaris client sends one row of `vmstat 1 2` in `[memory]`, its heading cut off by `tail -1`, and the handler takes free memory from it by position: the fifth number.

A step of #1066 (the client sends the tools' own output, the server computes the figures): a global zone now also sends `vmstat 1 2` whole in `[vmstat-1-2]`, from the same single run, and the handler takes free memory from its `free` column, found by its heading, on the last row. A new reader, `vmstat_column()`, does it; AIX sends the same table. `[memory]` is unchanged, for older servers, and the handler goes back to it when the table has no `free` heading or its last row does not match the heading. A non-global zone sends `[memory]` only: its free column is computed there for the zone, and vmstat's own would be the whole system's. The figures do not change, so there is no release note.

**Builds on #1099**, which adds the readers `vmstat_column()` sits next to; its first commit is #1099's.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before / after**: a Solaris 11.4 VM (global zone) | its clientlog with its own `vmstat 1 2` added, through `xymond_client` at main and patched | main reads `[memory]`, the patched build the last row of `[vmstat-1-2]`; each matches the figure computed by hand from its row (the two were captured at different moments) |
| the handler | `tests/analysis/memory-solaris-native.sh` (new): free from the last row, by heading, wins over `[memory]`; `[vmstat-1-2]` alone is enough; the `free` column moved; back to `[memory]` without a `free` heading or with a short last row; a `[memory]`-only client unchanged | passes; fails on main; reading the first row, skipping the width check, or reading by position makes it fail |
| the client | `tests/client/memory-solaris-sections.sh` (new): the block from `[memory]` to `[swap]`, vmstat, prtconf, swap and prstat stubbed | global zone: `[memory]` as before and `[vmstat-1-2]` whole, vmstat run once; non-global zone: no `[vmstat-1-2]` |
| the area tests | `tests/testsuite 'analysis/*'`, `'client/*'`, `test-suite-lint.sh` | pass |

**Not checked:**
- The patched client and server running on Solaris itself: the VM's output was replayed through a Linux build.
- A non-global zone on a real system (no zone was available); only the stubbed block.
- AIX, which `vmstat_column()` is meant for next.
