# cross-check: real tool output vs parser expectations
xymon dc22fa91a0ec2f99df385179962ba788b4e73fa7
disk/inode=whole-token · procs=substring · ports=positional (each mirrors its parser)

## stage 1 — raw tool output (capture.sh runs the command directly)

| os | section | build | result | detail |
|---|---|---|---|---|
| aix | disk | aix-7.3 | PASS | free/cap/mount present |
| aix | procs | aix-7.3 | PASS | cmd col 'COMMAND' found |
| darwin | disk | darwin-25.6.0 | PASS | free/cap/mount present |
| darwin | inode | darwin-25.6.0 | PASS | free/cap/mount present |
| darwin | ports | darwin-25.6.0 | PASS | state at col 5, addrs at 3/4 |
| darwin | procs | darwin-25.6.0 | PASS | cmd col 'COMMAND' found |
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
| linux | ports | busybox-1.36.1 | NO-ROWS | headers only, no connection rows to check |
| linux | ports | edge-shift | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | ports | gnu-nettools | PASS | state at col 5, addrs at 3/4 |
| linux | ports | net-tools-2.10 | PASS | state at col 5, addrs at 3/4 |
| linux | ports | net-tools-2.10-alpha | PASS | state at col 5, addrs at 3/4 |
| linux | procs | alpine:3.18 | EMPTY | `ps` ran but printed nothing; no sample to check |
| linux | procs | alpine:3.20 | EMPTY | `ps` ran but printed nothing; no sample to check |
| linux | procs | busybox:1.36 | EMPTY | `ps` ran but printed nothing; no sample to check |
| linux | procs | procps-3.3.17 | PASS | cmd col 'CMD' found |
| linux | procs | procps-4.0.2 | PASS | cmd col 'CMD' found |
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
| darwin | inode | macos-latest | EMPTY | client sent no [inode] rows |
| darwin | ports | macos-latest | PASS | state at col 5, addrs at 3/4 |
| darwin | procs | macos-latest | PASS | cmd col 'COMMAND' found |
| freebsd | disk | freebsd | PASS | free/cap/mount present |
| freebsd | inode | freebsd | PASS | free/cap/mount present |
| freebsd | ports | freebsd | PASS | state at col 5, addrs at 3/4 |
| freebsd | procs | freebsd | PASS | cmd col 'COMMAND' found |
| linux | disk | alpine-3.18 | PASS | free/cap/mount present |
| linux | inode | alpine-3.18 | PASS | free/cap/mount present |
| linux | ports | alpine-3.18 | NO-ROWS | headers only, no connection rows to check |
| linux | procs | alpine-3.18 | PASS | cmd col 'CMD' found |
| linux | disk | alpine-3.20 | PASS | free/cap/mount present |
| linux | inode | alpine-3.20 | PASS | free/cap/mount present |
| linux | ports | alpine-3.20 | NO-ROWS | headers only, no connection rows to check |
| linux | procs | alpine-3.20 | PASS | cmd col 'CMD' found |
| linux | disk | busybox-1.36 | PASS | free/cap/mount present |
| linux | inode | busybox-1.36 | PASS | free/cap/mount present |
| linux | ports | busybox-1.36 | NO-ROWS | headers only, no connection rows to check |
| linux | procs | busybox-1.36 | PASS | cmd col 'CMD' found |
| linux | disk | debian-12 | PASS | free/cap/mount present |
| linux | inode | debian-12 | PASS | free/cap/mount present |
| linux | ports | debian-12 | PASS | state at col 5, addrs at 3/4 |
| linux | procs | debian-12 | PASS | cmd col 'CMD' found |
| linux | disk | fedora-41 | PASS | free/cap/mount present |
| linux | inode | fedora-41 | PASS | free/cap/mount present |
| linux | ports | fedora-41 | PASS | state at col 5, addrs at 3/4 |
| linux | procs | fedora-41 | PASS | cmd col 'CMD' found |
| linux | disk | rockylinux-9 | PASS | free/cap/mount present |
| linux | inode | rockylinux-9 | PASS | free/cap/mount present |
| linux | ports | rockylinux-9 | PASS | state at col 5, addrs at 3/4 |
| linux | procs | rockylinux-9 | PASS | cmd col 'CMD' found |
| linux | disk | ubuntu-24.04 | PASS | free/cap/mount present |
| linux | inode | ubuntu-24.04 | PASS | free/cap/mount present |
| linux | ports | ubuntu-24.04 | PASS | state at col 5, addrs at 3/4 |
| linux | procs | ubuntu-24.04 | PASS | cmd col 'CMD' found |
| netbsd | disk | netbsd | PASS | free/cap/mount present |
| netbsd | inode | netbsd | PASS | free/cap/mount present |
| netbsd | ports | netbsd | PASS | state at col 5, addrs at 3/4 |
| netbsd | procs | netbsd | PASS | cmd col 'COMMAND' found |
| openbsd | disk | openbsd | PASS | free/cap/mount present |
| openbsd | inode | openbsd | PASS | free/cap/mount present |
| openbsd | ports | openbsd | PASS | state at col 5, addrs at 3/4 |
| openbsd | procs | openbsd | PASS | cmd col 'COMMAND' found |
| sunos | disk | solaris-11.4 | PASS | free/cap/mount present |
| sunos | inode | solaris-11.4 | EMPTY | client sent no [inode] rows |
| sunos | ports | solaris-11.4 | PASS | state at col 6, addrs at 0/1 |
| sunos | procs | solaris-11.4 | PASS | alt cmd col 'COMMAND' found |

