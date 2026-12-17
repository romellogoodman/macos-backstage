---
title: List Spaces and talk to the window server
framework: SkyLight
blurb: The client library for WindowServer. Mission Control, Spaces, window levels and moving other apps' windows all go through it.
area: windows-ui
tested: 27.2.1
status: works
sample: SkyLight/main.m
sideEffects: None. The sample only reads.
---

SkyLight is the client library every app uses to talk to **WindowServer**, the process that draws every window on screen. Older code and tutorials call these functions `CGS…` (CoreGraphics Services). On current macOS, SkyLight exports them with an `SLS…` prefix, so search for both when reading old code.

Window managers such as yabai and Amethyst are built on these calls. The public `CGWindowList` API can tell you which windows exist. SkyLight can also tell you which **Space** each one is on, move windows between Spaces and change window levels.

## How it works

1. `SLSMainConnectionID()` returns your process's connection to WindowServer. Every other call takes it.
2. `SLSCopyManagedDisplaySpaces(cid)` returns one dictionary per display. Each has a `Spaces` array, and each space has a `ManagedSpaceID` and a `type` (`0` is a desktop, `4` is a full-screen app).
3. `SLSGetActiveSpace(cid)` gives the ID of the Space you're looking at.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `SLSMainConnectionID` | Your connection to WindowServer |
| `SLSGetActiveSpace` | ID of the current Space |
| `SLSCopyManagedDisplaySpaces` | Every Space on every display |
| `SLSCopySpacesForWindows` | Which Spaces a window is on |
| `SLSGetWindowLevel` / `SLSSetWindowLevel` | Read or change a window's stacking level |
| `SLSMoveWindowsToManagedSpace` | Move windows to another Space (on recent macOS this mostly needs SIP disabled) |

## Caveats

Reading is safe and needs no permissions. Writing to *other* processes' windows, such as moving them, setting their alpha or changing their level, has been locked down a little more with every release. Most of it now needs a scripting addition injected into the Dock, which needs System Integrity Protection partly disabled.
