---
title: "Release notes cover everything since the last shipped version, because a withdrawn version never reached riders"
author: Valiju
date: 2026-12-10
branch: main
cost: { minutes: 40, tokens: 285661 }
id: l-8dc09a4a
scope: repo
status: active
src: agent
touches:
  - store/ios/text/de_whatsnew.txt
  - store/ios/text/en_whatsnew.txt
  - store/release-notes/1.7.1+31.md
  - CHANGELOG.md
  - pubspec.yaml
  - lib/data/db/database_startup.dart
  - lib/data/db/db.sdd
  - test/data/database_startup_test.dart
  - lib/data/db/database_connection.dart
  - lib/features/shell/shell.sdd
---

## Decided
1.7.0 was withdrawn from App Store review and never reached riders, so the first notes riders see (1.7.1) carry 1.7.0's changes plus the fix, not only the fix.

## Tried and ruled out
Writing 1.7.1's notes as the fix alone: the rider would never learn about statistics, lift detection or GPX sharing. The Play limit of 500 characters per language forced shorter wording for the combined text.

## Watch out
The App Store sync dry run still compared the withdrawn version 1.7.0 (state DEVELOPER_REJECTED) instead of 1.7.1, so an apply would have changed the wrong version's texts. Check which version the sync picks before any apply.
In the code: store/release-notes/1.7.1+31.md (Play 500-character limit, checked by tool/store_check.py); store/ios/text/*_whatsnew.txt; the App Store sync workflow picks the version.
