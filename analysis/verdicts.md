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
| netbsd-10 | green | green | green | green | green |  |
| netbsd-9 | green | green | green | green | green |  |
| netbsd | green | green | green | green | green |  |
| openbsd | green | green | green | green | green | memory: percentage out of range: -135%; memory: impossible values: used -2749M of 2031M |
| rockylinux-9 | green | red | green | green | green |  |
| solaris-11.4 | green | clear | green | green | green |  |
| ubuntu-24.04 | green | red | green | green | green |  |

## native output: the same server on each lane's native copy (tools/native.sh)

| lane | disk | inode | memory | procs | ports | notes | replaced |
|---|---|---|---|---|---|---|---|
| alpine-3.18 | green | red | green | green | red | ports: any-socket (found 0, req. 1 or more) | [df] <- raw df; [inode] <- raw df -i; [ps] <- ps header as BusyBox prints it |
| alpine-3.20 | green | red | green | green | red | ports: any-socket (found 0, req. 1 or more) | [df] <- raw df; [inode] <- raw df -i; [ps] <- ps header as BusyBox prints it |
| busybox-1.36 | green | red | green | green | red | ports: any-socket (found 0, req. 1 or more) | [df] <- raw df; [inode] <- raw df -i; [ps] <- ps header as BusyBox prints it |
| debian-12 | green | red | green | green | green |  | [df] <- raw df; [inode] <- raw df -i |
| fedora-41 | green | red | green | green | green |  | [df] <- raw df; [inode] <- raw df -i |
| freebsd | green | green | yellow | green | green | memory: impossible values: used -5719M of 0M; disk: / free read as 193 from "193G": human-readable df, the unit is dropped; disk: /dev free read as 1 from "1.0k": human-readable df, the unit is dropped; disk: /boot/efi free read as 33 from "33M": human-readable df, the unit is dropped | [df] <- raw df; [inode] <- raw df -i; [ports] <- netstat -an, whole; [meminfo] <- native sysctl, not the helper |
| macos-latest | red | green | green | green | green | disk: / free read as 103 from "103G": human-readable df, the unit is dropped; disk: /dev free read as 0 from "0B": human-readable df, the unit is dropped; disk: /System/Volumes/VM free read as 103 from "103G": human-readable df, the unit is dropped; disk: /System/Volumes/Preboot free read as 103 from "103G": human-readable df, the unit is dropped; disk: /System/Volumes/Update free read as 103 from "103G": human-readable df, the unit is dropped; disk: /System/Volumes/xarts free read as 519 from "519M": human-readable df, the unit is dropped; disk: /System/Volumes/iSCPreboot free read as 519 from "519M": human-readable df, the unit is dropped; disk: /System/Volumes/Hardware free read as 519 from "519M": human-readable df, the unit is dropped; disk: /System/Volumes/Data free read as 103 from "103G": human-readable df, the unit is dropped; disk: /System/Library/AssetsV2/com_apple_MobileAsset_UAF_Siri_Understanding/purpose_auto/c10eb90af2d4996616c3cd0f6bac0833eb4925fa.asset/.AssetData free read as 22 from "22M": human-readable df, the unit is dropped; disk: /System/Library/AssetsV2/com_apple_MobileAsset_PKITrustStore/purpose_auto/6dd55b0d06633a00de6f57ccb910a66a5ba2409a.asset/.AssetData free read as 3150 from "3150k": human-readable df, the unit is dropped; disk: the server read no metrics for /System/Volumes/Data/home; inode: the server read no metrics for /System/Volumes/Data/home | [df] <- raw df; [inode] <- raw df -i; [ports] <- netstat -an, whole |
| netbsd-10 | red | green | none | green | green |  | [df] <- raw df; [inode] <- raw df -i; [ports] <- netstat -an, whole; [vmstat-s] <- vmstat -s; [sysctl] <- sysctl hw.physmem64, not the helper's [meminfo] |
| netbsd-9 | red | green | none | green | green |  | [df] <- raw df; [inode] <- raw df -i; [ports] <- netstat -an, whole; [vmstat-s] <- vmstat -s; [sysctl] <- sysctl hw.physmem64, not the helper's [meminfo] |
| netbsd | red | green | none | green | green |  | [df] <- raw df; [inode] <- raw df -i; [ports] <- netstat -an, whole; [vmstat-s] <- vmstat -s; [sysctl] <- sysctl hw.physmem64, not the helper's [meminfo] |
| openbsd | green | green | none | green | green |  | [df] <- raw df; [inode] <- raw df -i; [ports] <- netstat -an, whole; [meminfo] <- native vmstat -s, not the helper |
| rockylinux-9 | green | red | green | green | green |  | [df] <- raw df; [inode] <- raw df -i |
| solaris-11.4 | green | clear | none | green | green |  | [df] <- raw df; [ps] <- ps, unsorted; [memory] <- vmstat 1 2, whole |
| ubuntu-24.04 | green | red | green | green | green |  | [df] <- raw df; [inode] <- raw df -i |