## stage 1 vs 2 — did the client send the tool's true output? (same lane, same run)

| os | section | lane | result | detail |
|---|---|---|---|---|
| darwin | disk | macos-latest | **CHANGED** | dropped 12→1: / /System/Library/AssetsV2/com_apple_MobileAsset_PKITrustStore/purpose_auto/6dd55b0d06633a00de6f57ccb910a66a5ba2409a.asset/.AssetData /System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_Understanding/purpose_auto/c10eb90af2d4996616c3cd0f6bac0833eb4925fa.asset/.AssetData /System/Volumes/Data/home /System/Volumes/Hardware /System/Volumes/Preboot /System/Volumes/Update /System/Volumes/VM /System/Volumes/iSCPreboot /System/Volumes/xarts /dev |
| freebsd | disk | freebsd | **CHANGED** | dropped 3→2: /dev |
| freebsd | inode | freebsd | **CHANGED** | dropped 3→1: /boot/efi /dev |
| linux | disk | alpine-3.18 | **CHANGED** | dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/firmware |
| linux | inode | alpine-3.18 | **CHANGED** | dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/firmware |
| linux | disk | alpine-3.20 | **CHANGED** | dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/firmware |
| linux | inode | alpine-3.20 | **CHANGED** | dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/firmware |
| linux | disk | busybox-1.36 | **CHANGED** | dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/firmware |
| linux | inode | busybox-1.36 | **CHANGED** | dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/firmware |
| linux | disk | debian-12 | **CHANGED** | dropped 5→4: / |
| linux | inode | debian-12 | **CHANGED** | dropped 5→4: / |
| linux | disk | fedora-41 | **CHANGED** | dropped 5→4: / |
| linux | inode | fedora-41 | **CHANGED** | dropped 5→4: / |
| linux | disk | rockylinux-9 | **CHANGED** | dropped 5→4: / |
| linux | inode | rockylinux-9 | **CHANGED** | dropped 5→4: / |
| linux | disk | ubuntu-24.04 | **CHANGED** | dropped 5→4: / |
| linux | inode | ubuntu-24.04 | **CHANGED** | dropped 5→4: / |
| netbsd | disk | netbsd | **CHANGED** | dropped 6→3: /dev/pts /kern /proc |
| netbsd | inode | netbsd | **CHANGED** | dropped 6→3: /dev/pts /kern /proc |
| openbsd | disk | openbsd | SAME | header words and mounts as the tool printed them |
| openbsd | inode | openbsd | SAME | header words and mounts as the tool printed them |
| sunos | disk | solaris-11.4 | **CHANGED** | added: /dev |

