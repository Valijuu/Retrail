---
title: On iOS the app releases the audio session itself after a spoken clip; stop() really stops again
author: Valiju
date: 2026-12-10
branch: fix/navigation-test-ride
cost: { minutes: 20, tokens: 58569 }
id: l-9005bcd1
scope: repo
status: active
replaces: l-0f465d1f
src: agent
touches:
  - ios/Runner/AppDelegate.swift
  - lib/tracking/countdown_announcer.dart
  - lib/navigation/platform_navigation_clip_player.dart
---

## Decided
After a countdown or navigation clip, AudioSessionRelease asks the iOS host (`retrail/audio` `releaseAudioSession`) to call `setActive(false, options: .notifyOthersOnDeactivation)`, half a second after the last clip ended or was stopped. A clip that starts within that time cancels it, so a cue of several clips ducks the music once. Because the release no longer depends on a clip playing to its end, stop() really stops the clip on iOS too; the setVolume(0) workaround is gone (#209).

## Tried and ruled out
The earlier belief that audioplayers_darwin releases the session when a clip plays to its end was wrong: in 6.5.0 `onSoundComplete` calls `controlAudioSession()` while `isPlaying` is still true, so it asks for `setActive(true)` and never deactivates. Music stayed ducked after every announcement on a test ride (2026-12-10). Muting and letting the clip run out therefore never helped.

## Watch out
Android needs no call: audioplayers_android gives the audio focus back on completion. Whether podcasts should be paused (`interruptSpokenAudioAndMixWithOthers`) instead of ducked is still the owner's decision; with notifyOthersOnDeactivation they could now resume by themselves. Not yet checked on an iPhone. An audioplayers_darwin update may start deactivating itself; then the host call is harmless but redundant.
