Xymon collects disk-I/O data on ten of its twelve clients, plots it on three, and
stores per-device detail on none. This issue records what is collected, what is
thrown away, why the `vmstat` wire format is the structural cause, and how far
that cause reaches — all the way up to the OS identifiers and the shipped
`client-local.cfg`.

Everything below is verified against the tree at `13528c53f` unless marked otherwise.

---

## 1. What exists today

`iostat` is not a portable answer. On **FreeBSD and Solaris it is in the base
system**; on **Linux it comes from the `sysstat` package** and is not installed by
default — verified on this machine, where `command -v iostat` finds nothing while
`/proc/diskstats` is present with 28 entries. The Xymon client is a shell script
that must run without installing anything, which is almost certainly why only the
Solaris client ever used `iostat`.

But Linux does have an always-present source: `/proc/diskstats` is exactly what
`iostat` reads. And FreeBSD has `iostat` in base and does not use it. **In both
cases the blocker is the client script, not the platform.**

| client | sends `[vmstat]` | sends `[iostatdisk]` |
|---|---|---|
| linux, freebsd, netbsd, openbsd, aix, hp-ux, osf1, sco_sv, unixware | yes | no |
| **sunos** | yes | **yes** |
| darwin, irix | **no** | no |

IRIX is explicit about why — `client/xymonclient-irix.sh:54`:

> `# vmstat and iostat do not exist on irix. SAR is your only option at this time.`

---

## 2. Finding A — the BSD block-I/O graph has never had data

The `vmstat` RRD dataset names are hard-coded per OS in
`xymond/rrd/do_vmstat.c`. The disk columns are named differently on every family:

| layout | disk datasets | file |
|---|---|---|
| linux / rhel3 / linux22 | `dsk_bi`, `dsk_bo` | `do_vmstat.c:225`, `:251`, `:274` |
| freebsd | `dsk_da0`, `dsk_pa0` | `do_vmstat.c:131` |
| netbsd | `dsk_f0`, `dsk_m0`, `dsk_w0` | `do_vmstat.c:156` |
| openbsd | `dsk_wd0`, `dsk_cd0` | `do_vmstat.c:180` |
| solaris, aix, aix_power5, hpux, osf, irix, sco_sv | **none** | — |

The only graph that plots any of them is `[vmstat5] Block I/O`
(`xymond/etcfiles/graphs.cfg.DIST:471`), and it names exactly two datasets:

```
DEF:bi=vmstat.rrd:dsk_bi:AVERAGE
DEF:bo=vmstat.rrd:dsk_bo:AVERAGE
```

`grep -n 'dsk_' graphs.cfg.DIST` returns those two lines and nothing else.

So on **FreeBSD, NetBSD and OpenBSD**, disk throughput is collected every five
minutes, stored in the RRD under `dsk_da0` / `dsk_wd0` / `dsk_f0`, and **never
plotted by anything**. The Block I/O graph is empty on those hosts. The data has
been on disk, unread, for as long as those layouts have existed.

### And the names are wrong anyway

`dsk_da0` and `dsk_pa0` are literals chosen when the layout was written. They are
not read from the `vmstat` header. On a FreeBSD host whose disks are `ada0` or
`nvd0`, the dataset is still called `dsk_da0`. The name records the author's
machine, not the monitored one.

*Not verified on hardware:* BSD `vmstat` prints one column per disk (two by
default on FreeBSD, `-n` to change). If a host has a different number of disks
than the layout assumes, every column after index 11 shifts — which, per §5.1
below, produces wrong numbers rather than missing ones. This should be confirmed
on a real FreeBSD host with one disk and with three before acting on it.

---

## 3. Finding B — Solaris' `[iostatdisk]` has been discarded since 2008

This is the only per-device disk data Xymon collects anywhere, and none of it is
ever stored.

The chain is complete right up to the last step:

