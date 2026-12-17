---
title: Get the Mac's friendly name, chip and memory
framework: AppleSystemInfo
blurb: The friendly strings "About This Mac" shows for the model, chip and memory, without parsing sysctl.
area: system-services
tested: 27.2.1
status: works
sample: AppleSystemInfo/main.swift
sideEffects: None.
---

`sysctl hw.model` gives you `Mac16,12`. AppleSystemInfo gives you the marketing name and nicely formatted descriptions that **About This Mac** uses. It's a small framework of plain C functions that return `CFString`s.

## Calls worth knowing

| Call | Returns |
| --- | --- |
| `ASI_CopyComputerModelName(false)` | Marketing name, e.g. "MacBook Air" |
| `ASI_CopyComputerModelName(true)` | Model identifier, e.g. "Mac16,12" |
| `ASI_CopyCPUKind()` | Chip name, e.g. "Apple M4" |
| `ASI_CopyCurrentRAMDescription()` | Memory, e.g. "16 GB" |
| `ASI_PhysicalMemorySize()` | Memory in bytes, as a 64-bit integer |

## Example output

```
marketing name: <e.g. MacBook Air>
model identifier: <e.g. Mac16,12>
chip: <e.g. Apple M4>
memory: <e.g. 16 GB> (<bytes> bytes)
```

## Caveats

Several neighbouring functions, such as `ASI_CopyCPUDescription`, take arguments this guide hasn't worked out, and they crash when called with none. Stick to the ones above. The framework can also return the serial number. Keep that out of anything you log or share.
