---
title: Describe a process like a crash report does
framework: Symbolication
blurb: The VMU classes behind leaks, vmmap and heap can describe a process: name, path, architecture, memory footprint and a crash-report-style header. Scanning the heap of your own process, though, hangs.
area: developer-diagnostics
tested: 27.2.1
status: limited
sample: Symbolication/main.m
sideEffects: None. The sample only reads its own process.
---

Symbolication is the Objective-C layer on top of [CoreSymbolication](/frameworks/CoreSymbolication/), and the tools `leaks`, `heap`, `vmmap` and `sample` all link against it (checked with `otool -L`). Its classes all start with `VMU` (Virtual Memory Utilities): memory regions, malloc zones, object graphs, stack logs. The interesting ones (`VMUTaskMemoryScanner`, `VMUProcessObjectGraph`, `VMULeakDetector`) scan another process's memory. What worked from a plain command-line tool was the light end: describing your own process.

## How it works

`VMUProcessDescription` takes a pid or a Mach task port. Pass `0` and `mach_task_self()` to describe the current process:

```objc
VMUProcessDescription *d = [[NSClassFromString(@"VMUProcessDescription") alloc]
    initWithPid:0 orTask:mach_task_self()];
(void)[d description];   // fills in the footprint and header fields
NSLog(@"%@ pid %d, footprint %llu bytes", d.processName, d.pid, d.physicalFootprint);
```

**Call `description` (or build the header) before reading `physicalFootprint`.** On a fresh object it read `0`. After `description`, it matched the kernel's `phys_footprint` from `task_info(TASK_VM_INFO)`, and a second description taken after touching 64 MB of new memory was 65 MB higher.

`VMUProcInfo` is the simpler view. `+getProcessIds` returned an `NSArray` of pids and included the sample's own pid. `-initWithPid:` then gives `name`, `ppid`, `isRunning` and `isMachO` for it, all of which matched `getppid()` and the process name.

## Calls worth knowing

| Call | What it did |
| --- | --- |
| `-[VMUProcessDescription initWithPid:orTask:]` | With `0` and `mach_task_self()`, describes the current process. |
| `-[VMUProcessDescription processName]`, `executablePath`, `pid`, `parentPid` | All matched the real values. |
| `-[VMUProcessDescription is64Bit]`, `isTranslated` | Architecture flags. |
| `-[VMUProcessDescription physicalFootprint]`, `physicalFootprintPeak` | Bytes. Zero until `description` has been called. |
| `-[VMUProcessDescription processDescriptionHeader]` | The top of a crash report. The lines seen were `Process`, `Path`, `Load Address`, `Identifier`, `Version`, `Code Type`, `Platform`, `Parent Process` and `Target Type`. |
| `+[VMUProcInfo getProcessIds]` | Pids of running processes. |
| `-[VMUProcInfo initWithPid:]`, `name`, `ppid`, `isRunning`, `isMachO` | Per-pid facts. |
| `-[VMUVMRegion description]`, `-[VMUTaskMemoryScanner addAllNodesFromTaskWithError:]`, `-[VMUHeapAndVMAggregator enumerateHeapAndVMSortedBy:withBlock:]` | Described from their names: memory regions, a heap walk, per-zone totals. Not run; see below. |

## Example output

```
name: <process name>
pid matches getpid(): yes
parent pid matches getppid(): yes
64-bit: yes, translated: no
executable path ends with the binary name: yes
footprint grew by 65 MB after touching 64 MB: plausible
footprint within 1 MB of task_info(TASK_VM_INFO): yes
peak >= current: yes

header keys:
  Process
  Path
  Load Address
  ...

running processes: more than 10
this process is in the list: yes
VMUProcInfo for self: name matches=yes ppid matches=yes running=yes machO=yes
```

## Caveats

- **Scanning your own process's memory didn't work.** Every variant tried either hung or failed, which is why this guide is marked limited:
  - `-[VMUTaskMemoryScanner initWithSelfTaskAndOptions:]` hung. A stack sample showed the main thread blocked inside `dlopen`, waiting for a dyld notification that never came back, while loading Swift reflection support.
  - `-[VMUTaskMemoryScanner initWithTask:]` with `mach_task_self()` logged `Illegal attempt to scan memory of mach_task_self()` and the process then crashed with a segmentation fault.
  - `-[VMUProcessDescription initWithTask:getBinariesList:]` with `YES` hung, and `-[VMUTask initWithTask:]` with your own task port printed repeating "try" lines and didn't return within two minutes.
  - `-[VMUProcessDescription initWithPid:orTask:]` with your pid and a `0` task crashed.
  
  The symbol names suggest the tools work on a snapshot of the target (`VMUTask` has `isCorpse` and `createAnalysisTaskWithOptions:timeLimitInSeconds:outTargetIsAncestor:forkCorpseRetryTime:error:`), but that wasn't tried. Scanning another process needs the right to inspect it, and that wasn't tried either.
- **`binaryImages` came back empty** on a description made with `initWithPid:orTask:`.
- **`header keys` is shown instead of values** because the values (path, parent, launch time, OS version) describe the machine and the run.
