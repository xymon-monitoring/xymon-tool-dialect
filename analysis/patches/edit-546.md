# #546: replacement text for (c) and (d), and a comment

## New (c), replacing the current paragraph

**(c) Give Linux and FreeBSD per-device I/O.** Linux from `/proc/diskstats`
(always present, no package); FreeBSD from `iostat -dx` (base system). The
client sends each as it prints, in a section of its own; the server reads them:
`/proc/diskstats` by the field order the kernel documents for it
(`Documentation/admin-guide/iostats.rst`), `iostat -dx` by its column headings.
No fourteenth positional format, and no reshaping on the client: the parsing
lives in the server, where it can be fixed without touching deployed hosts
(#1066).

## New (d), replacing the current paragraph

**(d) Read `[vmstat]` by its headings.** The client already sends `vmstat` as it
prints, headings included (`client/xymonclient-linux.sh:819` sends the whole
`vmstat 300 2` output); it is `xymond_client` that drops them, keeping only the
last line (`unix_vmstat_report()`), which leaves `do_vmstat.c` nothing but column
positions. Instead:

- `unix_vmstat_report()` forwards the heading line with the data line, placed
  where an older `xymond_rrd` does not look (after the data line), so the two
  programs can be upgraded in either order;
- `do_vmstat.c` maps each heading to the dataset name it has today, through a
  small table of names per platform (Linux `free`, BSD `fre`, Solaris `free` →
  `mem_free`; `id` → `cpu_idl`; ...), so RRD files and graphs do not change. A
  heading that appears twice (BSD and Solaris print `sy` for system calls and
  for system CPU) is told apart by its order;
- without a heading line (an older `xymond_client`), it falls back to the
  positional layouts.

This removes what §6 lists (the thirteen layouts, the AIX `dscount` heuristic,
the `cpu_w` phantom dataset, two of the three Linux enum values, eight of the
nine duplicate `client-local.cfg` sections, and the documented purpose of
`--os=`) with no client change, so hosts already deployed benefit as soon as
the server is upgraded. A heading-based reader for a vmstat table already exists:
`vmstat_column()` in #1102, which takes Solaris free memory from `[vmstat]`.

## Comment to post with the edit

(c) and (d) are rewritten to follow #1066, which came after this issue: the
client sends what the tool prints and the server does the parsing.

(d) asked the client to turn vmstat into `name:value` pairs. That is not needed:
the client already sends vmstat's headings, and `xymond_client` is what throws
them away (`unix_vmstat_report()` keeps the last line only). Keeping the heading
and reading columns by name on the server removes the same thirteen layouts
without changing any client, so deployed hosts benefit on the server upgrade
alone. #1102 adds a heading-based reader, `vmstat_column()`, already used for
Solaris free memory.

(c) is changed the same way: `/proc/diskstats` and `iostat -dx` sent as they
print, parsed on the server.

(a) and (b) are unchanged.
