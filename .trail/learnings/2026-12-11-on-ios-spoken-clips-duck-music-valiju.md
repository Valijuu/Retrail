---
title: On iOS spoken clips duck music and pause podcasts; the app releases the session itself
author: Valiju
date: 2026-12-11
branch: fix/navigation-owner-decisions
cost: { minutes: 208, tokens: 1013350 }
id: l-f151da85
scope: repo
status: active
replaces: l-9005bcd1
src: agent
touches:
  - lib/tracking/countdown_announcer.dart
  - ios/Runner/AppDelegate.swift
  - lib/tracking/audio_session_release.dart
  - lib/navigation/platform_navigation_clip_player.dart
---

## Decided
The shared speechAudioContext (countdown and navigation) sets the iOS `playback` category with BOTH `duckOthers` and `interruptSpokenAudioAndMixWithOthers` (owner decision 2026-12-11, #217): music ducks, podcasts and audiobooks pause. Apple's docs say to set `duckOthers` too whenever `interruptSpokenAudioAndMixWithOthers` is set: alone it only mixes, so music would play at full volume under the clip. After a clip AudioSessionRelease asks the iOS host (`retrail/audio` `releaseAudioSession`) to call `setActive(false, options: .notifyOthersOnDeactivation)` half a second after the last clip ended or was stopped; that notification is what lets the paused podcast resume by itself. A clip that starts within that time cancels it, so a cue of several clips ducks once, and stop() really stops on iOS (#209).

## Tried and ruled out
The belief that audioplayers_darwin releases the session when a clip plays to its end: in 6.5.0 `onSoundComplete` calls `controlAudioSession()` while `isPlaying` is still true, so it never deactivates. Music stayed ducked after every announcement on a test ride (2026-12-10). Without our own release with notifyOthersOnDeactivation, `interruptSpokenAudioAndMixWithOthers` would leave podcasts paused for good (the reason it was dropped in November).

## Watch out
Android needs no call and has no spoken-audio option: audioplayers_android gives the gainTransientMayDuck focus back on completion, and a podcast app decides itself whether it pauses or ducks. The podcast pause is not yet checked on an iPhone (#217). An audioplayers_darwin update may start deactivating itself; then the host call is harmless but redundant.
