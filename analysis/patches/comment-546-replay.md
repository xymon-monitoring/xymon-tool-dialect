§5.1 on real hosts: `do_vmstat.c`'s positional tables, replayed on the `vmstat` output of current releases (captured on VMs, in the xymon-tool-dialect observatory: `samples/memory/vmstat/`, `samples/vmstat/vmstat/`), give these datasets:

| output | columns, printed / the table expects | what the datasets get |
|---|---|---|
| NetBSD 9.5, 10.2, 11.1 | 18 / 20: no `w` column, two disks where the table has three | `cpu_usr` gets the idle % (95-98); `cpu_sys` and `cpu_idl` are past the end, so unknown; `mem_free` gets the page faults (`flt`), `mem_avm` the free memory, `cpu_w` the active memory |
| OpenBSD 8.0 | 18 / 19: no `w` column | `cpu_usr` gets the system %, `cpu_sys` the idle %, `cpu_idl` unknown; `cpu_b` gets the sleeping processes (`s`); `mem_free` gets the page faults. `avm` and `fre` are printed with a unit (`422M`, `4860M`), so even the right column would be read as 4860 |
| Solaris 11.4 | 22 / 22 | right: Solaris always prints four disk columns, `--` where there is no disk |
| FreeBSD 15.2 | 19 / 19 | the columns line up (this VM has two disks, the number the table assumes), but `avm` and `fre` are printed in bytes: 4949305114624 and 6061064192 do not fit the `int` that `atoi()` fills (`do_vmstat.c:303`), and the other platforms store KB. The disks, `vtb0` and `cd0`, are stored as `dsk_da0` and `dsk_pa0` |
| Linux, procps 3.3.17, 4.0.2, 4.0.4 | 17 or 18 / 16 | right: the columns the table does not read (`st`, and `gu` from 4.0.4) come after the last one it does |

So on every NetBSD and OpenBSD release captured, the CPU and memory graphs that come from `vmstat` are drawn from the wrong columns, without an error, and a `DS` rule on `vmstat.rrd:cpu_idl` there has nothing to read; on FreeBSD 15.2 the memory datasets overflow. Linux and Solaris read right. That makes (d) a fix rather than a clean-up, for the BSDs.

One more thing (d) has to handle: the units of the memory columns. Finding a column by its heading is not enough for `avm` and `fre`: OpenBSD prints them with a `K`/`M`/`G` suffix, FreeBSD 15.2 in bytes, the others in KB; the reader has to bring them to one unit, in a type wide enough for bytes.
