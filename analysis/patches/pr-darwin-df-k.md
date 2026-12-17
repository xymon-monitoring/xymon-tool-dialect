**Title:** client: macOS sends disk sizes in KB (df -P -k), not human-readable

The macOS client runs `df -P -H` (since 24691c29, 2015), which prints sizes with a unit: `103G`. The server reads each value as a number and stops at the unit, so 103 GB free is taken as 103. A disk threshold on free space (`DISK / 1000000U`) then goes red on a disk that is nowhere near full. Percentage thresholds are not affected.

The client now runs `df -P -k`, as the other Unix clients send KB. `df -P -k` heads the free column `Available`, which `darwin.c` accepts since a2f907dc; the comment there said the client already sent it, which it did not, and is corrected.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before**: a `U` threshold on macOS | the `df -P -H` table of the macOS runner (darwin 25.6.0) through `xymond_client` at main | free read as the number before the unit; a `U` level goes red on a disk with plenty free |
| **after**: the same, from a real Mac | a real Mac's `df -P -k` output through `xymond_client` at main | every row read in KB; a `1000U`/`500U` threshold colours only the short filesystem |
| **after**, on a 4.3.31 server | the same output through 4.3.31's `xymond_client` | `Avail` not found (4.3.31 asks for `Avail` only), free read as 0: an absolute threshold goes red, as it already does with `-H` on every server. Never worse, right from 4.3.32 on; the release note says to upgrade the server first |
| the client calls df with `-k`, never `-H` | `tests/client/fs-sentinel-darwin.sh`: its df stub now rejects `-H` | the four macOS client tests pass; with the client back on `-H`, `fs-sentinel-darwin.sh` fails |
| the server reads `df -P -k` in KB | `tests/server/disk-darwin-kb.sh` (new): a `df -P -k` table and two `U` thresholds | passes; with the `/` row in `-H` form it fails (`/` goes red) |
| release note | `build/releasenotes.sh --check` | passes |

**Not checked:**
- The patched client script on a real Mac: only the output of `df -P -k` (a real Mac's) and the client tests with df stubbed.
- The disk graph: `do_disk.c` reads the same columns with `str2ll()`, which stops at the unit in the same way (read, not run).

**Left open for the approver:** a site that wrote `U` levels for macOS against the truncated figures will see them mean KB after the upgrade; the release note asks to check them.
