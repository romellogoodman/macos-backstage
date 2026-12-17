---
title: List disks and volumes without diskutil
framework: StorageKit
blurb: The library under Disk Utility. Ask SKManager for every disk, container and volume, with role, size, free space and whether it's internal.
area: files-storage
tested: 27.2.1
status: works
sample: StorageKit/main.m
sideEffects: None. Only property getters are called.
---

StorageKit is what Disk Utility is built on. It models everything `diskutil list` shows as objects: whole disks, APFS containers, APFS volumes, snapshots and mounted disk images. This guide only covers reading them.

**StorageKit also has methods that erase, resize, mount, unmount, eject, repair and bless disks** (for example `eraseHandlingProgress:withCompletionHandler:`, `resizeToSize:completionBlock:` and `ejectWithError:`). The sample calls none of them, and you shouldn't call them on a disk you care about without knowing exactly what they do. They were not run.

## How it works

1. `dlopen` the framework and get the manager with `+[SKManager syncSharedManager]`.
2. `allDisks` returns every known disk. `visibleDisks` returns the ones Disk Utility would show as volumes.
3. Read properties on each `SKDisk`: `diskIdentifier`, `role`, `type`, `isInternal`, `isSolidState`, `protocol`, `mountPoint`, `totalSpace`, `freeSpace`.

`syncSharedManager` matters. Calling plain `+sharedManager` and reading `allDisks` straight away returned an empty array here, and still did after waiting 3 seconds in a run loop. `syncSharedManager` returned the full list on the first call.

## What the objects look like

The disks come back as subclasses: `SKDisk` for whole physical disks, `SKAPFSContainerDisk`, `SKAPFSStoreDisk` (the physical store inside a container), `SKAPFSDisk` (a volume) and `SKAPFSSnapshotDisk`. Roles are strings with a `kSKDiskRole` prefix, such as `MacSystem`, `MacData`, `Recovery`, `Booter`, `VirtualMemory`. The type of an APFS volume is `kSKDiskTypeAPFSLV`.

## Checking the numbers

For each visible volume with a mount point, the sample calls `statfs(2)` and compares `f_blocks × f_bsize` with `totalSpace`. They were equal for every mounted volume. A volume that isn't mounted at its own path (the system volume) has no mount point and is reported as such. Its free space read 0.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `SKManager` `+syncSharedManager` | Shared manager, with the disk list already loaded |
| `allDisks` / `visibleDisks` | Every disk / the ones shown as volumes |
| `diskForBSDname:` | Look one up by identifier such as `disk1s1` (not run) |
| `SKDisk` `diskIdentifier`, `role`, `type`, `protocol` | What the disk is |
| `SKDisk` `isInternal`, `isSolidState`, `isWholeDisk` | Flags |
| `SKDisk` `totalSpace`, `freeSpace` | Sizes in bytes |
| `SKDisk` `mountPoint`, `filesystemType` | Where it's mounted and the filesystem type string |

## Example output

```
disks: <n> known, <n> visible
  SKAPFSContainerDisk    <n>
  SKAPFSDisk             <n>
  SKAPFSSnapshotDisk     <n>
  SKAPFSStoreDisk        <n>
  SKDisk                 <n>
id        role           location  ssd  protocol         total GB    free GB  statfs
<id>      MacData        internal  yes  <protocol>        <size>     <size>   total matches
<id>      MacSystem      internal  yes  <protocol>        <size>     <size>   no mount point
statfs cross-check: <n> of <n> mounted volumes have total size equal to statfs
```

## Caveats

- Mounted disk images show up as volumes too, with `protocol` `Disk Image` and `isInternal` false.
- For APFS volumes, `totalSpace` matched the `statfs` total, which was the same number for the system and data volumes of one container: it is the container's size, not a per-volume quota. What `freeSpace` means exactly wasn't checked.
- StorageKit talks to a system daemon. If the list comes back empty, check that you used `syncSharedManager`.
- `DiskManagement` is a separate framework with a similar purpose (`DMManager`). It wasn't tested here.
