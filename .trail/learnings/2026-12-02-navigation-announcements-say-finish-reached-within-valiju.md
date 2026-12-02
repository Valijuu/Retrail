---
title: "Navigation announcements say finish reached within 5 m of the end, standstill needs a time window, and a phone ride found what tests missed"
author: Valiju
date: 2026-12-02
branch: docs/navigation-finish-rule
id: l-8d67f157
scope: repo
status: active
src: agent
touches:
  - docs/decisions/0003-navigation-announcements.md
  - lib/domain/navigation_cues.dart
---

## Decided
The voice says "finish reached" within 5 m of the end of the route, or within 30 m once the rider stood still for 10 s, not at the screen's finish radius of 30 m. Standstill is less than 3 m of progress over 10 s.

## Tried and ruled out
Speaking at the screen's finish radius: at walking pace it came about 20 s early, which the user noticed on a real walk. Counting standstill as less than 2 m per fix: a walker adds only 1.3 m per fix, so the finish fired 29 m short (found by a simulated ride on the phone).

## Watch out
The unit tests and the cue simulation passed with both wrong rules; only a ride with real fix timing showed the second one. A simulated ride on the phone is the fast check: adb mock locations need the location source on the platform manager (`forceLocationManager`), because Google's fused provider ignores them. Never commit that switch.

In the code: lib/domain/navigation_cues.dart (`_arrived`, `navigationFinishRadiusM`, `navigationSettleMs`, `settleProgressM`), docs/decisions/0003-navigation-announcements.md.