## levels — native tool (1) / server normalizes (2), per OS

Each cell is level 1 / level 2 / level 2 on native output. The third asks the real
server the target question: fed the tool's own output in place of the client's
conversion (tools/native.sh), does it still get its metrics?
1: ✅ the client sends the tool's output as is, ◐ trimmed
(rows or header dropped, sorted), ❌ computed or rewritten on the client. 2: ✅ the
server gets its metrics, ❌ it cannot (both from the real xymond_client, fed each clientlog).
· not measured (no data rows: e.g. no socket in a bare container) · n/a no such data (APFS, ZFS)
· ? the evidence in analysis/level1.tsv is gone from the client: re-read it.
Several lanes of one OS: the worst wins. Server verdicts: xymond_client at dc22fa91a0ec2f99df385179962ba788b4e73fa7 on the committed clientlogs

| os | disk | inode | procs | ports | memory |
|---|---|---|---|---|---|
| Linux (GNU) | ◐ / ✅ / ✅ | ◐ / ✅ / ✅ | ✅ / ✅ / ✅ | ✅ / ✅ / ✅ | ✅ / ✅ / ✅ |
| Linux (BusyBox) | ◐ / ✅ / ✅ | ◐ / ✅ / ✅ | ❌ / ✅ / ✅ | ✅ / · / · | ✅ / ✅ / ✅ |
| macOS | ◐ / ❌ / ❌ | · / n/a / ❌ | ✅ / ✅ / ✅ | ◐ / ✅ / ✅ | ✅ / ✅ / ✅ |
| FreeBSD | ◐ / ❌ / ❌ | ◐ / ✅ / ✅ | ✅ / ✅ / ✅ | ◐ / ✅ / ✅ | ❌ / ✅ / ❌ |
| NetBSD | ◐ / ✅ / ✅ | ◐ / ✅ / ✅ | ✅ / ✅ / ✅ | ◐ / ✅ / ✅ | ❌ / ✅ / ❌ |
| OpenBSD | ✅ / ✅ / ✅ | ✅ / ✅ / ✅ | ✅ / ✅ / ✅ | ◐ / ✅ / ✅ | ❌ / ❌ / ❌ |
| Solaris | ◐ / ✅ / ✅ | · / n/a / n/a | ◐ / ✅ / ✅ | ◐ / ✅ / ✅ | ◐ / ✅ / ❌ |
| AIX | · / · / · | · / · / · | ✅ / · / · | ◐ / · / · | ◐ / · / · |
| HP-UX | · / · / · | · / · / · | ✅ / · / · | ◐ / · / · | ❌ / · / · |

## what xymon main should change, per level

Generated from the matrix above, against the xymon commit in XYMON_SHA.

### level 1 — the client should send the native tool's output

(A) server first: filter by filesystem type, joining [df]/[inode] with [mount] (DISK/INODE rules match mount paths only, and df -P has no type); then client: send every df row (keep df -l, which avoids hanging on remote mounts)

