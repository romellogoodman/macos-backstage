---
title: Turn addresses into function names
framework: CoreSymbolication
blurb: Symbolicate any address in a process you can inspect. It powers sample, spindump and Instruments.
area: developer-diagnostics
tested: 27.2.1
status: works
sample: CoreSymbolication/main.c
sideEffects: None.
---

CoreSymbolication maps addresses back to function names, files and line numbers. Profilers, crash reporters and `sample` all use it. If you're writing a sampling profiler, a debugger extension or your own crash handler, it saves you from parsing Mach-O symbol tables yourself.

## How it works

Every object is a `CSTypeRef`, a struct of two pointers passed by value.

1. `CSSymbolicatorCreateWithPid(pid)` builds a symbolicator for a process (your own needs no extra permissions).
2. `CSSymbolicatorGetSymbolWithAddressAtTime(symbolicator, address, kCSNow)` returns the symbol containing an address.
3. `CSSymbolGetName` and `CSSymbolOwnerGetName(CSSymbolGetSymbolOwner(symbol))` give you the function name and the binary it lives in.
4. Free the symbolicator with `CSRelease` when you're done.

## Example output

```
0x100ad45b0  hello_backstage          in symbolicate
0x18754ad7c  printf                   in libsystem_c.dylib
0x1873d9b1c  dlopen                   in libdyld.dylib
0x100ad45bc  main                     in symbolicate
```

## Caveats

Symbolicating *other* processes needs the right to inspect them. In practice that means running as root, or the target allowing debugging. `CSSymbolicatorCreateWithPathAndArchitecture` looks like the way to symbolicate a binary on disk without running it (described from its name; not tested here). Source line info (`CSSourceInfo…`) only exists if the binary has debug symbols.
