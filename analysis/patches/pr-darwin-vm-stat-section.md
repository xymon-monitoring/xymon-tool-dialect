**Title:** (opened as draft #1105) macOS: send vm_stat in [vm_stat], named after the tool

The macOS client sends `vm_stat`'s output in a section called `[meminfo]`. On FreeBSD, NetBSD and OpenBSD, `[meminfo]` is the output of xymon's own memory helpers, and the name reads like Linux's `/proc/meminfo`, so a clientlog does not say which tool a macOS `[meminfo]` came from.

A step of #1066 (the client sends each tool's own output, named after the tool): the client sends `vm_stat` in `[vm_stat]`, as #1100 and #1104 name `[vmstat-s]` and `[sysctl]`. The darwin handler reads `[vm_stat]`, and `[meminfo]` from a client that has not been upgraded. The figures do not change. An upgraded client needs an upgraded server, as the release note says; #1075 and #1076 changed client and server together in the same way.

Merges cleanly with #1097, which also touches `client/xymonclient-darwin.sh` and a comment in `xymond/client/darwin.c`.

### Pre-review

| what was checked | how | result |
|---|---|---|
| the handler | `tests/server/memory-darwin-rows.sh`: the current host now sends `[vm_stat]`, the old host still `[meminfo]` | both give the same three rows as before; on main the `[vm_stat]` host gets no memory status, so the test fails there |
| the client | `tests/client/memory-darwin-sections.sh` (new): the block from `[vm_stat]` to `[swapusage]`, `vm_stat` stubbed; no `[meminfo]` anywhere in the script | `[vm_stat]` as `vm_stat` prints it; fails on main's client |
| other readers of the name | `git grep` for `meminfo` in `xymond/`, `web/`, `docs/`, `tests/` | only `darwin.c` and the test read it for macOS |
| the area tests | the macOS client tests, `test-suite-lint.sh`, `build/releasenotes.sh --check` | pass |

**Not checked:** on a real Mac; the stubbed `vm_stat` stands in, and the section's content is unchanged.

The tool used to prepare this pull request was set to add an attribution line; AGENTS.md forbids it, so there is none.
