---
title: Read Night Shift and keyboard backlight
framework: CoreBrightness
blurb: The engine behind Night Shift, True Tone, auto-brightness and the keyboard backlight.
area: graphics-display
tested: 27.2.1
status: works
sample: CoreBrightness/main.m
sideEffects: None. The sample only reads. The set… methods change real settings.
---

CoreBrightness controls the colour temperature and backlight settings. Two classes are worth knowing about:

- **`CBBlueLightClient`** controls Night Shift: whether it's on, its schedule, and its warmth (`getStrength:` / `setStrength:commit:`).
- **`KeyboardBrightnessClient`** controls keyboard backlights. Each keyboard has an ID; you can read and set its brightness and auto-brightness, and its idle-dim time.

## How it works

`getBlueLightStatus:` fills in a C struct. The layout in the sample comes from open-source Night Shift command-line tools: two flags, `active` and `enabled`, then the schedule mode, the custom hours, and some disable flags.

```objc
CBBlueLightClient *nightShift = [CBBlueLightClient new];
[nightShift getBlueLightStatus:&status];
[nightShift setEnabled:YES]; // turns Night Shift on
```

## Example output

```
Night Shift supported: yes
  enabled: <yes/no>, active now: <yes/no>, schedule: <off | sunset to sunrise | custom>
  custom hours: <hh:mm> to <hh:mm>, warmth: <0–1>
keyboard <id>: built-in yes, backlight <0–1>, auto <on/off>
```

## Caveats

What `active` and `enabled` mean exactly hasn't been confirmed against the Control Center toggle. In testing they disagreed (one yes, one no), so check on your own Mac before relying on either one. Keyboard IDs differ between machines; always get them from `copyKeyboardBacklightIDs`.
