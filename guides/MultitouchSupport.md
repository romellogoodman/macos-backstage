---
title: Read raw finger data from the trackpad
framework: MultitouchSupport
blurb: Every finger on the trackpad, 100+ times a second, with position, size, pressure and angle.
area: input-accessibility
tested: 27.2.1
status: works
sample: MultitouchSupport/main.m
sideEffects: None. It reads touches while running and doesn't block normal clicks or gestures.
---

MultitouchSupport drives the trackpad and the Magic Mouse's touch surface. NSEvent only hands you finished gestures. This framework hands you the **raw contact frames**: one callback per frame, with an array describing every finger touching the surface.

Tools such as BetterTouchTool, and many trackpad-as-instrument experiments, are built on it.

## How it works

1. `MTDeviceCreateList()` returns every multitouch device (the built-in trackpad plus any Magic Trackpad or Magic Mouse).
2. `MTRegisterContactFrameCallback(device, callback)` registers a C function that receives `(device, touches, count, timestamp, frame)`.
3. `MTDeviceStart(device, 0)` starts the stream; `MTDeviceStop` ends it.

Each touch carries a normalized position (0–1 on both axes, origin bottom-left), velocity, size, angle and ellipse axes. The struct layout isn't published anywhere. The one in the sample comes from long-standing open-source projects and matched real data when the sample was tested.

## Example output

```
1 multitouch device(s)
  built-in: yes
frame 103:  finger 7 at (0.66, 0.23) size 1.57
frame 133:  finger 7 at (0.61, 0.27) size 1.62
<n> frames, up to <n> finger(s) at once
```

The framework also prints its own `*** Recognized … family` lines to standard error when it opens a device.

## Caveats

No permission prompt is needed. The callback runs on a private thread, so hop to the main thread before touching UI. If the struct layout ever changes, the fields will read as garbage rather than crash, so sanity-check positions stay within 0–1.