1. `client/xymonclient-sunos.sh:166` runs `iostat -dxsrP 300 2`
2. `client/xymonclient-sunos.sh:170` sends the output as `[iostatdisk]`
3. `xymond/client/solaris.c:147-160` relays it as `data HOST.iostatdisk`
4. `xymond/xymond_rrd.c:404` calls `find_xymon_rrd("iostatdisk", "")` — `TEST2RRD`
   (`xymonserver.cfg.DIST:183`) contains `iostat`, **not** `iostatdisk`, so this
   returns `NULL` and `update_rrd()` falls back to `id = testname = "iostatdisk"`
5. `xymond/do_rrd.c:805-897` — the dispatch chain has a branch for `"iostat"`
   (line 830) and **no branch for `"iostatdisk"`**. The message is dropped.

There *is* a handler. `do_iostatdisk_rrd()` exists at
`xymond/rrd/do_iostat.c:24-122`, it parses the Solaris format correctly, it calls
`setupfn2()` at line 102 and formats `rrdvalues` — and then jumps to `nextline:`
at line 118 **without ever calling `create_and_update_rrd()`**. The only call to
that function in the file is at line 214, inside the *other* handler,
`do_iostat_rrd()`.

So the path is dead twice over: never dispatched, and would write nothing if it
were.

### This is not a regression

```
$ git log --all -S'iostatdisk' -- '*do_rrd.c'
(no output)
```

