Thank you for testing it, on four VMs with the i386 one, and for telling me what could be improved. I am still playing with it, but your suggestion is already implemented.

With no `[meminfo]` to go back to, a `[vmstat-s]` missing a line gave no memory status and nothing in the log. Now each row comes from its own figures, and what is missing is said, as #994 does for a df column. With your case, `cached file pages` removed, the rows that do not need it are still shown and judged:

```
status host.memory yellow ... - Memory data incomplete
   Memory                  Used       Total  Percentage
&green Real/Physical           512M       1024M         50%
&green Swap/Page               102M       1024M          9%
&yellow [vmstat-s] has no readable line "cached file pages": no Actual/Virtual row
```

A row over its threshold still makes the status red. Only when no row can be computed (`pages free` or `hw.physmem64` missing) is the status `Memory data unreadable`, naming what was not found. Both go to the log. The shared part is a second commit in #1099, so #1104 (OpenBSD), #1101 (FreeBSD) and #1102 (Solaris) say what they did not find too; each has its own test, which fails without the change.

And thank you for closing #1096 in favour of this one: your formula is the one used here.
