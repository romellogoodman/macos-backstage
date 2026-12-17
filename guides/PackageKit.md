---
title: List installed packages
framework: PackageKit
blurb: Every .pkg ever installed on the volume: its ID, version, install date, and which process installed it.
area: files-storage
tested: 27.2.1
status: works
sample: PackageKit/main.m
sideEffects: None.
---

`pkgutil --pkgs` lists package receipts. PackageKit is the framework `pkgutil` and Installer are built on, and `PKReceipt` gives you the same data as objects.

## How it works

```objc
NSArray *receipts = [PKReceipt receiptsOnVolumeAtPath:@"/"];
```

Each receipt has `packageIdentifier`, `packageVersion`, `installDate`, `installPrefixPath` and `installProcessName`. The last one shows whether a package came from `softwareupdated`, the App Store or Installer.

## Example output

```
<n> receipts
2026-12-14  com.example.pkg.SomeApp                     1.2.0 (via installer)
2026-11-22  com.apple.pkg.XProtectPayloads_10_15.<n>   <version> (via softwareupdated)
…
```

## Going further

Each receipt points to a `.bom` file listing every file the package installed. [Bom](/frameworks/Bom/) reads those.
