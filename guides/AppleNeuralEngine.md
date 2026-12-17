---
title: Inspect the Neural Engine
framework: AppleNeuralEngine
blurb: Whether this Mac has a Neural Engine, how many cores it has, and which generation it is.
area: ai-ml
tested: 27.2.1
status: works
sample: AppleNeuralEngine/main.m
sideEffects: None.
---

Core ML decides on its own whether to run a model on the Neural Engine (ANE). AppleNeuralEngine is the layer underneath, which compiles models for the ANE and talks to the `aned` daemon. Running models directly through it needs entitlements. Its `_ANEDeviceInfo` class, though, answers hardware questions for any process.

## Calls worth knowing

All of these are class methods on `_ANEDeviceInfo`.

| Method | Returns |
| --- | --- |
| `hasANE` | Whether there's a Neural Engine at all |
| `numANEs`, `numANECores` | Number of engines and total cores |
| `aneArchitectureType`, `aneSubType` | Internal generation codes, e.g. `h17g` |
| `isVirtualMachine` | Whether you're running in a VM, where there's no ANE |

## Example output

```
has ANE: yes
engines: <n>, cores: <n>
architecture: <code, e.g. h17g>, subtype: <code>
product: macOS <build>
virtual machine: no
```

## Caveats

The architecture codes are Apple's internal names. Map them to chip generations yourself. `productName` and `buildVersion` describe the OS, not the chip.
