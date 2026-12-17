---
title: Read and set display brightness
framework: DisplayServices
blurb: The brightness slider's own API, for built-in displays and Apple's external displays.
area: graphics-display
tested: 27.2.1
status: works
sample: DisplayServices/main.swift
sideEffects: None. The sample only reads. DisplayServicesSetBrightness changes the screen for real.
---

DisplayServices is the API behind the brightness keys and the Control Center slider. It works on the built-in display and on Apple displays such as the Studio Display. Third-party monitors use DDC/CI instead, which this framework doesn't do.

## How it works

Call each function with a `CGDirectDisplayID` (for example `CGMainDisplayID()`). Brightness is a `Float` from 0 to 1.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `DisplayServicesCanChangeBrightness(display)` | Whether this display's brightness can be controlled |
| `DisplayServicesGetBrightness(display, &level)` | Read brightness (returns 0 on success) |
| `DisplayServicesSetBrightness(display, level)` | Set brightness immediately |
| `DisplayServicesSetBrightnessSmooth(display, level)` | Set brightness with the system fade |
| `DisplayServicesRegisterForBrightnessChangeNotifications` | Get called when the user changes it |

## Example output

```
can change brightness: true
brightness: 0.52 (error 0)
```

## Caveats

Auto-brightness keeps adjusting the screen, so a value you set may drift. Turn it off in System Settings if you need a fixed level.
