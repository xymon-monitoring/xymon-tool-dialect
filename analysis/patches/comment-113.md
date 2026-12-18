## The metric level: the full name, from xymon#218

Level 5 is written today as a short name read in the context of its test: `metric: "pct"`, meaningful only next to `test: "disk"` or `test: "inode"`, and named after the RRD dataset.

I am proposing, on xymon-monitoring/xymon#218, that a metric be named without its test: `filesystem[/var].cap`, `filesystem[/var].inodes_cap`, `memory.act`, `host.uptime`, `process[sshd].count` (details in xymon-monitoring/xymon-tool-dialect#40, section 1.2). If that is agreed, it fits this RFC's levels with two small changes:

- **`metric`** carries the full name of the metric (`filesystem.cap`), the instance staying in `instance` (`/var`). It is the same name a `THRESHOLD` rule uses, so a client can go from an alarm to the rule and to the graph without a table of its own.
- **`domain`** is the first part of that name (`filesystem`, `memory`, `host`, `process`, `network`), so the table from tests to domains is no longer needed: a test's domain is its metrics' group. A test whose metrics lie in two groups (`cpu`: `cpu.load5`, `host.uptime`, `host.clock`) is the case the table had to argue over; with the metric's own group, each alarm line carries the right one.

The identity of an alarm does not change: host, test, instance, as long as Xymon acts per test. The test is then a view over metrics, which is where this RFC's 5.0.0 direction already goes.

`measure.unit` comes from the metric's definition, not from the status text.