| os | metric | now | change |
|---|---|---|---|
| AIX | memory | ◐ vmstat header dropped: read by position | server first: aix.c reads vmstat's last line with its columns found by header (today sscanf by position on the one line it gets); then client: send vmstat 1 2 whole |
| AIX | ports | ◐ grep drops the header and udp | server first: unix_ports_report reads every line by position, so it must ignore header and non-tcp rows; then client: send netstat whole |
| macOS | disk | ◐ client changes the rows (macos-latest: dropped 12→1: / /System/Library/AssetsV2/com_apple_MobileAsset_PKITrustSto…) | (A) |
| macOS | ports | ◐ grep keeps tcp/udp rows; the nettop fallback is rebuilt by awk | server first: ignore non-tcp/udp rows, and parse nettop's own format in darwin.c; then client: send netstat -an whole, nettop as printed |
| FreeBSD | disk | ◐ client changes the rows (freebsd: dropped 3→2: /dev) | (A) |
| FreeBSD | inode | ◐ client changes the rows (freebsd: dropped 3→1: /boot/efi /dev) | (A) |
| FreeBSD | memory | ❌ xymon helper computes Total/Free | server first: freebsd.c computes total/free from sysctl hw.physmem hw.pagesize vm.stats.vm (today it reads the helper's Total:/Free:); then client: send that sysctl output, drop the helper |
| FreeBSD | ports | ◐ grep drops the header and udp | server first: unix_ports_report reads every line by position, so it must ignore header and non-tcp rows; then client: send netstat whole |
| HP-UX | memory | ❌ Total/Free computed by awk and bc | server first: hpux.c computes total/free from swapinfo (today it reads Total:/Free: made by awk and bc); then client: send swapinfo as printed |
| HP-UX | ports | ◐ grep drops the header and udp | server first: unix_ports_report reads every line by position, so it must ignore header and non-tcp rows; then client: send netstat whole |
| Linux (BusyBox) | disk | ◐ client changes the rows (alpine-3.18: dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/f…) | (A) |
| Linux (BusyBox) | inode | ◐ client changes the rows (alpine-3.18: dropped 15→9: / /etc/hostname /etc/hosts /etc/resolv.conf /proc/scsi /sys/f…) | (A) |
| Linux (BusyBox) | procs | ❌ header rewritten by sed | client only: send ps as printed (linux.c already takes COMMAND when the header has no CMD) |
| Linux (GNU) | disk | ◐ client changes the rows (debian-12: dropped 5→4: /) | (A) |
| Linux (GNU) | inode | ◐ client changes the rows (debian-12: dropped 5→4: /) | (A) |
| NetBSD | disk | ◐ client changes the rows (netbsd: dropped 6→3: /dev/pts /kern /proc) | (A) |
| NetBSD | inode | ◐ client changes the rows (netbsd: dropped 6→3: /dev/pts /kern /proc) | (A) |
| NetBSD | memory | ❌ xymon helper computes Total/Free | server first: netbsd.c computes total/free from vmstat -s (today it reads the helper's output); then client: send vmstat -s, drop the helper |
| NetBSD | ports | ◐ grep drops the header and udp | server first: unix_ports_report reads every line by position, so it must ignore header and non-tcp rows; then client: send netstat whole |
| OpenBSD | memory | ❌ xymon helper computes Total/Free | server first: openbsd.c computes total/free from vmstat -s (today it reads the helper's output); then client: send vmstat -s, drop the helper |
| OpenBSD | ports | ◐ grep drops the header and udp | server first: unix_ports_report reads every line by position, so it must ignore header and non-tcp rows; then client: send netstat whole |
| Solaris | disk | ◐ client changes the rows (solaris-11.4: added: /dev) | (A) |
| Solaris | memory | ◐ vmstat header dropped: read by position | server first: solaris.c reads vmstat's last line with its columns found by header (today sscanf by position on the one line it gets); then client: send vmstat 1 2 whole |
| Solaris | ports | ◐ tail drops the header | server first: unix_ports_report reads every line by position, so it must ignore netstat's header lines; then client: drop the tail |
| Solaris | procs | ◐ global zone: rows sorted | client: drop the sort, which reorders the header line with the rows |

### level 2 — the server should get its metrics

| os | metric | symptom |
|---|---|---|
| macOS | disk | ❌ macos-latest: green: disk: /System/Volumes/Data free read as 103 from "103G": human-readable df, the unit is dropped |
| FreeBSD | disk | ❌ freebsd: green: disk: / free read as 193 from "193G": human-readable df, the unit is dropped;disk: /boot/efi free read as 33 from "33M": human-readable df, the unit is dropped |
| OpenBSD | memory | ❌ openbsd: green: memory: percentage out of range: -95%;memory: impossible values: used -1933M of 2031M |

### level 2 on native output — what the server must read before the client can send it

| os | metric | symptom |
|---|---|---|
| macOS | disk | ❌ macos-latest: red: disk: / free read as 103 from "103G": human-readable df, the unit is dropped;disk: /dev free read as 0 from "0B": human-readable df, the unit is dropped;disk: /System/Volumes/VM free read as 103 from "103G": human-readable df, the unit is dropped;disk: /System/Volumes/Preboot free read as 103 from "103G": human-readable df, the unit is dropped;disk: /System/Volumes/Update free read as 103 from "103G": human-readable df, the unit is dropped;disk: /System/Volumes/xarts free read as 519 from "519M": human-readable df, the unit is dropped;disk: /System/Volumes/iSCPreboot free read as 519 from "519M": human-readable df, the unit is dropped;disk: /System/Volumes/Hardware free read as 519 from "519M": human-readable df, the unit is dropped;disk: /System/Volumes/Data free read as 103 from "103G": human-readable df, the unit is dropped;disk: /System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_Understanding/purpose_auto/c10eb90af2d4996616c3cd0f6bac0833eb4925fa.asset/.AssetData free read as 22 from "22M": human-readable df, the unit is dropped;disk: /System/Library/AssetsV2/com_apple_MobileAsset_PKITrustStore/purpose_auto/6dd55b0d06633a00de6f57ccb910a66a5ba2409a.asset/.AssetData free read as 3150 from "3150k": human-readable df, the unit is dropped;disk: the server read no metrics for /System/Volumes/Data/home |
| macOS | inode | ❌ macos-latest: green: inode: the server read no metrics for /System/Volumes/Data/home |
| FreeBSD | disk | ❌ freebsd: green: disk: / free read as 193 from "193G": human-readable df, the unit is dropped;disk: /dev free read as 1 from "1.0k": human-readable df, the unit is dropped;disk: /boot/efi free read as 33 from "33M": human-readable df, the unit is dropped |
| FreeBSD | memory | ❌ freebsd: yellow: memory: impossible values: used -5715M of 0M |
| NetBSD | memory | ❌ netbsd: no memory status, though the client sent data |
| OpenBSD | memory | ❌ openbsd: no memory status, though the client sent data |
| Solaris | memory | ❌ solaris-11.4: no memory status, though the client sent data |

### the server's own stages — normalize once, then filter and judge

Read in xymond/ at dc22fa9 (written by hand: re-read when XYMON_SHA moves past it).
The intended server is (1) parse each section once into metrics, (2) apply IGNORE
and thresholds to those metrics, (3) let the status and the graphs read the same
metrics. Today:

1. **No normalize stage.** unix_disk_report()/unix_inode_report() read the mount, look
   up its rules (IGNORE included), read the values and judge, row by row in one pass;
   the values are kept nowhere and sent nowhere (the status is the df text pasted
   back; only --debug prints them).
2. **Two parsers for one section.** xymond_client reads [df] by header name for the
   status; xymond_rrd (rrd/do_disk.c) reads it again by column position for the graphs.
3. **Units are not normalized.** atol() reads "193G" as 193: a human-readable df
   (FreeBSD's -H, macOS's -P -H) gives a free value without its unit, so absolute
   thresholds (DISK /x 1024U) and the graphed used value are wrong there.
4. **A malformed row vanishes silently.** A row shorter than its header has no mount
   column, so the row is skipped: no metric, no status line, no warning.
5. **Memory is read, not computed, on the BSDs and HP-UX:** the server takes the
   Total:/Free: the client computed; it cannot read the native sysctl or vmstat -s.

Change: one parse per section into records (mount, type from [mount], size, used,
free in one unit, %), checked for shape (a malformed row is reported, not skipped);
then IGNORE and thresholds on the records; status and graphs both from them.
