---
title: Finder's model of files and tags
framework: DesktopServicesPriv
blurb: The layer Finder itself is built on. Ask it how Finder names and classifies a path, and decode Finder tag colours.
area: files-storage
tested: 27.2.1
status: works
sample: DesktopServicesPriv/main.m
sideEffects: Creates a scratch folder under /private/tmp with one file and one subfolder, writes a tag attribute on the file, then deletes the folder.
---

DesktopServicesPriv is the large framework under Finder: its file nodes, its copy and trash operations, its sidebar, iCloud Drive handling and Finder tags. It has 91 classes and nearly 400 C functions. The sample exercises two small, safe corners: `FINode` (how Finder describes one path) and `FITag` (a Finder tag).

## FINode: what Finder calls a path

`+fiNodeFromURL:` on `FINode` takes an `NSURL` and returns a node. The sample asks three questions of it:

```objc
id node = [FINode fiNodeFromURL:[NSURL fileURLWithPath:@"/System/Applications/Calculator.app"]];
[node displayName];     // @"Calculator"  (Finder hides the .app)
[node typeIdentifier];  // @"com.apple.application-bundle"
[node isPackage];       // YES
```

| Path | `displayName` | `typeIdentifier` | `isFolder` | `isPackage` |
| --- | --- | --- | --- | --- |
| a `.txt` file | `note.txt` | `public.plain-text` | no | no |
| a plain folder | `folder` | `public.folder` | yes | no |
| an `.app` bundle | name without `.app` | `com.apple.application-bundle` | no | yes |

`-isValid` was yes for all three. The `FINode` is Finder's own object, so it shows names the way a Finder window does, not the way the file system stores them.

**Don't call `+start` on `FINode`.** In testing it killed the process immediately (exit 134) with no message. The class methods and node lookups worked without it.

## FITag: Finder tags

A tag is a name and a small colour index. `-initWithName:color:` builds one. The class's `-description` spells out the colour:

| Index | Colour |
| --- | --- |
| 0 | None |
| 1 | Gray |
| 2 | Green |
| 3 | Purple |
| 4 | Blue |
| 5 | Yellow |
| 6 | Red |
| 7 | Orange |

Index 8 also came back as Orange (the sample doesn't go beyond 8). The sample uses the same numbering when it writes a tag attribute (`com.apple.metadata:_kMDItemUserTags`, value `Red\n6`, the commonly documented format), and `6` is Red here too.

`-toDictionary` gives `TagColor` and `TagName` (the colour as a 2-byte `NSData`) and `-cloudDictionary` gives the short form `l` and `n` used for iCloud sync. `+tagFromDictionary:` rebuilds an equal tag from the first one, and `-isEqualToTag:` confirmed it. The key names are also exported as `kFinderTagColorKey` and `kFinderTagNameKey`.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `+fiNodeFromURL:` on `FINode` | Node for a URL (tested) |
| `-displayName`, `-typeIdentifier`, `-isFolder`, `-isPackage`, `-isValid` on `FINode` | Finder's description of the path (tested) |
| `-initWithName:color:` on `FITag` | Make a tag (tested) |
| `-toDictionary`, `-cloudDictionary`, `+tagFromDictionary:` on `FITag` | Serialise and rebuild (tested) |
| `-fiTags` on `FINode` | Tags on a node; returned nil in testing (see below) |
| `+colorForTagName:` on `FIAllTagsNode` | Colour for a tag name; returned 0 for "Red", "Orange" and "Blue" (not understood) |
| `DSQuarantine`, `FICopyOperation`, `FIMoveToTrashOperation` | Described from their names; **not run** — they change files |

## Example output

```
file      displayName=note.txt type=public.plain-text folder=no package=no valid=yes
folder    displayName=folder type=public.folder folder=yes package=no valid=yes
package   displayName=<app name> type=com.apple.application-bundle folder=no package=yes valid=yes
tag xattr written: yes, -fiTags returns: nil

tag colours:
  0 -> None
  ...
  6 -> Red
  7 -> Orange
  8 -> Orange

toDictionary keys: TagColor, TagName
cloudDictionary keys: l, n
round trip equal: yes
```

## Caveats

- **`-fiTags` and `-tags` returned nil for a file that had a tag.** The sample writes the tag attribute `Red\n6` on its scratch file and then asks the node. The attribute was there (checked with `xattr`), but the node had nothing. A fresh node via `+fileSystemNodeFromURL:options:` and a one-second wait made no difference. Maybe the tags are filled in by an asynchronous load that needs Finder's run-time environment, but that is a guess. To read tags, use the public tag-names URL resource key instead.
- A tag's `-description` replaces the name with its first and last letter and the number of characters in between (`W{2}k` for "Work"). Don't expect to read names out of logs.
- `FINode` is documented here only for local files in `/private/tmp` and `/System`. iCloud Drive and provider nodes, which this framework mostly exists for, weren't tried.
