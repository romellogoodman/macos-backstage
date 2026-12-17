---
title: Look up SF Symbol names
framework: SFSymbols
blurb: The tables behind SF Symbols on the Mac. List every symbol name, search them, resolve renamed ones and find the filled variant, without installing the SF Symbols app.
area: graphics-display
tested: 27.2.1
status: works
sample: SFSymbols/main.m
sideEffects: None. The sample only reads.
---

Every `NSImage(systemSymbolName:)` call and every SwiftUI `Image(systemName:)` looks a name up in a table. SFSymbols is the private framework that owns the tables, and it exports them as plain Foundation objects. That gets you the complete list of names on the Mac you're running on, which is the answer to "does this symbol exist on the OS I'm targeting?".

## How it works

`SFSymbolsVersionString` and `SFSymbolsVersionNumber` are exported data symbols, not functions: a C string and a double. The tables are exported Foundation objects. Either way you `dlsym` the name and dereference the pointer:

```objc
NSArray *names = *(__unsafe_unretained NSArray **)dlsym(fw, "kCoreGlyphsSymbolOrder");
```

| Export | What it held |
| --- | --- |
| `kCoreGlyphsSymbolOrder` | Array of public symbol names (the table is called symbol order) |
| `kCoreGlyphsPrivateSymbolOrder` | Array of private symbol names; many are UUID-style identifiers |
| `kCoreGlyphsNameAliases` | Dictionary from an old name to its current name |
| `kCoreGlyphsNoFillToFill` | Dictionary from a name to its `.fill` variant |
| `kCoreGlyphsNameToBundleType` | Dictionary from every name to 0 (public) or 1 (private) |

The array of public names also lists the per-language variants, such as `0.circle.ar` (Arabic numerals) and `battery.100percent.bolt.rtl`. The sample filters those out when searching.

To check whether a name is real, use `SFSSymbolAssetInfo`:

```objc
id info = [SFSSymbolAssetInfo infoForName:@"battery.100" allowsPrivate:NO locale:nil];
[info name]; // @"battery.100percent"  (the alias was resolved)
```

An unknown name returns nil. `-bundle` returns the `NSBundle` that holds the artwork; `SFSCoreGlyphsBundle` has `+public` and `+private` class methods for the two bundles, `CoreGlyphs.bundle` and `CoreGlyphsPrivate.bundle`.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `SFSymbolsVersionNumber` | A double; it matched the number in the version string's `CoreGlyphs-<n>` project name |
| `SFSymbolsVersionString` | The same as a C string, with the project name |
| `kCoreGlyphsSymbolOrder` | All public names |
| `kCoreGlyphsNameAliases` | Renamed symbols |
| `kCoreGlyphsNoFillToFill` | Outline name to filled name |
| `+infoForName:allowsPrivate:locale:` on `SFSSymbolAssetInfo` | Resolve a name or alias; nil if unknown |
| `-name`, `-bundle`, `-bundleType` on `SFSSymbolAssetInfo` | Resolved name, artwork bundle, and 0/1 for public/private |
| `+public`, `+private` on `SFSCoreGlyphsBundle` | The two glyph bundles |

## Example output

```
version string: @(#)PROGRAM:SFSymbols  PROJECT:CoreGlyphs-<n>
version number: <n>
public symbols (symbol order): <thousands>
private symbols: <about a thousand or two>
name aliases: <about a thousand>
no-fill to fill pairs: <thousands>
names in bundle-type table: <thousands>

names containing "wifi":
  externaldrive.badge.wifi
  ...
  ... <n> in total

lookups:
  star.fill    -> star.fill
  battery.100  -> battery.100percent
  nope.nope    -> (nil)
  fill variant of cloud.sun.rain: cloud.sun.rain.fill
aliases that resolve to their target: <n> of <n>

asset bundles: CoreGlyphs.bundle, CoreGlyphsPrivate.bundle
```

## Caveats

- The counts and names change with every macOS release. Treat the numbers above as shape, not as values to hard-code.
- `kCoreGlyphsNameAliases` has 1,016 non-localised entries on 27.2.1, and every one resolved to its target through `SFSSymbolAssetInfo` when the sample ran. The aliases dictionary also contains a few UUID-looking keys that point at real names.
- `-bundle` on the info object returns a bundle that is "not yet loaded"; the sample doesn't load it or read the artwork, so how to turn a name into a bitmap with this framework is untested. For that, use the public `NSImage` call.
- Private names (`allowsPrivate:YES`) were only used in the alias check. Being able to list a private symbol name doesn't mean you may ship it in an app.
