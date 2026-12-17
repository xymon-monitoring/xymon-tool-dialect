**Title:** vmstat graphs: read the columns by their heading, not their position

`do_vmstat.c` takes each `vmstat.rrd` dataset from a fixed column, one table per platform (#546). Current NetBSD and OpenBSD print no `w` column and fewer disk columns than their tables expect, so every column after them shifted: `cpu_usr` got the idle percentage, `cpu_idl` nothing, `mem_free` the page faults. FreeBSD 15 prints memory in bytes, which overflowed the `int` it was read into; OpenBSD prints it with a unit (`4860M`).

The client already sends vmstat's whole output, headings included; `xymond_client` kept only the last row. It now forwards the heading line too, after the row, where an older `xymond_rrd` does not read. `do_vmstat.c` takes each dataset from the column of its name, memory converted to KB, on the platforms whose output this was checked against: Linux, FreeBSD, NetBSD, OpenBSD, Solaris. The dataset names, so the RRD files and the graphs, do not change. Without a heading (an older `xymond_client`), with a heading of another width, or on the other platforms (AIX, HP-UX, ...), it keeps the fixed columns. No client change.

This is (d) of #546, as rewritten there to follow #1066. Refs #546.

### Pre-review

| what was checked | how | result |
|---|---|---|
| **before**: what `vmstat.rrd` gets | real `vmstat` output from VMs through main's `do_vmstat.c` (a harness that builds it alone and prints the update) | NetBSD 9.5/10.2/11.1: `cpu_usr` = the idle %, `cpu_sys`/`cpu_idl` unknown, `mem_free` = page faults. OpenBSD 8.0: `cpu_sys` = the idle %, `cpu_idl` unknown, memory read as `4860` from `4860M`. FreeBSD 15.2: memory overflowed |
| **after**, same output | the same harness on this tree | NetBSD 11.1: user 1, system 2, idle 98, free 5901624 KB; OpenBSD: user 6, system 30, idle 64, free 4976640 KB; FreeBSD: free 5919008 KB (bytes / 1024) |
| no change where it was right | Solaris 11.4 and Linux procps 3.3.17, 4.0.2, 4.0.4, every dataset, with and without the heading | identical |
| an older `xymond_rrd` with the new message | main's `do_vmstat.c` in the same harness, the message with and without the heading line | identical, on NetBSD, Linux, Solaris, FreeBSD |
| the reading side | `tests/rrd/vmstat-by-heading.sh` (new), on the real rows above | passes; never reading by heading, dropping the width check, ignoring units, keeping FreeBSD's bytes, taking the first `sy` for system CPU, ignoring the disk index, or reading AIX by heading each make it fail |
| the sending side | `tests/analysis/vmstat-heading-forwarded.sh` (new): the data message is the OS, the last row, then the heading, for a Linux and an AIX output (group line, row of dashes, then the names) | passes; fails on main, and with the heading before the row |
| a value with a fraction and a unit (`1.5G`) | the harness under AddressSanitizer | the old loop that drops `.` and `,` copied a string over itself with `strcpy()` and was stopped there; it uses `memmove()` now, and the value is read as 1572864 KB. With `strcpy()` back, the test fails |
| build | `do_rrd.c`, which includes `do_vmstat.c`, compiled with `-Wall` | no new warning |
| the area tests | `tests/testsuite 'analysis/*'`, `test-suite-lint.sh`, `build/releasenotes.sh --check` | pass |

**Not checked:**
- A full server build and a real `xymond_rrd` writing `vmstat.rrd`: the reading side was run through the harness, which stubs the RRD writing.
- `vmstat 300 2` from a client's second run: the VMs' `vmstat 1 2` (or plain `vmstat`) stood in; the columns are the same.
- FreeBSD releases that print memory in KB: FreeBSD 15.2 printed bytes in the capture, whose output was not a terminal; a release printing KB would be divided by 1024 by mistake.
- AIX, HP-UX and the other platforms keep their tables; their output was not captured.

**Left open for the approver:** on NetBSD, OpenBSD and FreeBSD hosts the graphs change at the upgrade, and their history before it stays wrong; a `DS` rule on `vmstat.rrd` for them starts to see the real figures. The release note says so.