`"iostatdisk"` was never in the dispatch chain, in any commit, ever. And the
handler was born incomplete: commit `802f730e8` (*"Handle Solaris new format
iostat output"*, Henrik, 2008-04-29) introduced it already missing the
`create_and_update_rrd()` call.

**Every Solaris host has therefore been running `iostat -dxsrP 300 2` every five
minutes and shipping the result across the network for eighteen years, to be
parsed and thrown away.**

### The surviving `iostat` path has no producer

`do_iostat_rrd()` — the one that *is* dispatched and *does* write — parses a
`BEGINKEY`/`BEGINDATA` format. `grep -rn BEGINKEY` finds it only in the comment
and the parser itself: **no client or script in this tree produces it.** It comes
from an out-of-tree extension script. Consequently the `[iostat]` graph
(`graphs.cfg.DIST:694`, `FNPATTERN ^iostat.(.+).rrd`) has no in-tree source either.

---

## 4. Finding C — `[vmstat5]`'s two curves are labelled backwards

Unrelated to the above, but in the same block:

```
# graphs.cfg.DIST:476-477
LINE2:bi#0000FF:Blocks sent to a block device
LINE2:bo#00FF00:Blocks received from a block device
```

`vmstat(8)`: *"bi: Blocks received from a block device. bo: Blocks sent to a block
device."* The labels are swapped, and the same swap is repeated in the four
`GPRINT` lines below. A one-line fix each way, independent of everything else here.

---

## 5. The structural cause: the `vmstat` wire format

The client sends the **raw, unlabelled output** of `vmstat`:

```sh
# client/xymonclient-linux.sh:527-529
nohup sh -c "vmstat 300 2 1>$XYMONTMP/xymon_vmstat.…" &
…
if test -f …; then echo "[vmstat]"; cat …; fi
```

The server holds **thirteen tables** mapping column index to dataset name — one
per OS variant (`grep -c '^static vmstat_layout_t' do_vmstat.c` → 13). The client
sends no names at all, only numbers in an order that varies, so the server must
be told which table to use. That is the entire reason `runclient.sh --os=linux22`
and `--os=rhel3` exist (`README.CLIENT:88-104`), and §6 follows that thread up.

Three consequences, in increasing order of seriousness.

### 5.1 A wrong layout produces wrong numbers, not missing ones

`do_vmstat.c:440-444`:

```c
if ((dataidx >= datacount) || (dataidx == -1)) {
        p += snprintf(p, …, ":U");
}
else {
        p += snprintf(p, …, ":%d", values[layout[defidx].index]);
}
```

Only a column *past the end* becomes `U`. A **shifted** column is read and stored
as if correct. `mem_avm` lands in the slot labelled `mem_free`, the graph draws a
plausible curve, and nothing is logged.

### 5.2 AIX guesses its own format from data it previously stored

`do_vmstat.c:380-381`:

```c
dscount = rrddatasets(hostname, &dsnames);
layout = ((dscount == 17) ? vmstat_aix_layout : vmstat_aix_power5_layout);
```

The server infers the shape of *incoming* data from the shape of what it stored
last time. A brand-new host has no RRD, so `dscount == 0`, so it is treated as
POWER5 whatever it is — and if that first guess is wrong the RRD is created with
the wrong schema and the error is self-perpetuating, because the schema is what
the next guess reads.

This matters because **AIX is not a dead platform**: AIX 7.3 is current and
vendor-supported. The column-counting model broke when IBM changed `vmstat`'s
output for POWER5, on a system you can still buy. Thirteen layouts are not a
legacy to tidy up — the count grows every time a supported vendor changes a tool.
(The genuinely dead platforms are IRIX, Tru64, SCO/UnixWare and NetWare. AIX,
HP-UX 11i v3 and Solaris 11.4 are all under vendor support, and this defect is on
the living side of that line.)

Note also that AIX has *no* OS identifier for its two layouts — which is
precisely why it has to guess. Linux got `--os=` spellings; AIX got a heuristic.

### 5.3 Every Linux host carries a permanently empty dataset

`do_vmstat.c:218`:

```c
{ -1, "cpu_w" },	/* Not present for 2.4+ kernels, so log as "Undefined" */
```

Index `-1` takes the `:U` branch above. The dataset `cpu_w` is still **created**
in every Linux `vmstat.rrd` and written as unknown on every single update, and
has been since the 2.4 kernel. The format does not merely risk bad data — it
freezes a known-dead column into the stored schema of every Linux host.

### 5.4 The information needed to fix it is already on the wire

`vmstat` prints its column headers:

```
procs -----------memory---------- ---swap-- -----io---- -system-- ------cpu-----
 r  b   swpd   free   buff  cache   si   so    bi    bo   in   cs us sy id wa st
```

The client throws that header away before sending. A client that emitted
`cpu_usr:1 cpu_sys:0 cpu_idl:99 …` would delete all thirteen tables and the AIX
`dscount` heuristic.

A name-colon-value ingestion mechanism **already exists** in Xymon — the `ncv`
module. Labelled collection would be reuse, not a new protocol.

The translation is not purely mechanical (`us sy id wa` → `cpu_usr cpu_sys
cpu_idl cpu_wait` needs a mapping table), but that table already exists — it is
the layout, simply moved to the client where it would be *per native platform*
rather than *guessed*.

---

## 6. Following the cause upstream: `vmstat` is the only thing keeping the Linux OS variants alive

This is the part worth stating explicitly, because it changes the size of the
prize. The positional format does not just cost thirteen tables in one file — it
is the sole surviving justification for a chain that runs from the client command
line through the OS enum into the shipped configuration.

### 6.1 Ten Linux spellings, three enum values

`lib/misc.c:65-74`:

| enum | spellings that map to it |
|---|---|
| `OS_LINUX` | `linux`, `redhat`, `debian`, `suse`, `mandrake`, `redhatAS` |
| `OS_LINUX22` | `linux22`, `debian3` |
| `OS_RHEL3` | `rhel3`, `redhatES` |

Six of the ten are **already pure aliases** — `redhat`, `debian`, `suse`,
`mandrake`, `redhatAS` do nothing whatsoever that `linux` does not. Only the
LINUX / LINUX22 / RHEL3 split carries any behaviour at all.

### 6.2 And that split is honoured in exactly one file

Four places in the tree switch on these three values. Three of them put all three
under a **single case label** — identical handling, no distinction:

| consumer | treatment |
|---|---|
| `xymond/rrd/do_netstat.c:523-527` | `case OS_LINUX22: case OS_LINUX: case OS_RHEL3:` — one branch |
| `xymond/rrd/do_ifstat.c:203-207` | `case OS_LINUX22: case OS_LINUX: case OS_RHEL3:` — one branch |
| `xymond/xymond_client.c:2283-2287` | `case OS_LINUX22: case OS_LINUX: case OS_RHEL3:` → `handle_linux_client()` — one branch |
| **`xymond/rrd/do_vmstat.c:401,403,408`** | **three separate branches, three different layouts** |

`do_vmstat.c` is the only consumer that tells them apart. Remove the positional
format and `OS_LINUX22` and `OS_RHEL3` have no remaining purpose anywhere in the
codebase.

### 6.3 Which in turn is why `client-local.cfg` ships nine identical Linux sections

`xymond/etcfiles/client-local.cfg.DIST` carries twenty sections, of which nine
are Linux-family and **byte-for-byte identical** (`log:/var/log/messages:10240` +
`ignore MARK`):

`[linux]` `[linux22]` `[redhat]` `[debian]` `[suse]` `[mandrake]` `[redhatAS]`
`[redhatES]` `[rhel3]` — lines 87, 91, 95, 99, 103, 107, 111, 115, 119.

They are not decorative: each is a real identifier a client can present via
`runclient.sh --os=`, and a host that does so would miss its configuration if its
section were absent. But the only reason an administrator would ever pass
`--os=linux22` or `--os=rhel3` is to select a `vmstat` column layout. The six
alias spellings have no reason at all, today.

`runclient.sh`'s own usage string is the confirmation: `Usage: $0
[--hostname=CLIENTNAME] [--os=rhel3|linux22] [--class=CLASSNAME] start|stop`
(line 37). The only two values it documents are the two that exist purely to
select a `vmstat` layout.

### 6.4 The chain, and what normalising `vmstat` collapses

```
vmstat sends unlabelled positional columns
  └─> the server must be told the exact kernel/distro variant
        └─> runclient.sh --os= must exist and accept linux22 / rhel3   (runclient.sh:30-32,37)
              └─> misc.c must map ten Linux spellings to three enum values
                    └─> client-local.cfg.DIST must ship nine identical Linux sections
```

Normalise `vmstat` at the client and every link below the first loses its reason
to exist. Concretely, what becomes removable:

| | now | after |
|---|---|---|
| `vmstat` column layouts | 13 | 0 |
| AIX layout guessing (`dscount`) | 1 heuristic | gone |
| Linux enum values | `OS_LINUX`, `OS_LINUX22`, `OS_RHEL3` | `OS_LINUX` |
| Linux spellings in `misc.c` | 10 | 1 (keep the rest as no-op aliases for compatibility) |
| identical Linux sections in `client-local.cfg.DIST` | 9 | 1 |
| `--os=` documented purpose (`README.CLIENT:88-104`) | required for correct graphs | obsolete |
| phantom `cpu_w` dataset on every Linux host | present | gone |

Nothing here requires deciding which platforms Xymon still supports. That is a
separate question (see §8) and this simplification holds whatever its answer is.

**Compatibility note:** the spellings must keep being *accepted* — old clients
will go on sending `--os=rhel3` for years. They simply stop meaning anything
different. That is a mapping change in `misc.c`, not a removal.

---

## 7. What is actually missing, stated plainly

| platform | aggregate block I/O | per-device I/O |
|---|---|---|
| Linux | yes — `vmstat` `bi`/`bo`, graphed | **no** — `/proc/diskstats` is present and unread |
| FreeBSD | collected, **never graphed** (§2) | **no** — `iostat` is in base and unused |
| NetBSD / OpenBSD | collected, **never graphed** (§2) | **no** |
| Solaris | no (`vmstat` layout has no disk columns) | collected and **discarded** (§3) |
| AIX / HP-UX / OSF / SCO | **no** | **no** |
| Darwin / IRIX | no `[vmstat]` at all | **no** |

Knowing a host moved 2000 blocks/s does not say *which disk* saturated. That is
the number someone needs during an incident, and Xymon has never stored it —
not even on the one platform that collects it.

---

## 8. Proposed work

Four independent pieces. The first two are small and self-contained; the fourth
is a protocol change and should be discussed before anyone writes code.

**(a) Fix the swapped labels in `[vmstat5]`.** One line each way. No dependencies.

**(b) Make Solaris' existing per-device data land.** Add the `"iostatdisk"` branch
to `do_rrd.c`'s dispatch and the missing `create_and_update_rrd()` call to
`do_iostatdisk_rrd()`. This turns eighteen years of discarded collection into
working graphs with no client change and no protocol change. `TEST2RRD` may also
need `iostatdisk` for the column to be linked from the web UI — to be confirmed.
*Cannot be verified without a Solaris host; this needs a tester.*

**(c) Give Linux and FreeBSD per-device I/O.** Linux from `/proc/diskstats`
(always present, no package); FreeBSD from `iostat -dx` (base system). Either
emit it in the `[iostatdisk]` shape so it reuses the handler fixed in (b), or —
probably better — emit it labelled from the start (see (d)) rather than adding a
fourteenth positional format.

**(d) Normalise `vmstat` at the client.** Emit `name:value` pairs; the server
prefers them when present and falls back to column counting when absent. Mixed
fleets keep working, the old path retires when nobody uses it. Per §6 this
removes the thirteen layouts, the AIX `dscount` heuristic, the `cpu_w` phantom
dataset, two of the three Linux enum values, eight of the nine duplicate
`client-local.cfg` sections, and the entire documented purpose of `--os=`.

### Deliberately out of scope here

Recorded so they are not lost, but they are separate decisions:

- **Which platforms Xymon still claims to support.** Retiring IRIX, Tru64,
  SCO/UnixWare and NetWare would remove six of the thirteen layouts and about
  half the OS identifiers — and, per #519, seventeen of the twenty files whose
  copyright holders cannot be reached. It is a product question for the list, not
  a code change, and (d) is worth doing whatever the answer is. The two overlap
  but neither blocks the other.
- **`GRAPHS_<columnname>` defaults.** `xymonserver.cfg.DIST:178` ships
  `# Example: GRAPHS_cpu="la,vmstat1"` commented out; only `GRAPHS_ntp` is active
  (line 185). Uncommenting and extending it would put CPU graphs on the `cpu`
  page and swap activity on the `memory` page, at the cost of two lines and no
  code. Storage is organised by collecting tool, presentation can be organised by
  subject, and the shipped configuration does not do the second.
- **`DS` rules for `vmstat` metrics.** No status depends on `vmstat` today; the
  `DS` mechanism can already turn any RRD dataset into one, and all `vmstat`
  datasets are `GAUGE` (`do_vmstat.c:430-431`), so the `DS` restriction to
  non-`COUNTER` sets does not block it. The gap this would close is real:
  `MEMSWAP` (`analysis.cfg.DIST:392`, warn 50 / panic 80) alerts on swap
  *occupancy*, while `mem_si`/`mem_so` measure swap *rate* — a host at 5%
  occupancy can be thrashing itself to death with a green `memory` column. The
  obstacle is that the client runs `vmstat 300 2`, so every value is a
  five-minute average and a short episode is smoothed away. Sampling would have
  to change first.

## 9. Why this is worth doing

`vmstat` is not optional decoration. It is in `TEST2RRD` and `GRAPHS` by default
(`xymonserver.cfg.DIST:183,202`), it feeds eleven graph definitions
(`[vmstat]`, `[vmstat0]`–`[vmstat9]`) on every host's `trends` page — CPU,
memory, swap, paging, block I/O, context switches, system calls — and
`web/perfdata.c:230-231` prefers `vmstat.rrd:cpu_idl` over `la.rrd` for the CPU-busy
percentage in availability reports.

It is also not redundant with the `cpu` column. That column alerts on **load
average** from `uptime`, stored in `la.rrd`; `vmstat` measures actual processor
idle time. A 32-core box at load 8 is idle; a 1-core box at load 1 is saturated;
a load of 8 may be processes blocked on I/O with the CPU free. Neither figure can
be derived from the other.

No *status* depends on `vmstat`, so a wrong layout never turns a host red by
mistake. That makes it worse, not better: a false alert gets noticed, a false
graph gets believed — and it gets believed precisely during an incident, which is
the only time anyone opens the `trends` page.

