Depends-on: #1099

On a macOS host, the memory status is computed from `vm_stat` (in `[meminfo]`) and `sysctl vm.swapusage` (in `[swapusage]`). Two cases were silent:

- **A `vm_stat` line no row can do without is missing** (the page size, or the free, active, inactive or wired-down page counts): no memory status was sent at all, and nothing was logged. The column then went purple, with nothing saying why.
- **`vm.swapusage` not in the form read** (total and used both in megabytes): the Swap/Page row vanished without a word.

Following #994 for a df column the server does not find, and #1100 for NetBSD:

- with a required `vm_stat` line missing, the memory status is yellow, `Memory data unreadable`, naming the line (`unix_memory_unreadable()`, from #1099);
- with a `[swapusage]` that cannot be read, the two memory rows are shown and judged as always, there is no Swap/Page row, and the status is at least yellow with a line saying why (`unix_memory_report_noted()`, from #1099);
- both are logged.

**Second commit:** `vm_stat`'s counts and page size are read strictly, with the readers of #1099 (`line_number()`, `line_ends()`): the line that starts with the label, a whole number, `vm_stat`'s full stop and nothing else. Before, `atol()` read `Pages active: 12800x.` as 12800 and `x.` as 0, and the rows were computed from them, green. Such a count is now named as unreadable by the first commit.

Unchanged: the speculative and compressor lines stay optional (`vm_stat` before OS X 10.9); a client that sends no `[swapusage]`, as every client did before it existed, keeps its two rows and gets no note; a host whose output is read in full sees nothing new.

This branch is built on #1099, which adds the two calls, so its diff shows #1099's commits until #1099 lands. It merges without conflict with #1097, which also touches `xymond/client/darwin.c`.

With #1105 (a draft, held for #1066's Q2), which renames the section `vm_stat`'s output arrives in, the merge is textually clean too, but the two need one more step together. The messages here name the section that output was read from, kept in `meminfosect` (`xymond/client/darwin.c:70`); on this branch it is always `meminfo`. The order is non-blocking: whichever lands second sets `meminfosect` to the section that answered, and adds a host that sends that section with a line missing to `tests/server/memory-darwin-rows.sh`. Until then a client sending the new section would be told about a `[meminfo]` it did not send.

### Pre-review

| what was checked | how | result |
|---|---|---|
| a `vm_stat` without `Pages active:` | `tests/server/memory-darwin-rows.sh` (two new hosts) | yellow `Memory data unreadable`, the line named, and logged; on the code before this change: no memory status (the test fails there) |
| a `[swapusage]` in `G` | same test | Real/Physical and Actual/Virtual shown, no Swap/Page row, the reason given |
| the existing cases (current `vm_stat` with `[swapusage]`; an old `vm_stat` without speculative and compressor lines, no `[swapusage]`) | same test | unchanged: three rows, and two rows with no note |
| a count or a page size that is not a whole number (`12800x.`, `16384x bytes`) | same test (two more hosts) | the line named as unreadable, no rows; on the first commit alone, `12800x.` gave a green status (the test fails there) |
| the real `vm_stat` of the tool-dialect macOS lane, through this branch | fed to `xymond_client --local` | the same figures as before (7042M, 4006M of 7151M); with `Pages active` set to `x.` or `191395x.`, unreadable and named |
| the area tests | `tests/testsuite 'analysis/*'`, the macOS client tests, `test-suite-lint.sh`, `build/releasenotes.sh --check` | pass |

**Not checked:** the branch's server running on a Mac (the real output was replayed on Linux); a malformed speculative or compressor line, which stays optional and counts as 0, as before; and whether a recent macOS ever prints `vm.swapusage` in `G` is not known.

The tool used to prepare this pull request was set to add an attribution line; AGENTS.md forbids it, so there is none.


