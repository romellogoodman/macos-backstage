---
title: Now Playing, and why it went quiet
framework: MediaRemote
blurb: The system's Now Playing hub. Until macOS 15.4, any app could read the current track and send play/pause. Now it mostly answers Apple's own processes.
area: media-audio
tested: 27.2.1
status: limited
sample: MediaRemote/main.m
sideEffects: None. The sample only reads.
---

MediaRemote is the hub behind the Now Playing widget, the media keys and AirPlay. For years, menu-bar music apps called `MRMediaRemoteGetNowPlayingInfo` to show the current song from any player, and `MRMediaRemoteSendCommand` to skip tracks.

**Since macOS 15.4 that no longer works for third-party processes.** The calls still succeed, but the data comes back empty.

## What the test showed

```
now playing info: 0 key(s)
is playing: no
```

This was run from an unsigned command-line tool. An empty dictionary is what third-party processes get on macOS 15.4 and later.

## Workarounds people use

- **Ask an Apple-signed helper.** Open-source projects such as *mediaremote-adapter* load the framework from inside an Apple-signed binary that still gets answers, then pass the results back to the app. This approach hasn't been tested here.
- **Ask the player directly** with AppleScript or the player's own API (Music, Spotify). This only covers apps that support it.

## Calls (for reference)

| Call | What it did |
| --- | --- |
| `MRMediaRemoteGetNowPlayingInfo(queue, block)` | Dictionary with title, artist, album, artwork and timing |
| `MRMediaRemoteGetNowPlayingApplicationIsPlaying(queue, block)` | Whether something is playing |
| `MRMediaRemoteSendCommand(command, options)` | Play, pause, skip and so on |
| `MRMediaRemoteRegisterForNowPlayingNotifications(queue)` | Get notified when the track changes |
