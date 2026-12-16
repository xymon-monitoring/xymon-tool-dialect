# cross-check: real tool output vs parser expectations
xymon dc22fa91a0ec2f99df385179962ba788b4e73fa7 · 2026-12-16
disk/inode=whole-token · procs=substring · ports=positional (each mirrors its parser)

## stage 1 — raw tool output (capture.sh runs the command directly)

| os | section | build | result | detail |
|---|---|---|---|---|
| aix | disk | aix-7.3 | PASS | free/cap/mount present |
| aix | procs | aix-7.3 | PASS | cmd col 'COMMAND' found |
| darwin | disk | darwin-23.0.0 | MISSING | no sample |
| darwin | disk | darwin-25.6.0 | PASS | free/cap/mount present |
| darwin | inode | darwin-25.6.0 | PASS | free/cap/mount present |
| darwin | ports | darwin-25.6.0 | PASS | state at col 5, addrs at 3/4 |
| darwin | procs | darwin-25.6.0 | PASS | cmd col 'COMMAND' found |
| freebsd | disk | freebsd-14.1 | MISSING | no sample |
| freebsd | disk | freebsd-15.2-RELEASE | PASS | free/cap/mount present |
| freebsd | inode | freebsd-15.2-RELEASE | PASS | free/cap/mount present |
| freebsd | ports | freebsd-15.2-RELEASE | PASS | state at col 5, addrs at 3/4 |
| freebsd | procs | freebsd-15.2-RELEASE | PASS | cmd col 'COMMAND' found |
| hp-ux | disk | hp-ux-B.11.31 | PASS | free/cap/mount present |
| linux | disk | busybox-1.36 | PASS | free/cap/mount present |
| linux | disk | busybox-1.36.1 | PASS | free/cap/mount present |
| linux | disk | edge-capacitypct | **FAIL** | missing: cap(Capacity|Use%) · header: `Filesystem 1024-blocks Used Available Capacity% Mounted on` |
| linux | disk | gnu-coreutils-8.32 | PASS | free/cap/mount present |
| linux | disk | gnu-coreutils-9.1 | PASS | free/cap/mount present |
| linux | disk | gnu-coreutils-9.4 | PASS | free/cap/mount present |
| linux | disk | gnu-coreutils-9.5 | PASS | free/cap/mount present |
| linux | inode | busybox-1.36.1 | PASS | free/cap/mount present |
| linux | inode | gnu-coreutils-8.32 | PASS | free/cap/mount present |
| linux | inode | gnu-coreutils-9.1 | PASS | free/cap/mount present |
| linux | inode | gnu-coreutils-9.4 | PASS | free/cap/mount present |
| linux | inode | gnu-coreutils-9.5 | PASS | free/cap/mount present |
| linux | ports | busybox-1.30.1 | PASS | state at col 5, addrs at 3/4 |
| linux | ports | busybox-1.36.1 | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | ports | edge-shift | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | ports | gnu-nettools | PASS | state at col 5, addrs at 3/4 |
| linux | ports | net-tools-2.10 | PASS | state at col 5, addrs at 3/4 |
| linux | ports | net-tools-2.10-alpha | PASS | state at col 5, addrs at 3/4 |
| linux | procs | busybox-1.36 | MISSING | no sample |
| linux | procs | alpine:3.18 | EMPTY | `ps` ran but printed nothing; no sample to check |
| linux | procs | alpine:3.20 | EMPTY | `ps` ran but printed nothing; no sample to check |
| linux | procs | busybox:1.36 | EMPTY | `ps` ran but printed nothing; no sample to check |
| linux | procs | procps-3.3.17 | PASS | cmd col 'CMD' found |
| linux | procs | procps-4.0.4 | PASS | cmd col 'CMD' found |
| netbsd | disk | netbsd-11.1 | PASS | free/cap/mount present |
| netbsd | inode | netbsd-11.1 | PASS | free/cap/mount present |
| netbsd | ports | netbsd-11.1 | PASS | state at col 5, addrs at 3/4 |
| netbsd | procs | netbsd-11.1 | PASS | cmd col 'COMMAND' found |
| openbsd | disk | openbsd-8.0 | PASS | free/cap/mount present |
| openbsd | inode | openbsd-8.0 | PASS | free/cap/mount present |
| openbsd | ports | openbsd-8.0 | PASS | state at col 5, addrs at 3/4 |
| openbsd | procs | openbsd-8.0 | PASS | cmd col 'COMMAND' found |
| sunos | disk | sunos-5.11 | PASS | free/cap/mount present |
| sunos | inode | solaris-11.4 | EMPTY | `df` ran but printed nothing; no sample to check |
| sunos | ports | sunos-5.11 | PASS | state at col 6, addrs at 0/1 |
| sunos | procs | sunos-5.11 | PASS | alt cmd col 'COMMAND' found |

