---
title: Check privacy permissions without prompting
framework: TCC
blurb: Find out whether you already have Screen Recording, Accessibility, Camera and other permissions before you trigger the dialog.
area: security-privacy
tested: 27.2.1
status: works
sample: TCC/main.m
sideEffects: None. Preflight never shows a prompt.
---

TCC ("Transparency, Consent and Control") is the permission system behind every *"App would like to access…"* dialog. The public APIs for each permission differ, and some of them prompt the first time you call them. `TCCAccessPreflight` answers the same question for any permission, by name, without showing anything.

## How it works

`TCCAccessPreflight(service, NULL)` returns:

| Value | Meaning |
| --- | --- |
| `0` | Allowed |
| `1` | Denied |
| `2` | Not decided yet (calling the real API would prompt) |

Services are strings like `kTCCServiceScreenCapture`, `kTCCServiceAccessibility`, `kTCCServiceListenEvent` (Input Monitoring), `kTCCServiceCamera`, `kTCCServiceMicrophone` and `kTCCServiceSystemPolicyAllFiles` (Full Disk Access).

## Example output

The values depend on what the terminal has been granted.

```
kTCCServiceScreenCapture           allowed
kTCCServiceAccessibility           allowed
kTCCServiceListenEvent             not asked yet
kTCCServiceCamera                  not asked yet
kTCCServiceMicrophone              denied
kTCCServiceSystemPolicyAllFiles    denied
```

## Caveats

TCC checks the **responsible process**. For a command-line tool, that's the terminal app that launched it, so the results show the terminal's permissions. The functions that *change* permissions (`TCCAccessSetForBundle` and friends) are reserved for Apple's processes and will fail.
