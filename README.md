# xymon-tool-dialect — an independent observatory of client-tool output formats

Standalone. **No coupling to the xymon repo.** The only touchpoint is a
**read-only fetch of `main`**, done by one script (`tools/read-xymon.sh`) to
learn which command each client section runs and what the server parser
expects. Nothing is ever written back to xymon, no CI there is triggered, this
is not a submodule. When this repo finds a mismatch, a **human** carries it into
xymon as a normal issue/PR — that is the only interaction, and it is manual.

## What it does

The weekly `capture` workflow keeps this repo in sync with xymon `main`: it
pins the commit `main` points to, runs the three steps below against it (the
client and expectations of that commit, the server built from it), and pushes
the result -- samples, clientlogs, verdicts, report -- to this repo's `main`.
It only reads xymon; nothing is written there.

The report measures each OS against the target of xymon issue #1066 -- *light
client, server normalizes*: the client sends what its tools print, the server
turns it into metrics and applies the policy -- and lists the defects today's
design already has.

1. **Static** (`tools/read-xymon.sh`): clone `main` at a pinned SHA, extract per
   OS the `section -> tool -> command` list and the columns the parser expects,
   write `commands/<os>.list` and `analysis/expected/<tool>.md`, stamp the SHA in
   `XYMON_SHA`. One-way, read-only.
2. **Dynamic** (`tools/capture.sh`): on each lane, run those commands and store
   **one sample per `(tool, impl, version)`** under `samples/`, update
   `coverage/<os>-<osver>.txt`. After step 1 has committed the list files, this
   step needs **no xymon at all**.
3. **Cross-check** (`tools/crosscheck.sh`): compare what the parser expects
   against the real captured signatures, write `analysis/report.md` — the
   disagreements are latent bugs / missing mapping rows.
   It also compares, per lane and run, what the client sent (`clientlog/<lane>.txt`)
   with the tool's own output taken right after it (`clientlog/<lane>.raw.txt`):
   a **CHANGED** row is where the client did not send the tool's true output
   (rows dropped, header rewritten).
   It ends with a **levels** matrix, per OS and metric (disk, inode, procs,
   ports, memory): level 1, does the client send a native tool's output as is;
   level 2, does the server get its metrics from it. Level 1 is measured for
   disk/inode and read from `analysis/level1.tsv` for every other section (each row cites
   its evidence in the client script, and turns `?` when that is gone); level 2
   comes from the parser checks and from the real server's verdicts, committed
   in `analysis/verdicts.md` by `tools/verdicts.sh`.
   `analysis/level2.tsv` records, per OS and metric, what the server computes and
   from which sections (xymon-tool-dialect #40); each row cites the server code copied
   to `xymon-server/`, and the report lists the rows to re-read when that code changes.

## Key idea: one sample per build, not per run

Fixtures are keyed by `(tool, impl, version)` — the triple that determines the
**format** (impl = gnu-coreutils | busybox | bsd | aix | solaris | … ; a bare
version is ambiguous without it). `capture.sh` **skips a build it already has**,
so the corpus grows only when a genuinely new format appears. `(os, os_version)`
is kept separately as the **coverage map**, not as the fixture key.

## Layout

    commands/<os>.list              section|tool|command   (generated, step 1)
    samples/<section>/<tool>/<impl>-<ver>/  out.txt cmd.txt meta.json
    samples/<section>/<tool>/_edge/      wrapped-row.txt failure.txt   (hand-made)
    coverage/<os>-<osver>.txt       the (tool,impl,version) this lane exercises
    analysis/expected/<tool>.md     what the parser expects (from xymon main)
    analysis/report.md              the cross-check result: summary, levels matrix, defects
                                    today, work toward the target model, then the details
    analysis/verdicts.md            the real server's verdicts (tools/verdicts.sh)
    analysis/level1.tsv             level 1 for every section but disk/inode, each row citing its evidence
    analysis/level2.tsv             what the server computes per OS and metric, each row citing the server code
    xymon-server/                   the server handlers it cites, copied read-only by read-xymon.sh
    analysis/causes.tsv             cause and date of each defect, read in xymon's history
    XYMON_SHA                       the main commit analysed

## Scope and honest limits

- Capture **only the parsed sections** (df, ps, free/vmstat/swap, netstat,
  ifconfig, mount, uptime, nproc). Not unparsed output; `uname` is metadata.
- The corpus is a **growing net, not a proof of universality**: it covers the
  lanes you run. The xymon mapping engine must still degrade gracefully on an
  unseen signature — that is xymon's job, not this repo's.
- **Edge cases** (wrapped row, failure, all-excluded) do not occur naturally on
  a lane; add them by hand under `samples/<tool>/_edge/`.
- **Exotic Unix** (AIX/HP-UX/Solaris) needs real machines — containers cover
  Linux/BSD variants only. Those captures may arrive occasionally/by hand.

## Validate a collection-fix PR ("pin on a branch")

The cross-check proves a divergence exists; `tools/validate-pr.sh` proves a fix
resolves it — by running the **patched client** on the real platform, not by
reading the diff:

    tools/validate-pr.sh 1060                      # default BusyBox lane (alpine:3.20)
    tools/validate-pr.sh 1060 alpine:3.20 debian:12

It pins the client scripts to the PR's head branch (via `gh`), runs
`clientlog.sh` inside each container (needs docker), and reports PASS/FAIL of the
client's emitted `[df]`/`[inode]` against the parser's expectations. Nothing is
committed — it works in a temp tree. Example: on `main` the BusyBox client's disk
collection FAILs (`df exited 1 with no output`); pinned to #1060 it PASSes — the
empirical FAIL→PASS proof the fix works.

## Full chain — build and run the real server (hops 3-4)

`tools/pipeline.sh [REF]` validates the **whole** chain, not just the tool/clientlog:

    tools/pipeline.sh                          # at the pinned XYMON_SHA
    XYMON_URL=https://github.com/you/xymon.git tools/pipeline.sh my-branch
    XYMON_SRC=/path/to/built/tree tools/pipeline.sh    # reuse a prebuilt tree

It builds xymon's client (`xymond_client`) from source (`./configure --client`
+ `make`, the `.github/workflows/build.yml` recipe), runs `xymonclient-<os>.sh`
through it in `--local` mode, captures what the client sends upstream (with a
local `nc` on the XYMSRV port), and prints the SERVER's verdict:

    status host.disk red - Filesystems NOT ok
    &red /… (100% used) has reached the PANIC level (95%)

