---
title: Check whether the Mac is locked
framework: MobileKeyBag
blurb: The data-protection lock state, which tells you if the Mac is locked, unlocked, or has been unlocked since boot.
area: security-privacy
tested: 27.2.1
status: works
sample: MobileKeyBag/main.c
sideEffects: None.
---

MobileKeyBag manages the keys that protect data at rest, and it came to the Mac from iOS. Its lock-state call is a reliable way for a background agent to tell whether the user is at a locked screen. There's no clean public API for that.

## Calls worth knowing

| Call | Returns |
| --- | --- |
| `MKBGetDeviceLockState(NULL)` | `0` unlocked, `1` locked, `2` locking, `3` no passcode set |
| `MKBDeviceUnlockedSinceBoot()` | Whether the user has logged in at least once since boot |
| `MKBDeviceSupportsContentProtection()` | Whether data-protection classes are in use |

## Example output

```
lock state: 0 (unlocked)
unlocked since boot: yes
content protection: yes
```

## Caveats

Everything else in this framework, such as changing passcodes, escrow and FileVault key handling, needs entitlements and isn't something to experiment with.
