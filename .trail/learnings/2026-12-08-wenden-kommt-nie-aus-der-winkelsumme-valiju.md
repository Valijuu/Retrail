---
title: "Wenden kommt nie aus der Winkelsumme einer langen Kurve, eine Ecke darin wird allein gemessen"
author: Valiju
date: 2026-12-08
branch: feature/turn-hints
id: l-da429c52
scope: repo
status: active
src: agent
touches:
  - CHANGELOG.md
  - docs/decisions/0003-navigation-announcements.md
  - lib/domain/turn_hints.dart
  - lib/domain/turn_hints.sdd
  - lib/navigation/navigation.sdd
  - lib/navigation/navigation_announcer.dart
  - lib/navigation/platform_navigation_clip_player.dart
  - test/domain/turn_hints_test.dart
  - test/navigation/navigation_announcer_test.dart
  - test/navigation/platform_navigation_clip_player_test.dart
---

## Decided
- A corner inside a long same-side stretch is measured on its own (20 m before to 20 m after its sharpest point) and announced with that kind; the rest of the bend before/after is its own soft bend (>60 m and >=60 deg, else silent; the part after no earlier than 40 m after the corner).
- A long bend without a corner point is at most "rechts/links", never scharf or wenden. A U-turn by angle only from a corner or a short stretch, or from the line detector (way back near the way out).
- slight/normal at 45 deg (was 60), like Valhalla and GraphHopper; sharp 120, U-turn 160 kept.
- Every clip start has a 5 s limit; on timeout the AudioPlayer is let go (dispose not awaited) and a new one with the same audio context is made. The announcer gives up on any clip after 20 s. A hang now costs one sentence, not the rest of the ride.

## Tried and ruled out
- Summing the heading change over the whole stretch: on the owner's ride of 2026-12-06 a 139 deg corner plus 40 deg of bend after it summed to 182 deg and said "jetzt wenden" 180 m before the finish. Routing engines (Valhalla, OSRM, GraphHopper) all read the angle at the junction with 10-15 m arms.

## Watch out
- On 17 real routes (both directions) the change altered only 3 announcements; compare old and new detection on the owner's rides (local DB from the phone, never in the repo) before changing thresholds again.
In the code: lib/domain/turn_hints.dart (_turnOf, _splitAtCorner), lib/domain/turn_hints.sdd.
- audioplayers_darwin 6.5.0: when a clip starts while the previous clip's onSoundComplete still releases the player, setSourceUrl never returns (audioplayers#1982, fix not released). play() then hangs for ever, and since all cues share one queue everything went silent after ~3 km on an iPhone while the recording kept running. Android is not affected (other plugin part).
- countdown_announcer.dart uses the same plugin without this guard (#197).
In the code: lib/navigation/platform_navigation_clip_player.dart (navigationClipStartMaxLength, _replacePlayer), lib/navigation/navigation_announcer.dart (navigationClipPlayMaxLength).
