## Problem

The client collects by **parsing the text output of OS utilities** — `df`, `ps`,
`free`, `netstat`, … — into sections (`[df]`, `[ps]`, …) the server parses per OS. That
spreads per-OS knowledge across three layers:

- **8 per-OS client scripts** (`xymonclient-{aix,darwin,freebsd,hp-ux,linux,netbsd,openbsd,sunos}.sh`);
- **generated shared shell fragments** (`client/shared/*.sh`, copied into the per-OS
  scripts by `build/mkclientshared.sh`) carrying safety, wrapped-row reassembly and
  failure semantics as well as dialect handling (`df_sentinel.sh` the #316 remote-df
  guard, `df_unwrap.sh`, `fs_all_excluded.sh`, `probe_dir_is_local.sh`, `run_df.sh`) —
  not merely a relabelling shim;
- **per-OS server disk handlers** — 12 files call `unix_disk_report()`
  (`xymond/xymond_client.c:550`) directly, plus the PowerShell→BBWin path
  (`xymond/client/powershell.c:15`). For **disk** they are already thin: all pass only
  per-OS header aliases (`Available`/`Avail`/`Free`, `Capacity`/`%Used`/`Cap`), which
  `unix_disk_report()` uses to locate the free/capacity/mount **columns** (it keys on
  mount point, not fs-type). Disk parsing is **already ~1 parser, not ~13**; the per-OS
  spread is real for other sections, and the column knowledge still lives in code.

Parsing utility text is a recurring bug source — `busybox` variants, tool-option and
tool-version differences, wrapped lines: #1059 (a wrapped `df` row), #1060 (BusyBox
`df`/`ps` refusing the client's options). (Locale is *not* on this list — the client
forces `LANG=C`, `client/xymonclient.sh:17`.) There is an executable-add-on path for
custom data (`[local:name]`, `client/xymonclient.sh:83`), but **no built-in normalized
path** for metrics the utilities don't expose (PSI, GPU, energy). And `[df]` carries **no
per-invocation provenance** — not which tool, arguments or version produced it.

## Goals and non-goals

**Governing split — light client, server normalizes:** the client *captures* (tool or
library), drops only the **universally useless**, labels what it sends, and emits — **no
policy, no semantic interpretation**. The server maps each source to Xymon's model and
applies the selection policy. One server, many clients, the server far easier to update:
the knowledge that changes lives there, and the clientlog stays honest about what the
machine produced.

Non-goals:

- Rewriting exotic-OS collection in C — those keep the shell utilities.
- Client-side policy or semantic normalization.
- Making a library source the default before it is proven (default stays shell).
- A single large server-integration PR — each datum integrates with its own collector.
- **Running a metrics daemon.** A daemon (collectd, node_exporter) is a *second*
  collector reading the same cpu/mem/df on every host, plus a bridge. A linked library
  replaces the fragile reads *inside* the existing client — no daemon, no duplication, no
  new process on minimal hosts. collectd stays a fallback only if a future sensor has no
  library or file path; node_exporter (Go, scrape-only, Linux-centric) is the weakest fit.
- **Modernizing the transport/framing** — tracked separately in #1067. This design rides
  today's **message envelope** unchanged (same `client` message, ports, TLS handshake).
  The report is **client-first request/reply**: the client submits the whole report then
  reads the reply (`client/xymonclient.sh:103`); `common/xymon.c:166` sets `wantresponse`
  for a `client` message. So the client cannot learn the server's capabilities in time to
  adapt the message. New **section
  content** is additive — but only *safely* additive once Q2's naming collision is
  resolved (below).

## Proposed model

Two things change: **how** the client captures, and **how** each section is labelled.

