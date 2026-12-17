---
title: Browse the downloadable font catalog
framework: FontServices
blurb: Apple ships hundreds of extra fonts as on-demand downloads. FontServices lists them with names, languages and download sizes, without installing anything.
area: graphics-display
tested: 27.2.1
status: works
sample: FontServices/main.m
sideEffects: None. The sample reads catalog metadata. It installs no fonts.
---

Not every font macOS can use is on disk. Many, especially CJK and regional-script fonts, are MobileAsset downloads that come in when needed. FontServices is the small framework that knows that catalog. Its 14 symbols include `FSGetAllFontAssets`, which returns one object per downloadable asset, and `FSInstallAssets`, which installs them. The sample uses only the read side.

## How it works

`FSGetAllFontAssets` takes no arguments and returns an `NSArray` of `MAAsset` objects. An `MAAsset` is MobileAsset's catalog entry class. Its `attributes` dictionary has the details, so `[asset valueForKey:@"attributes"]` gives you a plain `NSDictionary`.

```objc
void *h = dlopen("/System/Library/PrivateFrameworks/FontServices.framework/FontServices", RTLD_NOW);
NSArray *(*getAllFontAssets)(void) = dlsym(h, "FSGetAllFontAssets");
NSString *fontInfoKey = *(NSString *const *)dlsym(h, "kFSFontAssetFontInfoKey");   // "FontInfo4"

for (id asset in getAllFontAssets()) {
  NSDictionary *attributes = [asset valueForKey:@"attributes"];
  for (NSDictionary *info in attributes[fontInfoKey]) {
    NSLog(@"%@ %@ %@", info[@"FontFamilyName"], info[@"FontStyleName"], info[@"PostScriptFontName"]);
  }
}
```

The `kFSFont…` constants are exported variables holding strings, so read them with a pointer dereference as above. Their values were `FontInfo4` (`kFSFontAssetFontInfoKey`), `PostScriptFontName` (`kFSFontAssetPostScriptFontNameKey`), `_CompatibilityVersion` (`kFSFontAssetCompatibilityVersionKey`) and `com.apple.MobileAsset.Font8` (`kFSFontAssetType`).

Each asset is a bundle of one or more fonts, which is why the counts differ (hundreds of assets, over a thousand fonts). The attributes seen on an asset:

| Key | Meaning |
| --- | --- |
| `FontInfo4` | Array with one dictionary per font: `FontFamilyName`, `FontStyleName`, `PostScriptFontName`, `DisplayNames` and `LocalizedFamilyNames` by language, `LocalizedStyleNames`, `PlatformDelivery` |
| `FontDesignLanguages` | Language tags the fonts are designed for, such as `zh-Hans` |
| `FontCompatibilityVersions` | Which compatibility version the asset targets (the first one seen had version 5) |
| `Prerequisite` | Tags such as `CJK` or `ja` |
| `_DownloadSize`, `_UnarchivedSize` | Bytes to download and bytes on disk |

The call came back in about a fifth of a second. Whether the MobileAsset daemon contacts the network behind it wasn't checked. The assets' download URLs are in the attributes too; the sample doesn't use them.

## Calls worth knowing

| Call | What it did |
| --- | --- |
| `FSGetAllFontAssets` | No arguments. Returns the `NSArray` described above. |
| `FSGetMaxSupportedFontAssetCompatibilityVersion` | No arguments, returns an integer (6 in the test run). |
| `FontServicesVersionString` | A string variable, an SCCS-style `@(#)PROGRAM:FontServices  PROJECT:FontServices-1` line. |
| `FSIsAssetInstalled` | Takes one argument. Given each `MAAsset` it returned 0 for all of them; given a PostScript name it also returned 0. Core Text could already see some of the catalog's fonts, so 0 doesn't mean "not on this Mac". What it does measure wasn't worked out. |
| `FSInstallAssets`, `FSRefreshObsoleteAssets`, `FSIterateFontAssets` | Described from their names. Not called: installing changes the system. |

## Example output

```
asset type: com.apple.MobileAsset.Font8
max supported compatibility version: <n>
assets: <n>
fonts: <n> in <n> families
design languages: <n> distinct tags
download size: <n> MB, unpacked: <n> MB

largest downloads:
  <family>      <postscript name>      <n> MB  (<n> fonts)
  ...
```

## Caveats

- **This is the catalog, not what's installed.** The array contained fonts that Core Text can already see on the test Mac, so it can't tell you which downloads you still need. `FSIsAssetInstalled` didn't help (see the table). Don't look fonts up by name with `CTFontCreateWithName` to find out: a loop doing that over the whole catalog had not finished after 60 seconds in testing (cause not isolated), so avoid it.
- **The catalog comes from MobileAsset's cached metadata.** A Mac that has never fetched it may return an empty array; the sample's expect rule treats that as a warning.
- **The `FontInfo4` key and the `Font8` asset type carry version numbers.** They are likely to change, so read them from the exported constants, as above, instead of hard-coding the strings.
- **Order isn't meaningful.** Sort the array yourself.
