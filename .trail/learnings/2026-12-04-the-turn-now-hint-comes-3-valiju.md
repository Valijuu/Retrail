---
title: "The turn-now hint comes 3.5 s ahead (15 to 28 m), and a stop at the finish speaks the finish once"
author: Valiju
date: 2026-12-04
branch: feature/turn-hints
id: l-b30046c9
scope: repo
status: active
src: agent
touches:
  - lib/domain/turn_cues.dart
  - lib/domain/navigation_cues.dart
  - lib/navigation/navigation_providers.dart
---

## Decided
"Turn now" is said 3.5 s before the turn at the rider's pace, kept between 15 and 28 m (was 2.5 s, 10 to 20 m): the test ride of 2026-12-04 got it too late on both phones. The upper bound stays under the 30 m advance mark so that mark still fires. If the recording stops inside the 30 m finish radius before the 5 m or standstill rule fired, the finish sentence is spoken once on stop.

## Tried and ruled out
Raising the 5 m finish radius or shortening the standstill window: it would bring back speaking early at walking pace.

## Watch out
The cause of the missing finish sentence on the iPhone (build 23) is not proven, there was no log. The stop fallback is a guess at it. If it still fails without stopping, read the debug trace (fix left=...m, queued finish). The turn switch is off by default on purpose; a tester who forgot it heard no turns.

In the code: lib/domain/turn_cues.dart (turnNowLookaheadS, turnNowMinM, turnNowMaxM), lib/domain/navigation_cues.dart (finishOnStop), lib/navigation/navigation_providers.dart.