- **A source selector**, per section: `auto | shell | c | audit`. **`auto` resolves to
  `c` when that metric's libstatgrab collector was compiled in, else `shell`; if the C
  call fails at runtime it falls back to `shell` for that cycle.** Until the libstatgrab
  slice ships, no C collector is compiled, so `auto` is shell everywhere today. Explicit
  `shell` is the escape valve if a library misbehaves — a config flip, not a rebuild. (A
  further release gate on *promoting* a C collector to the default is Q4's open part.)
- **libstatgrab is a first-class source, co-equal with the shell tools.** The client
  calls it (`sg_get_fs_stats`, `sg_get_mem_stats`, `sg_get_cpu_stats`,
  `sg_get_network_io_stats`, `sg_get_disk_io_stats`, `sg_get_process_stats`) and applies a
  **mechanical, compile-time projection** from the struct members to the canonical keys
  and explicit wire units — no selection policy, no OS classification, as light as running
  a tool and lighter than a `fork`. The library already harmonized the OS differences, so
  the **server needs one parser** for that source, not one per OS.
- **New (B) metrics** → libsensors (temperature), `/sys/class/powercap` (energy),
  `/proc/pressure/*` (PSI, no dependency), NVML (GPU). **Linux-only**; exotic OSes keep
  the classic metrics.
- **Audit mode** runs both sources and compares them server-side on the common mount
  points (size exact, used/avail within a jitter tolerance — Q3). It is **observational**:
  it emits **both** captures, each `run=` group tagged `source=shell|c`, with **shell
  authoritative** for status and the legacy `[df]` and the C output comparison-only (a
  failure of either is recorded without replacing the other). Beyond catching C drift it
  makes **each source an oracle for debugging the other**: when a shell path is wrong,
  audit shows exactly where it diverges from the structured library result; the fix lands
  **in the dependency-free shell path** (a mapping-table row or the script) and ships to
  every shell-only machine, libstatgrab being only a temporary diagnostic — and
  symmetrically for library bugs. The comparator shows *disagreement*, not which side is
  right (decisive for a parse bug, where the structured output is the reference; a human
  judges a selection/policy difference), and needs **both** sources, so it is weak on
  AIX/HP-UX until Q1 is resolved.

## Wire format and compatibility

Two faults of the current format: a section is named for the **tool**, and it is a
**positional, space-delimited** table.

**Name the section by the datum, not the tool** — what the data *is*. This resolves two
ambiguities: **one tool → several data** (`df -P -k` → disk, `df -P -i` → inodes) becomes
several sections; **several tools → one datum** (Linux `df` vs AIX's `df` dialect) becomes
one section, the tool recorded as provenance.

> **Open (Q2): the datum names collide with existing sections.** `[inode]` and `[ports]`
> are *already emitted* (`client/xymonclient-linux.sh:542,554`), and `[disk]`/`[ports]`
> are *already consumed* by the BBWin handler (`xymond/client/bbwin.c:447`). So canonical
> sections cannot simply reuse these names and rely on "an old peer ignores what it does
> not know" — an old peer may parse the new grammar as the **old** format. The scheme must
> use a **namespaced/versioned family** (e.g. `[disk:kv]`) or **dual-emit** distinct
> legacy and canonical sections **for every colliding name**, not only `[df]`. Unresolved.

**Use `key=value`, not positional columns** — order-independent and extensible (an unknown
key is one an old parser ignores). But `key=value` **alone is not a complete grammar**:
whitespace separates fields, so a value with a space, `=`, backslash or newline (a mount
point with a space; the command in `run=df -P -k /`) is ambiguous until a **framing/escaping
rule** is defined. That grammar — plus explicit units (`size_kib`, not bare `size`) and
marking derived fields (`cap`) — is part of Q2, not yet done.

**Provenance is a sequence of `run=` groups.** Each `run=<cmd> status=<n>` opens a group;
the rows under it belong to that invocation. One group is the common case; several appear
for genuine per-target collectors — **and for audit mode**, where shell and C run
together: the section-level `source=` is the default, but **each `run=` group may carry
its own `source=shell|c`**, so the two captures stay distinguishable. A failed or hung
invocation is **visible** — its group carries the status and an error and no rows —
instead of a silently partial section:

```
[disk]
source=shell
run=df -P -k  status=0  format=kv
dev=/dev/sda1 type=ext4 mount=/ size=102400000 used=51200000 avail=51200000 cap=50
run=df -P -k /nfs  status=124 format=raw error=timeout
```

**Provenance companions:**

- **`[version]`** — tools and versions, emitted **rarely** (client (re)start + a daily
  wall-clock refresh), **best-effort** (`unknown` where a tool has no `--version`). Rare
  because the cost is the `--version` `fork`s, not the bytes; a *free* version (a linked
  library's or the client's own compiled-in) may be inlined, so `[version]` also carries a
  `xymon-client=` row. **Every row is a diagnostic hint — no version selects a mapping
  row** (selection is by content, below); it feeds the fleet view and tells a human which
  format to expect.
- **`[clientversion]`** stays as it is: the client emits it (`client/xymonclient.sh:80`),
  `web/svcstatus-info.c:213` reads it by exact name for the host-info page. `[version]`'s
  `xymon-client=` is an **additive duplicate**, not a replacement — retiring
  `[clientversion]` is not a goal.
- **`[transport]`** — server-observed provenance, mostly already provided today
  (`web/svcstatus.c:258`); not expanded here (Q6 / #1067).

**Legacy `[df]` is still emitted** alongside, for old servers — **rendered from the same
capture**, not a second pass. With a libstatgrab source the client formats that one capture
into both `[disk]` and the legacy `[df]` text; it does **not** fork `df`. "Emit both" is
two serializations of one capture, so there is no duplicate *collection*.

**Who relabels columns into keys: both, the form declared not guessed.** A **library**
source serializes the struct's named fields. A **shell** source may send `key=value` *or*
raw lines; the server accepts both in a `run=` group, so the client emits whichever it
produces cheaply and is **never forced** to carry per-OS column knowledge. The governing
rule — *the server can only subtract/normalize, never resurrect* — applied to format: the
client emits at the refinement level it reaches without effort, the server lifts the rest.

The form is **declared explicitly** (`format=kv`/`format=raw` on the `run=` line, default
`raw`), **not** sniffed from an `=` — a raw device name can contain `=` (an NFS export
`nfs.example:/exports/release=prod`) and would misfire. Accepting both is **not free**
server code (group parsing, raw/canonical dispatch, validation, failure handling) but
reuses the per-OS parsers (kept for old clients) and the `key=value` path (needed for the
library source).

**The relabel is a mapping — two tables, not zero.** Turning a raw line into `key=value`
needs a "field → canonical key" correspondence. Today it lives imperatively (the header
aliases `unix_disk_report()` is handed, plus positional splitting). The convergence is to
lift that **column-to-key correspondence** into **declarative data** — *not* the whole
parser: wrapped-row reassembly, unit derivation, multi-invocation aggregation, conditional
tool selection and failure semantics stay **code**, a small engine that *consumes* the
tables. Two tables, because the sources differ in kind:

| | shell source | libstatgrab source |
|---|---|---|
| mapping key | `(tool, client OS, header signature)` | the **compiled libstatgrab API/ABI** |
| nature | positional — column N → key | nominal — struct member → key |
| entries | one per **distinct observed layout** (often per OS/tool) | **one**, shared by every OS |
| chosen | at parse time, by the group's **header/column signature** (version only breaks a genuine tie) | at **build time** — the member→key projection is fixed when the client is compiled |

**Rows are selected by content, not the version string.** The precedent is
`xymond/rrd/do_disk.c:18` (`has_type_column`), which — in the RRD parser — detects a
`Type` column by scanning for the header line, not a version. The selector is
`(tool, client OS, header signature)`: `run=` names the command; the **client OS** comes
from the submitted `client HOSTNAME.OS CLASS` header (`client/xymonclient.sh:72`), which
the server parses (`xymond/xymond.c:5431`) and carries in the internal `@@client` envelope
consumed at `xymond/xymond_client.c:2322` — *not* from the section header; the column
signature picks the row and **validates** it. `[version]` is **not** in the key — a version
can be absent, wrong, or a distro/fork rebadge, and a row chosen on a lying version would
mis-parse where one chosen on the header cannot. Version at most breaks a tie between
signature-identical layouts (rare). (Today's `unix_disk_report()` keys rules by **mount
point** — the mount column becomes `fsname` and feeds `get_disk_thresholds()`,
`xymond/xymond_client.c:599`–602 — not `fs_type`; `fs_type`-based local/remote
classification is something this design **adds**, always available from libstatgrab, from
shell only where the dialect prints a type column.)

## Worked example: one Linux host, plus an AIX fallback

The same disk datum on one Linux machine (two local ext4 mounts), **today**, then via the
**shell** source, the **libstatgrab** source, and on a **CI-uncovered OS** (AIX). The canonical
name is written `[disk]` but its final spelling is Q2-open. Numbers are **illustrative**
and constant across (a)–(c) bar the live-fs jitter Q3 measured; what changes is the shape,
provenance, and who relabels.

**(a) Today** — positional, tool-named, no provenance; a wrapped row (#1059) or a space in
a mount point can mis-split it:

```
[df]
Filesystem       1024-blocks      Used Available Capacity Mounted on
/dev/sda1          102400000  51200000  51200000      50% /
/dev/sda2          524288000  10485760 513802240       2% /home
```

**(b) Shell source** — datum-named, `key=value`, one `run=` group; legacy `[df]` rides
along from the same capture. A hung `df` would show as `run=… status=124 error=timeout`
with no rows — failure visible:

```
[disk]
source=shell
run=df -P -k  status=0  format=kv
dev=/dev/sda1 type=ext4 mount=/     size=102400000 used=51200000 avail=51200000 cap=50
dev=/dev/sda2 type=ext4 mount=/home size=524288000 used=10485760 avail=513802240 cap=2

[df]
Filesystem       1024-blocks      Used Available Capacity Mounted on
/dev/sda1          102400000  51200000  51200000      50% /
/dev/sda2          524288000  10485760 513802240       2% /home
```

**(c) libstatgrab source** (`auto`→`c`) — same numbers, `source=c`, plus **extra fields**
shell `df -Pk` never carried; legacy `[df]` rendered from this one capture, no second fork:

```
[disk]
source=c
run=sg_get_fs_stats status=0 format=kv lib=libstatgrab/0.92.1
dev=/dev/sda1 type=ext4 mount=/ size=102400000 used=51200000 avail=51200000 cap=50 inodes=6400000 inodes_used=180000 blocksize=4096
```

**(d) CI-uncovered OS** (AIX — in libstatgrab's platform history but not its current CI, so
unverified; `auto`→`shell`) — the AIX client runs
its own dialect (`df -Ik -T local`, `client/xymonclient-aix.sh:81`) and ships lines
**raw**; the **server** relabels via the `(tool=df, os=aix)` row, selected by the header
signature (note AIX's `Free`, not `Available`):

```
# on the wire:
[disk]
source=shell
run=df -Ik -T local  status=0  format=raw
Filesystem    1024-blocks      Used      Free %Used Mounted on
/dev/hd4           524288    262144    262144   50% /

# what the server's parser yields after relabel:
dev=/dev/hd4 mount=/ size=524288 used=262144 avail=262144 cap=50
```

The relabel has **no `type=`**: AIX `df -Ik` emits no type column, so the server leaves it
unset — a real limit of shell sources the libstatgrab source (always carrying `fs_type`)
does not have. Otherwise every host converges to the **same canonical keys**: the library
host relabels on the client, the exotic host ships raw and the server relabels, a host with
no library stays on `shell`.

## Normalization and filtering

Where libstatgrab and `df` both see a filesystem their numbers agree (the Q3 spike); the
real difference is **which filesystems each lists** — each source's settable *default*
selection, not a capability gap. So the premise is that **the value Xymon adds is the
selection policy, not the measurement** (a premise, not a cross-OS-proven fact — see
*Evidence*). That policy, fused into the `df` invocation today, splits by one rule:

> The server can only **subtract** from what it receives, never **resurrect** what the
> client dropped. So the client drops only the universally useless; everything debatable
> passes, for the server to decide.

| layer | where | what |
|---|---|---|
| **1 — acquisition safety** | client | the #316 hard-block gate (shared across the Linux/BSD/macOS clients) and **local-only acquisition** (`df -l` / AIX `df -T local`, `XYMONCLIENT_FS_DF_LOCAL_ONLY` at `client/xymonclient-linux.sh:132`, `REMOTE_HARDBLOCK_TYPES`, the remote-df budget). `df` hangs on a dead NFS mount, and so would a library's `statvfs` — these decide whether the source even *touches* a mount, so they **cannot move to the server** (by arrival, `df` has already run or hung) |
| **2 — universal reduction** | client | bind-duplicate removal, pseudo/nodev exclusion **by type**. **The exact list is an open ratification decision** (which drops are truly universal vs site policy) — dropping `/proc` is near-universal but still a choice. A type-only filter can miss a pseudo *path* carrying a *real* type (Docker masks `/proc/acpi` with a `tmpfs`; seen leaking into `[inode]` in the container lab) — but **silencing a specific mount by path is layer-3 server analysis, not the client's job** (see layer 3) |
| **3 — display policy + normalization** | server | the *presentation* half of the `XYMONCLIENT_FS_INCLUDE_TYPES`/`EXCLUDE_TYPES` semantics (which acquired filesystems to show); the **existing server-side thresholds AND path-based ignores** — `analysis.cfg`'s `DISK`/`INODE <filesystem> IGNORE`, matched by mount-point via `get_disk_thresholds()` (`client_config.c`), `%`-prefix for a pattern — which is where a pseudo path like `/proc/acpi` is silenced; plus N→1 normalization. One place, not the fleet. What layer 1 never acquired, the server cannot resurrect |

**Pre-filter on the client, reshape on the server.** The three layers above are about
*which rows* to keep; a second axis is *format*. Today the client also **reshapes** — it
rejoins wrapped rows and rewrites a BusyBox `df` header (`Use%` → `Capacity`) — only
because the server parser is format-rigid. That reshaping is **normalization, and belongs
on the server**: the client should send the tool's raw text (its numbers, its *original*
header), pre-filtered only of the universally useless; the server unwraps, relabels the
header by content signature (the mapping table), and maps to canonical keys. The client
keeps just what the server *cannot* do — **acquisition** (which tool, which flags, the
#316 safety) and the universal pre-filter. So two axes, not one:

> **acquisition + universal pre-filter → client;  reshape (normalize) + policy filter → server.**

A client reshaping to feed a rigid server is a per-case workaround (every new tool
dialect needs another client patch); moving the reshape into the server's declarative
normalization is what retires that cycle. Measured today, the client sends its **raw
numbers** but **filtered and reshaped** (e.g. 22 raw `df -P` rows → 10 emitted, header
rewritten for BusyBox) — the reshape is the part this model relocates server-side.

**The client pre-filter is static/local — a constraint, not a choice.** There are two
client builds (`configure.client`): the **network client** (`LOCALCLIENT=no`, the norm)
has **no analysis module** (`xymond_client` is not built into it), and the reply it gets
from the server is applied only to **logfetch** and the version check (`xymonclient.sh`
saves it to `LOGFETCHCFG`): no `XYMONCLIENT_FS_*` value arrives in it directly. The version
check is an **indirect** route, though: a `clientversion:` line in `client-local.cfg`
makes the client run `clientupdate` (`client/xymonclient.sh:121-123`), and its archive can
put a file in `xymonclient.d/`, read from the next cycle on (`client/xymonclient.cfg.DIST:114`).
That route is coarse -- whole files, one version per archive, no report of the value
actually in effect (only `[clientversion]`), and the host stays on that version until its
line is removed (`client-local.cfg(5)`). So a network client **cannot be instructed to
filter setting by setting**: its pre-filter comes from its local `xymonclient.cfg` and
whatever `clientupdate` last installed. **Open (Q7):** whether `client-local.cfg` should
carry dedicated pre-filter directives (applied from the next cycle, the values in effect
reported back) rather than leave the settings local; and whether one pre-filter mechanism
serves every section -- `[ps]`, `[netstat]`, `[mount]` carry noise too, and a report over
`MAXMSG_CLIENT` is truncated (#681) -- not only disk. Making every client `LOCALCLIENT=yes` to fix that is the
wrong direction: it contradicts *light client*, and `xymond_client` (≈1 MB + pcre +
openssl + tirpc) is too heavy for the minimal/embedded hosts #1060 targets and does not
build cleanly on musl. The conclusion is the reverse — **do not push filtering to the
client** (Q7 is about how the pre-filter's *settings* reach the client, not about moving
policy there): the client keeps a **static, universal, local** pre-filter, and all **policy**
filtering lives on the **server**, which has the config. `LOCALCLIENT=yes` stays the
**standalone** case (a host with no server, analysing itself).

The **exclusion report** splits the same way and is nearly free, because filtering an
acquired table (not hiding rows behind `df -x`) means the client sees every row and its
reason: client `[disk:excluded]` (`dropped=/proc reason=pseudo-nodev`,
`blocked=/nfs reason=hardblock-316`), server for what policy excluded. Together they answer
"why is my filesystem not showing?" at the right layer. The client half is a module reused
by every source (gate and reduction written once). The clientlog's forensic value **grows**:
self-describing sections show which tool ran, with what arguments and version, what it
returned, and what was dropped and why. The exclusion report is always present; a verbatim
dump is opt-in behind the audit flag.

## Fallback and delivery

**The architecture is the floor, libstatgrab is a source.** Format, server-side
normalization, the mapping table and the filter split all work with today's shell output
and need no new dependency, so they ship first, on every OS. libstatgrab slots in **after**
the format exists to receive it. Shell-first is the *delivery* order, not a design excuse:
the keystone's interfaces are **source-agnostic from day one** (same canonical keys, a
schema hosting both tables, the `source=`/selector seams present), so the libstatgrab slice
is **additive, not a refactor**. (This is Q5.)

| step | content | note |
|---|---|---|
| precondition | split the FS filter into client half (safety + reduction) and server half (policy + normalization), over a normalized table | reused by every source, testable alone |
| keystone — **shell, no dependency** | the format/provenance model + the mapping table + server normalization, on `disk`, fed by the shell source | generalizes #1059, folds in the per-case PRs; every OS incl. AIX/HP-UX |
| libstatgrab slice | source selector + libstatgrab as an additional source + the structural comparator (needs both sources); cpu/mem/procs | own milestone, behind the build dependency; disk-I/O and network-I/O are *exposed* but each still needs schema, normalization, tests, a consumer — not free |
| B | PSI (`/proc`) → temperature/energy (libsensors + powercap) → GPU (NVML) | each with its own server consumer; Linux-only |

Each collector is delivered **end-to-end** (capture → server normalizes → a test that
fails without it); that cadence is this RFC's choice, while `CONTRIBUTING.md`'s requirement
is a deterministic test per observable behavior.

**Fallback is a lattice: (host) × (metric) → `auto | shell | c | audit`.** Default `auto`;
override any cell — so a single bad metric on a single machine never forces a whole-host or
whole-fleet retreat:

| level | scope | trigger | persists |
|---|---|---|---|
| build | host | not compiled with the library → `shell` | until rebuilt |
| runtime `auto` | one metric, one cycle | the library call fails now → `shell` this cycle | self-heals next cycle |
| config pin | host and/or metric | operator sets e.g. `disk=shell` | until changed |
| server-pushed | host and/or metric | **only indirectly on the network client today**: its reply (`LOGFETCHCFG`) drives only logfetch + the version check and sets no `XYMONCLIENT_FS_*`/selector value itself; a `clientversion:` line can make `clientupdate` install a file in `xymonclient.d/` carrying such values -- whole files, no report of the value in effect. Dedicated directives would be a *new* mechanism the shell client applies (Q7); until then the selector is **local** (`xymonclient.cfg`, or a file `clientupdate` installed) | until the archive version changes |
| server-side ignore | host | server prefers the always-present legacy `[df]`, ignores the new section | until changed |

Two need no human: **runtime `auto`** degrades one metric for one cycle on its own, and the
**both-forms rule** means a client that cannot relabel ships raw while the server relabels
(and if the server's table has a gap, the raw still sits in the clientlog).

## Relationship to the open collection PRs

| PR | what it does | relation |
|---|---|---|
| **#1059** | `xymond`: read a Linux client's plain `df`/`ps`, wrapped rows included | **already moves the reshape (row-unwrap) to the server** — the exact direction this model generalizes; the mapping engine absorbs it |
| **#1060** | `client`: report disks/processes from BusyBox tools (OpenWrt) | **two parts to split**: the BusyBox **option-refusal → acquisition, stays client**; the `Use%`→`Capacity` **header rewrite → reshape, should move to server normalization** (a mapping-table row keyed on the BusyBox signature) instead of a client patch |
| **#1061** | `tests`: run the disk/process blocks with the host's own tools | the tests for #1059/#1060 |
| **#1065** | `client`: report `jffs2`/`ubifs` by default (OpenWrt `/overlay`) | a current client **include-list** change; becomes server display policy only if acquisition keeps sending these |

This runs **one way**: the design does not replace or block them. They ship now and deliver
the immediate value; #1066 has no code yet. When the keystone lands they become its **first
inputs** — #1059/#1060's tool handling into the first mapping-table rows, #1065's type list
into the first server-side policy entries. The steady stream of such per-OS patches is the
evidence that motivates the keystone.

## Evidence and open questions

A `df -Pk` vs libstatgrab 0.92.1 spike on **one** WSL2 host (a `lib/`-style C harness over
`sg_get_fs_stats`, normalized to 1K blocks; harness and raw output can be attached):

- **Measurement agrees on common mounts.** 14 of 15 common mounts byte-for-byte identical
  on size/used/avail; the lone delta was `/`, one block in used/avail with size unchanged —
  consistent with a single allocation between two non-simultaneous reads (an inference, not
  an observed cause). So the comparator compares on the **intersection of mount points**,
  size exact, used/avail within a small jitter tolerance.
- **Divergence is selection, not capability.** The raw lists differ (statgrab's default
  shows pseudo/bind mounts `df` hides; `df`'s default shows snapfuse + `rootfs` statgrab
  drops), but statgrab's selection is a **settable whitelist of fs-type strings**
  (`sg_set_valid_filesystems()`): adding `fuse.snapfuse` and `rootfs` made every one
  reappear at the same sizes `df` reports. On this host statgrab was *more* controllable
  than `df` (an API list vs `-x`/`-a`). The comparator treats a default-selection
  difference as configuration, not a finding.
- **`device_type` unusable, `fs_type` sufficed.** All 34 entries decoded to `unknown` (a
  bit-mask this Linux build populates as 0). A `type → class` table classified every mount
  with none left over (`ext4 → local-disk`, `9p → remote`, `tmpfs → ram`, `overlay`,
  `fuse.snapfuse`/`squashfs → loopback`, `proc`/`sysfs`/… → pseudo). As noted above,
  `fs_type` classification is new relative to today's mount-keyed `unix_disk_report()`.

**libstatgrab fitness:** current master CI covers **6 of our 8 client OSes** (Linux, macOS,
FreeBSD, NetBSD, OpenBSD, Solaris/illumos); **AIX and HP-UX are absent**. Latest release
**0.92.1**. The **library is LGPL** (tools/examples GPL), so linking from Xymon is
compatible.

**Open:** AIX/HP-UX libstatgrab is unverified (shell fallback there); the jitter-tolerance
value and where the divergence column is surfaced; and **cross-OS / cross-version** runs
before the comparator is trusted fleet-wide. This is one host, one version.

## Further open questions

**Q8 — a generic pre-filter, the same result for every client.** `XYMONCLIENT_FS_*` is a pre-filter for one section, and it removes what the server cannot bring back (`/rom` and `/` on OpenWrt) without the server holding the same rule, so the result depends on each host's settings. A generic model, for every section:

```
updated client     : pre-filter --+
not-updated client : (none)   ----+--> server: normalization --> global filtering
                                  |           (exists)           (exists)
```

- **The invariant that makes it safe:** the pre-filter removes only what the server's global filtering would remove anyway. The final result is then the same for an updated client and an old one, and the pre-filter is an optimization (volume, noise, a hard-blocking acquisition), never policy. An old client gets no pre-filter and the server filters it fully, as today.
- **Old clients ignore it:** the reply already carries `clientversion:`, which `logfetch` does not parse (it recognises `log:`, `file:`, `dir:`, `linecount:`, `client/logfetch.c:857-860`) and only `xymonclient.sh` reads (`:121`). New pre-filter directives in `client-local.cfg` would be ignored the same way.
- **Two kinds:** at acquisition, where the client can be steered (which mounts `df` is given; which files `logfetch` reads), which also avoids the #316 hang; and after acquisition, removing lines from any section, as `logfetch`'s `ignore EXPRESSION` does. A raw-text expression depends on the tool's format, so the server, which knows that format per OS, would supply it and the client only apply it.
- **Declared:** the client reports its pre-filter's version and what it dropped per section, so "absent" stays distinguishable from "filtered" (the exclusion report above).
- **One source of truth:** the pushed rules derived from, or checked against, the server's exclusion rules, so the invariant cannot drift the way the documented filesystem defaults did (#1084).
- **Open:** the directive syntax; whether `XYMONCLIENT_FS_*`'s defaults become server policy with an optional pushed pre-filter; what is worth pre-filtering at all beyond volume (`MAXMSG_CLIENT`, #681) and acquisition safety.

**Q9 — how the client gets onto a host.** Today the client is installed and updated in place (`clientupdate`), or runs locally and is fetched (`msgcache` with `xymonfetch`, for hosts that may not connect out). Two other modes, each changing what Q7 and Q8 have to solve:

- **A simple install script:** one script fetching and installing the client. Lowers the entry cost on minimal hosts; leaves updates to `clientupdate` as today.
- **Agentless, over SSH:** the server connects to the host each cycle and runs the collection script it sends. Nothing to install or update, so the "clients that do not update" case disappears and the pre-filter is always current. Costs: the server holds keys to every host (a high-value target), one connection per host per cycle, the connection direction reversed (hosts behind NAT unreachable, where `msgcache` works because the host stays the collector), and a shell on every host.
- **Open:** whether either belongs in Xymon itself or in a packaging/deployment layer; how an SSH mode coexists with the existing client on the same server.

## Decisions

| Q | verdict | status |
|---|---|---|
| **Q1 — libstatgrab fitness** | 6/8 OSes in CI; LGPL, link-compatible; shell fallback on AIX/HP-UX | conditional — AIX/HP-UX unverified (*Evidence*) |
| **Q2 — section format & compatibility** | datum names, `key=value`, `run=` groups, legacy `[df]` alongside; server accepts both raw and `key=value`, form declared on `run=` | shape settled; **open**: name collisions + escaping grammar (*Wire format*) |
| **Q3 — audit comparator** | compare on the mount intersection, size exact + jitter tolerance on used/avail; classify from `fs_type` | spike done, one host; tolerance + cross-OS run outstanding (*Evidence*) |
| **Q4 — build dependency** | add an optional `configure` probe → `HAVE_LIBSTATGRAB`; `auto` resolves to a library only where built *and* working; no probe exists today | decided, not yet built |
| **Q5 — delivery order** | **shell-first** — shell floor (filter split + keystone) first, every OS; libstatgrab its own later slice; B deferred. Keystone unblocked to start (its first task is pinning the mapping-table representation) | decided (*Fallback and delivery*) |
| **Q6 — clientlog diagnostics** | self-describing provenance (`run=` inline, `[version]` periodic); exclusion report always present, verbatim dump opt-in; transport not expanded here | settled (*Normalization*, *Wire format*) |
| **Q7 — pre-filter delivery and scope** | today the pre-filter is local, or pushed indirectly as a `clientupdate` archive; open: dedicated `client-local.cfg` directives with the values in effect reported back, and one pre-filter mechanism for every section, not only disk | **open** (*Normalization*) |
| **Q8 — generic pre-filter** | pre-filter only what the server would remove anyway; old clients get none and are filtered on the server; dropped lines declared | **open** (*Further open questions*) |
| **Q9 — deployment mode** | install script, or agentless collection over SSH, beside today's installed client and `msgcache`/`xymonfetch` | **open** (*Further open questions*) |




