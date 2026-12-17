# server verdicts: xymond_client at dc22fa91a0ec2f99df385179962ba788b4e73fa7 on the committed clientlogs

| lane | disk | inode | memory | procs | ports | notes |
|---|---|---|---|---|---|---|
| alpine-3.18 | green | red | green | green | red | ports: any-socket (found 0, req. 1 or more) |
| alpine-3.20 | green | red | green | green | red | ports: any-socket (found 0, req. 1 or more) |
| busybox-1.36 | green | red | green | green | red | ports: any-socket (found 0, req. 1 or more) |
| debian-12 | green | red | green | green | green |  |
| fedora-41 | green | red | green | green | green |  |
| freebsd | green | green | green | green | green | disk: / free read as 193 from "193G": human-readable df, the unit is dropped; disk: /boot/efi free read as 33 from "33M": human-readable df, the unit is dropped |
| macos-latest | green | clear | green | green | green | disk: /System/Volumes/Data free read as 103 from "103G": human-readable df, the unit is dropped |
| netbsd | green | green | green | green | green |  |
| openbsd | green | green | green | green | green | memory: percentage out of range: -95%; memory: impossible values: used -1933M of 2031M |
| rockylinux-9 | green | red | green | green | green |  |
| solaris-11.4 | green | clear | green | green | green |  |
| ubuntu-24.04 | green | red | green | green | green |  |
