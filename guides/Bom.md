---
title: Read a package's bill of materials
framework: Bom
blurb: List every file an installer package put on disk, with its size, using the format behind lsbom.
area: files-storage
tested: 27.2.1
status: works
sample: Bom/main.c
sideEffects: None. The sample opens the file read-only.
---

A "bill of materials" (`.bom`) file is the manifest inside every installer package and receipt. `lsbom` and `mkbom` are thin wrappers around the Bom framework. Calling it yourself lets you check what a package installed, add up its size on disk, or write an uninstaller.

## How it works

1. `BOMBomOpen(path, 0)` opens a `.bom` file (`0` means read-only).
2. `BOMBomEnumeratorNew(bom, NULL)` and repeated calls to `BOMBomEnumeratorNext` walk every entry.
3. For each entry, `BOMFSObjectPathName`, `BOMFSObjectSize` and `BOMFSObjectType` give you the path, the size, and whether it's a file (`1`), a folder (`2`) or a link (`3`).

Receipts live in `/var/db/receipts/*.bom`. To find the right one, use [PackageKit](/frameworks/PackageKit/).

## Example output

```
  ./Applications/Example.app/Contents/Info.plist
  ./Applications/Example.app/Contents/MacOS/Example
  …
/var/db/receipts/com.example.pkg.Example.bom: <n> files, <size> MB
```

## Caveats

The paths are relative to the package's install location (usually `/`). Files may have changed or been deleted since installation; the `.bom` records what was installed, not what is on disk now.
