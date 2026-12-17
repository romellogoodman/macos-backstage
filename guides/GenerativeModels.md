---
title: Is Apple Intelligence available here?
framework: GenerativeModels
blurb: A few class methods answer whether this Mac can run Apple Intelligence features, without loading a model or downloading anything.
area: ai-ml
tested: 27.2.1
status: works
sample: GenerativeModels/main.m
sideEffects: None. The sample only reads availability. It does not load a model or start a download.
---

GenerativeModels is the layer under Apple's on-device language and image models. It holds the availability store (is this feature allowed here, and if not, why), opt-in state, prompt and response sanitizers, and the `TokenGenerator` that talks to the model. Almost all of it is Swift. The one Objective-C entry point is `GMAvailabilityWrapper`, a class with class methods, and it is enough to read availability.

If you only want to know whether the on-device model is usable in your own app, Apple's public `FoundationModels` framework (`SystemLanguageModel.default.availability`) is the supported way. When checked, that API and the calls below agreed. The value of this framework is the extra detail it exposes, and the fact that you can query individual use cases.

## How it works

```objc
Class wrapper = NSClassFromString(@"GMAvailabilityWrapper");
BOOL eligible = [wrapper isDeviceEligible];
NSArray *ids  = [wrapper desiredUseCaseIdentifiersSettings];
NSInteger state = [wrapper currentWithUseCaseIdentifiers:@[ ids[0] ] language:nil];
```

`desiredUseCaseIdentifiersSettings` returned three strings, the use cases the Settings pane asks about: `com.apple.Settings.AppleIntelligence`, `com.apple.Settings.AppleIntelligence.Diffusion` and `VisualGeneration.KeyboardEmojiGenerator`. They're different strings from the ones other features use, so the list is a good starting point and not a complete catalogue.

`currentWithUseCaseIdentifiers:language:` returns an integer. For the three Settings use cases it returned `0`, the same case in which the public `FoundationModels` API reports "available" (checked side by side); for a made-up identifier it returned `2`. That the made-up identifier gives `2` fits the Swift enum `AvailabilityStore.Availability` having three cases (`available`, `restricted`, `unavailable`), which suggests `0`, `1`, `2` in that order. The `1` was never observed, so that order is inferred.

Passing `nil` for `language` means any language. Passing `@"en"` gave the same results in testing.

## Calls worth knowing

| Call | What it did |
| --- | --- |
| `+[GMAvailabilityWrapper isDeviceEligible]` | `BOOL`. Whether the hardware qualifies. |
| `+[GMAvailabilityWrapper isOkayToHaveAsset]` | `BOOL`. Described from its name as "may model assets be present"; it returned a plain boolean. |
| `+[GMAvailabilityWrapper desiredUseCaseIdentifiersSettings]` | `NSArray` of use-case identifier strings. |
| `+[GMAvailabilityWrapper currentWithUseCaseIdentifiers:language:]` | Integer state, as above. |
| `+[GMAvailabilityWrapper enabledWithUseCaseIdentifiers:language:]` | `BOOL`, but it returned `YES` even for the made-up identifier. Don't use it to decide availability. |
| `+[GMAvailabilityWrapper isUseCaseDisabledWithUseCaseIdentifiers:language:]` | `BOOL`. `NO` for every identifier tried. |
| `+[GMAvailabilityWrapper assetIsNotReadyWithUseCaseIdentifiers:language:]` | `BOOL`. `NO` for every identifier tried. |
| `+[GMAvailabilityWrapper updateAvailabilityWithCompletion:]`, `+[GMAvailabilityWrapper updateOptInStatus:completionHandler:]` | Described from their names: refresh or change state. Not called, because the sample must not change anything. |
| `GMSOptIn`, `AvailabilityStore.Reason` | The opt-in object and the Swift list of reasons a feature can be unavailable (`deviceNotCapable`, `notOptedIn`, `shortOfStorage`, `regionIneligible` and about a dozen more). Seen in the symbol data. Not called. |

## Example output

```
device eligible: <yes|no>
okay to have assets: <yes|no>
settings use cases: 3

settings use case #1   current=<0|1|2> enabled=<0|1> disabled=<0|1> assetNotReady=<0|1>
settings use case #2   current=<0|1|2> enabled=<0|1> disabled=<0|1> assetNotReady=<0|1>
settings use case #3   current=<0|1|2> enabled=<0|1> disabled=<0|1> assetNotReady=<0|1>
made-up use case       current=2 enabled=1 disabled=0 assetNotReady=0
```

## Caveats

- **The numbers are inferred.** Only `0` (for the Settings use cases) and `2` (for an unknown use case) were seen, on one Mac. The reasons a feature is unavailable (region, language, storage, opt-in) are in the Swift types, which can't be called from Objective-C. If you need the reason, this guide doesn't have a way to get it.
- **The three `BOOL` helpers didn't discriminate.** They gave the same answer for real and made-up use cases, so only `currentWithUseCaseIdentifiers:language:` is useful here.
- **Availability changes at runtime.** Downloads finishing, a setting being toggled or the system language changing can flip it, so query again instead of caching.
- **Most of the framework isn't reachable.** The 96 Swift types, including `TokenGenerator`, need Swift calling conventions and models that the sample doesn't load.
