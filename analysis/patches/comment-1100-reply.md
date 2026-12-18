Thank you for building and running it on four VMs, the i386 one included, and for the file test: the Actual row moving the right way under a 350 MB file is the check I could not make myself.

On your question: yes, that was a gap. With no `[meminfo]` to go back to, a `[vmstat-s]` missing a line gave no memory status and nothing in the log. It now follows #994: the memory status turns yellow and names what was not found, and the same line goes to the log. With your case, `cached file pages` removed:

```
status host.memory yellow ... - Memory data unreadable
&yellow [vmstat-s] has no readable line "cached file pages"
```

The same holds for a missing `hw.physmem64`, for figures that cannot be true, and for `[sysctl]` without `[vmstat-s]`. The shared part is a second commit in #1099, so #1104 (OpenBSD), #1101 (FreeBSD) and #1102 (Solaris) say what they did not find too; each has its own test, which fails without the change. The branch is now `80b0b8ce5`.

On #1096: thank you, and as you suggest, it can be closed in favour of this one. It is yours to close, unless you would rather I did.
