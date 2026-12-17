---
title: Render any icon to a PNG
framework: IconServices
blurb: The service behind every icon in Finder and the Dock. Give it a bundle identifier, an app path or a file type and it hands back a bitmap at the size you ask for.
area: graphics-display
tested: 27.2.1
status: works
sample: IconServices/main.m
sideEffects: Writes about a dozen small PNG files to /private/tmp/backstage-iconservices. Nothing else is touched.
---

IconServices is what draws icons for Finder, the Dock, Spotlight and Quick Look. It knows about app icons, document icons by file type, folder icons, the generic fallbacks, and the dark-mode variants. Public API (`NSWorkspace.icon(forFile:)`) gets you an `NSImage` with several sizes; this framework lets you ask for one specific size, scale and appearance and get a `CGImage` back.

## How it works

An icon is an `ISIcon`. You pick the subclass that matches what you know:

| You have | Use |
| --- | --- |
| A bundle identifier | `ISBundleIdentifierIcon` with `-initWithBundleIdentifier:` |
| An `.app` or other bundle on disk | `ISBundleIcon` with `-initWithBundleURL:` |
| A type identifier such as `public.png` | `ISTypeIcon` with `-initWithType:` |
| Nothing at all | `+genericDocumentIcon`, `+genericApplicationIcon` on `ISIcon` |

You describe what you want with an `ISImageDescriptor`: `-initWithSize:scale:` takes points and a scale, so 64 pt at scale 2 is a 128 px image. `-setAppearance:` picks the variant.

Then ask the icon for the image. **Use the asynchronous call.**

```objc
[icon getCGImageForImageDescriptor:descriptor completion:^(CGImageRef image) {
  // image is exactly the requested pixel size
}];
```

The synchronous `-imageForDescriptor:` and `-CGImageForDescriptor:` exist too, but in testing they often returned a grey dashed placeholder square instead of the icon. The real image is rendered by a system service; the synchronous call returns whatever is ready right now. For Finder at 16 pt and at 512 pt@2x the synchronous call gave a placeholder every time, even after waiting two seconds. The asynchronous call gave the real icon for every size tried, and calling it also made the synchronous call return the real image afterwards.

The sample waits on a semaphore for the completion block, writes each image as a PNG, and prints its pixel size, how much of the canvas is opaque and the mean colour of the opaque pixels. The mean colour is there so that a blank or placeholder result shows up in the numbers, not just in the picture.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `-initWithSize:scale:` on `ISImageDescriptor` | Describe the size in points and the scale |
| `-setAppearance:` on `ISImageDescriptor` | In testing, 0 was the default look and 1 gave the dark-mode icon; 2 looked the same as 0 |
| `-getCGImageForImageDescriptor:completion:` on `ISIcon` | Render and wait for the real image (tested) |
| `-imageForDescriptor:` on `ISIcon` | Synchronous; often a placeholder (tested) |
| `-initWithBundleIdentifier:` on `ISBundleIdentifierIcon` | Icon for an app by identifier (tested) |
| `-initWithBundleURL:` on `ISBundleIcon` | Icon for a bundle at a path (tested) |
| `-initWithType:` on `ISTypeIcon` | Icon for a file type (tested) |
| `+genericDocumentIcon`, `+genericApplicationIcon` on `ISIcon` | The fallback icons (tested) |
| `-setTintColor:`, `-setShape:`, `-setBackground:` on `ISImageDescriptor` | Described from their names; not run |

## Example output

```
finder-by-bundle-id    256x256 px, opaque  74%, mean rgb ( <r>,<g>,<b>)
safari-by-app-url      256x256 px, opaque  74%, mean rgb ( <r>,<g>,<b>)
type-png               256x256 px, opaque  61%, mean rgb ( <r>,<g>,<b>)
type-pdf               256x256 px, opaque  61%, mean rgb ( <r>,<g>,<b>)
generic-document       256x256 px, opaque  63%, mean rgb ( <r>,<g>,<b>)
generic-application    256x256 px, opaque  69%, mean rgb ( <r>,<g>,<b>)
finder-16pt-1x         16x16 px, opaque  98%, mean rgb ( <r>,<g>,<b>)
finder-512pt-2x        1024x1024 px, opaque  70%, mean rgb ( <r>,<g>,<b>)
finder-appearance-0    256x256 px, opaque  74%, mean rgb ( <r>,<g>,<b>)
finder-appearance-1    256x256 px, opaque  74%, mean rgb ( <dark>,<dark>,<dark>)
unknown-bundle-id      256x256 px, opaque  69%, mean rgb ( <r>,<g>,<b>)
wrote PNGs to /private/tmp/backstage-iconservices
```

Looking at the PNGs: the Finder icon is the blue face, the dark appearance is the same face on a near-black tile, and the PNG and PDF type icons are page icons with the type's label.

## Caveats

- An unknown bundle identifier doesn't fail. In testing it returned the generic application icon, with the same mean colour as `+genericApplicationIcon`. Check the identifier yourself first if you need to tell the difference.
- The returned image is 16-bit floating point in an extended sRGB colour space. The sample redraws it into an 8-bit sRGB bitmap before measuring or saving.
- The sample hard-codes `/Applications/Safari.app` for the bundle-URL case. If that path is missing on your Mac, that line shows a fallback icon.
- Appearance values other than 0 and 1 were not explored beyond the tests above.
