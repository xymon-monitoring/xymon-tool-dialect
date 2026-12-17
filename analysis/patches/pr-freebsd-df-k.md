**Title:** client: FreeBSD sends disk sizes in KB (df -k), not human-readable

The FreeBSD client runs `df -H` (`emit_df disk Disk -H`, since 4.3.0 at least), which prints sizes with a unit: `193G`. The server reads each value as a number and stops at the unit, so 193 GB free is taken as 193. A disk threshold on free space (`DISK / 1000000U`) then goes red on a disk that is nowhere near full. Percentage thresholds are not affected.

The client now runs `df -k`. FreeBSD's `df -k` keeps the `Avail` heading, so no server change is needed: servers read it, 4.3.31 included.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before**: a `U` threshold on FreeBSD | the `df -H` table of a FreeBSD 15.2 VM through `xymond_client` at main | free read as the number before the unit |
| **after** | that VM's own `df -k` through `xymond_client` at main **and** at 4.3.31 | every row read as printed, in KB, on both |
| the client calls df with `-k`, never `-H` | `tests/client/fs-filter-freebsd.sh`: a new assertion on the disk report's df arguments | the FreeBSD client tests pass; with the client back on `-H`, the new assertion fails (before it, the existing tests passed with either flag) |
| the server reads `df -k` in KB | `tests/server/disk-freebsd-kb.sh` (new): a `df -k` table and two `U` thresholds | passes; with the `/` row in `-H` form it fails |
| release note | `build/releasenotes.sh --check` | passes |

**Not checked:**
- The patched client script on FreeBSD: only the output of `df -k` on the VM and the client tests with df stubbed.
- Servers older than 4.3.31.
- The disk graph: `do_disk.c` reads the same columns with `str2ll()`, which stops at the unit in the same way (read, not run).

**Left open for the approver:** a site that wrote `U` levels for FreeBSD against the truncated figures will see them mean KB after the upgrade; the release note asks to check them.