## stage 2 — clientlog (the section the real client emits)

| os | section | lane | result | detail |
|---|---|---|---|---|
| darwin | disk | macos-latest | PASS | free/cap/mount present |
| darwin | ports | macos-latest | PASS | state at col 5, addrs at 3/4 |
| freebsd | disk | freebsd-14 | PASS | free/cap/mount present |
| freebsd | inode | freebsd-14 | PASS | free/cap/mount present |
| freebsd | ports | freebsd-14 | PASS | state at col 5, addrs at 3/4 |
| linux | disk | alpine-3.18 | **FAIL** | missing: free(Available) cap(Capacity|Use%) mount(Mounted) · header: `Disk collection failed: df exited 1 with no output` |
| linux | inode | alpine-3.18 | **FAIL** | missing: free(Available|IFree) cap(Capacity|Use%|IUse%) mount(Mounted) · header: `Inode collection failed: df exited 1 with no output` |
| linux | ports | alpine-3.18 | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | disk | alpine-3.20 | **FAIL** | missing: free(Available) cap(Capacity|Use%) mount(Mounted) · header: `Disk collection failed: df exited 1 with no output` |
| linux | inode | alpine-3.20 | **FAIL** | missing: free(Available|IFree) cap(Capacity|Use%|IUse%) mount(Mounted) · header: `Inode collection failed: df exited 1 with no output` |
| linux | ports | alpine-3.20 | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | disk | busybox-1.36 | **FAIL** | missing: free(Available) cap(Capacity|Use%) mount(Mounted) · header: `Disk collection failed: df exited 1 with no output` |
| linux | inode | busybox-1.36 | **FAIL** | missing: free(Available|IFree) cap(Capacity|Use%|IUse%) mount(Mounted) · header: `Inode collection failed: df exited 1 with no output` |
| linux | ports | busybox-1.36 | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | disk | debian-12 | PASS | free/cap/mount present |
| linux | inode | debian-12 | PASS | free/cap/mount present |
| linux | ports | debian-12 | PASS | state at col 5, addrs at 3/4 |
| linux | disk | fedora-41 | PASS | free/cap/mount present |
| linux | inode | fedora-41 | PASS | free/cap/mount present |
| linux | ports | fedora-41 | PASS | state at col 5, addrs at 3/4 |
| linux | disk | rockylinux-9 | PASS | free/cap/mount present |
| linux | inode | rockylinux-9 | PASS | free/cap/mount present |
| linux | ports | rockylinux-9 | PASS | state at col 5, addrs at 3/4 |
| linux | disk | ubuntu-24.04 | PASS | free/cap/mount present |
| linux | inode | ubuntu-24.04 | PASS | free/cap/mount present |
| linux | ports | ubuntu-24.04 | PASS | state at col 5, addrs at 3/4 |
| netbsd | disk | netbsd-10 | PASS | free/cap/mount present |
| netbsd | inode | netbsd-10 | PASS | free/cap/mount present |
| netbsd | ports | netbsd-10 | PASS | state at col 5, addrs at 3/4 |
| openbsd | disk | openbsd-7 | PASS | free/cap/mount present |
| openbsd | inode | openbsd-7 | PASS | free/cap/mount present |
| openbsd | ports | openbsd-7 | PASS | state at col 5, addrs at 3/4 |
| sunos | disk | solaris-11.4 | PASS | free/cap/mount present |
| sunos | ports | solaris-11.4 | PASS | state at col 6, addrs at 0/1 |
