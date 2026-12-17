# Writing a guide

A guide is a page section for one framework, backed by a sample that was actually run. Read two existing ones first (`guides/SkyLight.md`, `guides/MediaRemote.md` for a "limited" one).

## Files

- `samples/<Framework>/main.swift|main.m|main.c` – self-contained; `dlopen` the framework by absolute path, `dlsym`/`NSClassFromString` everything, declare private interfaces locally. First lines: a one-line comment saying what it does, then how to build/run it.
- `guides/<Framework>.md` – front matter is parsed by `scripts/build.mjs` (simple `key: value` lines): `title`, `framework`, `blurb`, `area`, `tested` (macOS version the sample last passed on), `status` (`works` | `limited`), `sample` (path under `samples/`), `sideEffects`. Body is Markdown; sections used so far: How it works, Calls worth knowing, Example output, Caveats, Going further.

## Before it counts as tested

1. Run it: `npm run samples <Framework>`. A wrong signature usually crashes (exit 133/139); a call that "succeeds" can still do nothing, so check the effect, not just the exit code.
2. Run `npm run check-guides <Framework>`: it lists API-shaped names in backticks that aren't in `data/frameworks/<Framework>.json`. Fix each one, or confirm it's a dictionary key, value or type you define yourself.
3. Only claim behaviour you observed. Calls you didn't run go in tables as described-from-name; the build adds a note saying so.
4. Example output: copy the shape, replace machine-specific values with `<placeholders>`.
5. Samples must be read-only unless the guide's `sideEffects` says otherwise and the change is harmless and reversible.

Things already tried that don't work on macOS 27: the OSD bezel (`OSDManager showImage:…`) shows nothing; MediaRemote Now Playing returns empty for third-party processes (documented in its guide).
