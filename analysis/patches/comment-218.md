## Proposal: name a metric without its test (amends decision 1)

Decision 1 makes the test part of a metric's identity: (test, instance, name, phase), written `disk./usr.pct`, `cpu.load`, as the `THRESHOLD` pull requests on my fork implement it (bonomani/xymon#85 to bonomani/xymon#97, not merged). I propose to take the test out of the identity, before those names are merged.

**Why.** The test is where Xymon acts today (colour, acknowledgement, disable, alert, history), but it is a historical grouping, not a property of what is measured:

- `cpu` holds the load, the uptime, the clock offset and the user count;
- one filesystem is split into `disk`, `inode` and `files`;
- `--uptime-status` moves uptime to a column of its own, and decision 4's routing word moves a metric to another column: with the test in the identity, each move renames the metric and orphans its rules;
- the RRD files already ignore it (`cpu` writes `la.rrd` and `clock.rrd`).

**The change.**

1. **Identity** = (metric, instance, phase). A metric is named by what it measures, its group first: `filesystem[/var].cap`, `filesystem[/var].inodes_cap`, `memory.act`, `host.uptime`, `cpu.load5`, `process[sshd].count`. The brackets for the instance are decision 3's.
2. **Decision 4's registry** maps metrics to columns: `disk` = {filesystem[*].cap, .avail}, `inode` = {filesystem[*].inodes_cap}, `cpu` = {cpu.load5, host.uptime, host.clock}. A column's colour stays the worst of its metrics' verdicts; moving a metric changes the map, not its name.
3. **Rules** name the metric: `THRESHOLD filesystem[/var].cap >90 yellow`. The keywords stay aliases, as in bonomani/xymon#93 to bonomani/xymon#95; existing files are untouched.

Nothing a user sees changes: same columns, colours, alerts and files. What changes is the names in the fork's pull requests and their tests, while they are unmerged.

The metric names, the per-OS definitions behind them (Actual from `available`, `cap` computed as df computes it, units read from the tool's header), and the steps after this one (a verdict per metric and instance, then acting per instance) are in xymon-monitoring/xymon-tool-dialect#40, section 1.2.
