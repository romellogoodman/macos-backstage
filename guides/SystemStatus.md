---
title: The system's list of menu-bar activity indicators
framework: SystemStatus
blurb: The table of recording, call, screen-sharing and location indicators the system can show, with each one's symbol and motion. The live status feeds behind it need an entitlement.
area: system-services
tested: 27.2.1
status: limited
sample: SystemStatus/main.m
sideEffects: None. The sample only reads.
---

SystemStatus is the framework behind the small coloured indicators in the menu bar and status area: the red microphone dot, the green camera dot, the "in a call" pill, location, screen sharing, AirPlay. It has two halves.

1. **A static table** of every background activity the system knows how to display, with its look. This works from any process and is what the sample prints.
2. **Live status domains** (battery, Wi-Fi, Focus, calling, media, location and others) that a client observes over XPC. In testing these returned nothing to an unsigned command-line tool.

## The static table

Each activity has an identifier string exported as `STBackgroundActivityIdentifier<Name>`. Pass it to `+visualDescriptorForBackgroundActivityWithIdentifier:` on `STBackgroundActivityVisualDescriptor` and you get back an object that says how the activity is drawn:

```objc
id d = [STBackgroundActivityVisualDescriptor visualDescriptorForBackgroundActivityWithIdentifier:identifier];
[d systemImageName];  // @"mic.fill"
[d prefersToPulse];   // YES
```

All 48 `STBackgroundActivityIdentifier…` exports (apart from the two `…Description` functions) returned a descriptor. A few things the table shows:

- Most activities pulse. `STBackgroundActivityIdentifierCallRinging` and `STBackgroundActivityIdentifierVideoConferenceRinging` ask to ring instead, and `AutoAirPlayReady`, `IdlePushToTalkCall`, `SatelliteSOS` and `SatelliteSOSDisconnected` do neither.
- The symbol names are SF Symbols names (see the SFSymbols guide). `Recording`, `HearingAidRecording` and the WebRTC audio indicators all use `mic.fill`; `InVideoConference` and the WebRTC camera indicators use `video.fill`.
- `CellularSOS` has no symbol but a text label, `SOS`. `InWorkout`, `SatelliteSOS` and `SatelliteSOSDisconnected` had neither a symbol nor a label.
- Several constants share one identifier string. `Expanse` and `ExpanseMediaSharing` both resolve to the SharePlay identifier, `Navigation`, `NavigationBlue` and `NavigationTeal` to one Navigation identifier, and `InCallRecording` to `CallRecording`.
- Five activities (`CallHandoff`, `CallRinging`, `CallScreening`, `VideoConferenceHandoff`, `VideoConferenceRinging`) use the `darkBlur` visual effect; the rest report `none`.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `+visualDescriptorForBackgroundActivityWithIdentifier:` on `STBackgroundActivityVisualDescriptor` | Look up how an activity is drawn (tested) |
| `-systemImageName`, `-textLabel` | SF Symbol name or short text for the indicator (tested) |
| `-prefersToPulse`, `-prefersToRing` | Motion (tested) |
| `-preferredVisualEffectName` | `none` or `darkBlur` in testing |
| `STBackgroundActivityIdentifierDescription` | A description function for an identifier; described from its name, not run |
| `STDefaultStatusDomainServerHandle` | Make the XPC handle a domain class needs (called, returned a handle) |
| `-observeDataWithBlock:` on `STStatusDomain` | Subscribe to a domain's data (called; the block never fired) |
| `STStatusDomainEntitlement` | String constant `com.apple.systemstatus.domains`, the entitlement key apparently used for domain access (not tested) |

## Live domains

The sample builds `STBatteryStatusDomain`, `STWifiStatusDomain`, `STFocusStatusDomain` and `STBackgroundActivitiesStatusDomain` with a handle from `STDefaultStatusDomainServerHandle` (the argument is the class's `+statusDomainName`, a small integer), subscribes with `-observeDataWithBlock:`, runs the run loop for a second and checks `-data`. Each time: no callback and a nil `-data`. Nothing crashed and no error was reported.

The framework exports entitlement names that line up with the domains (`STStatusDomainEntitlement` and one value per domain, such as `STStatusDomainEntitlementValueBattery`). That is the likely reason, but it wasn't verified: an entitled build wasn't tried, and the system log wasn't checked for a denial.

## Example output

```
constant                           identifier                                   motion symbol / label / effect
ActivePushToTalkCall               ActivePushToTalkCall                         pulse  waveform / - / none
...
CallRinging                        CallRinging                                  ring   phone.down.fill / - / darkBlur
...
Recording                          Recording                                    pulse  mic.fill / - / none
...
descriptors found: 48 of 48

live status domains (1 second each):
  STBatteryStatusDomain                no data
  STWifiStatusDomain                   no data
  STFocusStatusDomain                  no data
  STBackgroundActivitiesStatusDomain   no data
```

## Caveats

- The status is **limited** because only the static half works from an ordinary process. If you want to know whether something is recording right now, this framework didn't tell us.
- The constant list in the sample is copied from the framework's exports on 27.2.1. A new release may add more; look for `STBackgroundActivityIdentifier…` in `data/frameworks/SystemStatus.json`.
