Holding this one as a draft. #1066's wire format names a section after the datum, not the tool, with the tool recorded on a `run=` line; the spelling of those names is its open question Q2. Renaming `[meminfo]` to `[vm_stat]` would be a step in the other direction, so this waits for Q2, and will then use the datum name instead.

The problem it addresses stays: on macOS `[meminfo]` holds `vm_stat`'s native output, while on the BSDs the same name holds the output of xymon's own memory helpers.

The tool-named sections of #1100, #1101 and #1104 (`[vmstat-s]`, `[sysctl]`) are interim in the same way; they fix real memory bugs, so they keep their names until Q2 is settled.