`tools/verdicts.sh` runs that chain on every committed clientlog (every OS, as
last captured) and prints one row per lane: the disk, inode, memory, procs
and ports colours (PROC/PORT rules that any live host meets, so a non-green
procs or ports means the server could not read the section), a metric-by-metric check of disk/inode (the values xymond_client
--debug says it extracted, against the client's row for that mount), and the
same run again on each lane's native copy (`tools/native.sh`: what the client
converts replaced by the tool's own output), so the matrix's third value asks
whether the server would cope if the client sent native output, `none` where the server produced no status at all (it skips a memory
report it cannot compute without a word), and any impossible memory value.

So the four hops are exercised for real — tool → clientlog → `xymond_client`
**normalize** (`[df]` → `status host.disk`) → **filter/analyse** (thresholds,
per-filesystem colour) — by the actual server code, not the static header proxy
the cross-check uses. Needs a C toolchain, git and nc; heavier than capture, so
it is an on-demand validator rather than part of the weekly capture.

### The server is built once; it digests any lane's clientlog

Hops 3-4 run on the **server**, which is glibc-built — the client platform (even
musl/BusyBox, which xymon's client build does not target cleanly) is irrelevant
to them. So capture the clientlog on the client lane (hops 1-2, shell only), then
feed it to the one glibc `xymond_client`:

    CLIENTLOG=busybox.clientlog CLIENTOS=linux CLIENTCLASS=openwrt tools/pipeline.sh

Proven end-to-end for #1060 on BusyBox/OpenWrt:

    hops 1-2  #1060 client in alpine  →  [df] Filesystem 1024-blocks … Capacity …   (header rewritten)
    hops 3-4  glibc xymond_client     →  status openwrt.disk GREEN - Filesystems ok

On `main` the same BusyBox client emits `[df] Disk collection failed`, so the
server verdict is not-ok — the FAIL→PASS through the whole chain, by running the
real client and the real server.
