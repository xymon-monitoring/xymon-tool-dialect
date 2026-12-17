**Title:** xymond_client: readers for the tools' own output

A step of #1066 (the client sends each tool's own output, the server computes the figures). The per-OS handlers are to take their memory figures from what `vmstat -s`, `sysctl` and `vmstat` print, instead of from helpers that compute them on the client. This adds the readers they share, in `xymond/client/readers.c`, `#include`d before the handlers:

- `vmstat_s_value()` reads a `vmstat -s` line, `<number> <label>`;
- `sysctl_value()` reads a `sysctl` line, `name=value` (OpenBSD), `name = value` (NetBSD) or `name: value` (FreeBSD).

Each matches the label or name whole (`pages free` is not `pages freed by daemon`, `hw.physmem` is not `hw.physmem64`), reads one line at a time and never past its end, takes only a whole number that ends the line and fits in 64 bits, and returns -1 when no line has the figure, for the handler to fall back to what it read before.

No handler uses them yet. The OpenBSD, NetBSD, FreeBSD and Solaris memory changes that do are built on this one; each carries this commit and declares `Depends-on: #1099`. The readers are not static, so the build does not warn about them in the meantime.

### Pre-review

| what was checked | how | result |
|---|---|---|
| the readers | `tests/analysis/native-readers.sh` (new): a harness builds `readers.c` alone, under AddressSanitizer and UBSan where available, and checks 23 cases: real lines of OpenBSD 8.0 and NetBSD 11.1 `vmstat -s` and of the three `sysctl` formats; a longer label or name first; CR/LF, tabs, blank lines, no final newline; a number and its label on two lines; characters or a word after the number; a number too large, a negative one; a repeated name | passes; matching across lines, dropping the end-of-line check, or dropping the overflow check each make it fail |
| build | `xymond_client.c` with `readers.c` included | no new warning |
| the area tests | `tests/testsuite 'analysis/*'`, `test-suite-lint.sh` | pass |

**Not checked:** a build on a system other than Linux.
