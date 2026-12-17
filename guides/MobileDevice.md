---
title: Watch for iPhones and iPads being plugged in
framework: MobileDevice
blurb: The library behind Finder's device sidebar, Xcode and idevice tools. Subscribing works with nothing attached, and reports zero devices.
area: devices-continuity
tested: 27.2.1
status: limited
sample: MobileDevice/main.m
sideEffects: None. The sample never connects to, pairs with or queries a device.
---

MobileDevice (its functions are prefixed `AMDevice`, for "Apple Mobile Device") tracks iPhones, iPads and other devices attached by USB or Wi-Fi. It is widely used by device tools such as Finder and Xcode, and a `usbmuxd` process was running on the test Mac. The link between the two wasn't verified. It has several thousand exported functions: device sessions, services, restore, file transfer and more.

This guide is marked **limited**: it only covers the path that was run with no device attached. Everything that needs a device is described from its name.

## How it works

1. `dlopen` MobileDevice and look up `AMDeviceNotificationSubscribe` and `AMDeviceNotificationUnsubscribe`.
2. Call `AMDeviceNotificationSubscribe(callback, 0, 0, NULL, &handle)`. It returned `0` and filled in a handle.
3. Run the main run loop. Events arrive on it. The callback receives a struct with a device pointer, a message number and the subscription.
4. Call `AMDeviceNotificationUnsubscribe(handle)` when done.

## What the test showed

With no device attached:

- the subscription succeeded and nothing arrived during 3 seconds: 0 connected, 0 disconnected;
- calling `AMDeviceNotificationUnsubscribe` delivered two notices to the callback, synchronously, before it returned. Both had message `3` and a `NULL` device. This looks like a "subscription stopped" signal; it isn't documented anywhere I checked, so treat the meaning as a guess;
- the sample counts message `1` as "connected" and `2` as "disconnected", which is the usual convention for this API. **That wasn't observed**, because no device was attached.

Run the sample with a device attached to see more: it should then report one `connected` event per device, as soon as you subscribe. That path is untested.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `AMDeviceNotificationSubscribe` | Start receiving attach and detach events (run, no device attached) |
| `AMDeviceNotificationUnsubscribe` | Stop (run) |
| `AMDeviceNotificationSubscribeWithOptions` | Variant with options (described from its name) |
| `AMDeviceConnect`, `AMDeviceStartSession`, `AMDeviceStopSession`, `AMDeviceDisconnect` | Open a session with a device (described from names) |
| `AMDeviceIsPaired`, `AMDeviceValidatePairing` | Pairing state (described from names) |
| `AMDeviceCopyValue`, `AMDeviceGetInterfaceType` | Read device properties and whether it's USB or Wi-Fi (described from names) |
| `AMDeviceStartService` | Start a service on a device, such as file access or logs (described from its name) |

## Example output

```
subscribe: status 0, handle returned
listening for 3 seconds
devices reported: 0 connected, 0 disconnected, 0 other
unsubscribe: 2 notice(s) delivered while stopping
```

## Caveats

- The sample prints counts only: no device names, IDs or serials.
- Talking to a device (anything after the event) normally needs the device to be unlocked and to trust this Mac. None of that was tested.
- Several functions here change a device: restore, erase, install, and writing files. Don't try them without reading what they do.
