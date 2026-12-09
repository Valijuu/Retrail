---
title: The Azure synthetic-voice note stays in the store texts
author: Valiju
date: 2026-12-09
branch: feature/store-screenshots-2
cost: { minutes: 19, tokens: 243992 }
id: l-f6b880b3
scope: repo
status: active
src: agent
touches:
  - store/ios/text/de_description.txt
  - store/ios/text/en_description.txt
  - store/play/text/de_full.txt
  - store/play/text/en_full.txt
  - store/ios/text/de_keywords.txt
  - store/ios/text/en_keywords.txt
  - docs/app-store.md
  - assets/audio/countdown/README.md
  - integration_test/store_screenshots_test.dart
  - tool/demo_rides/build_demo_db_test.dart
---

## Decided
Store long descriptions (Play and App Store, DE/EN) keep "künstlich erzeugte Stimme (Microsoft Azure)" for the countdown. Microsoft's TTS terms ask for the disclosure that the voice is synthetic (#90).
The store demo's ski day is made up in code (two lifts, three runs, altitude and speed per point) and the demo builder sets the lift flags itself with the live classifier.

## Tried and ruled out
Dropping the Azure name from the store texts to save characters. It was reverted in the same branch because the disclosure is required, not optional.
Writing the demo points without lift flags and relying on the ride end to find the lifts. The end step only cleans existing flags, so the ride got no lift time and no lift count.

## Watch out
Shortening the store texts must not touch the countdown sentence. The rules are in In the code: docs/app-store.md (around line 110) and assets/audio/countdown/README.md.
A new demo ride with altitude needs altitudes and kmhs on its route, and the flags come from the live LiftClassifier. In the code: tool/demo_rides/build_demo_db_test.dart (_skiDay, _liftFlags), lib/data/repositories/ride_repository.dart (updateEndTime).
