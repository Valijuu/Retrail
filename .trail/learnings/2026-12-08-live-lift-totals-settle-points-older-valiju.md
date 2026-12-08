---
title: Live lift totals settle points older than the classifier window and recompute only the tail
author: Valiju
date: 2026-12-08
branch: main
cost: { minutes: 10, tokens: 100805 }
id: l-8223ce5e
scope: repo
status: active
src: agent
touches:
  - lib/tracking/ride_tracker.dart
  - lib/tracking/tracking.sdd
  - lib/tracking/trackpoint_writer.dart
  - lib/domain/elevation.dart
  - lib/domain/lift_classifier.dart
  - lib/tracking/live_lifts.dart
  - test/tracking/live_lifts_test.dart
  - lib/features/settings/settings.sdd
  - lib/features/settings/settings_screen.dart
  - test/settings/settings_screen_test.dart
---

## Decided
The live ride values (distance, top speed, ascent and descent without lifts) keep running totals for settled points and recompute only the short tail per fix. A point is settled once it is older than the classifier's window (60 s) behind the newest fix, because a confirmed lift marks back at most to the oldest good sample of that window, so older flags never change.

## Tried and ruled out
Recomputing the whole ride on every fix: O(n²), about 21,600 points on a 6 h ski day. Also the classifier's flags getter copied the list per fix; it is now a view.

## Watch out
If the mark-back ever reaches further back than the window (a longer window, a rule that rewrites old flags), the settled totals go wrong silently. The test "settling old points gives the totals of counting the whole ride" compares against a from-scratch count; keep it passing.

In the code: lib/tracking/live_lifts.dart (_settled, _Totals), lib/domain/lift_classifier.dart (windowMs, flags view), ElevationAccumulator.copy in lib/domain/elevation.dart.
