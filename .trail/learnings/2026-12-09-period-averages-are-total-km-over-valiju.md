---
title: "Period averages are total km over moving time, the same rule as a single ride"
author: Valiju
date: 2026-12-09
branch: fix/stats-average-without-lifts
cost: { minutes: 12, tokens: 44092 }
id: l-0d64ae1a
scope: repo
status: active
src: agent
touches:
  - CHANGELOG.md
  - lib/domain/stats_aggregation.dart
  - lib/domain/stats_buckets.sdd
  - test/domain/stats_aggregation_test.dart
  - lib/domain/activity_group.dart
  - lib/features/home/home.sdd
  - lib/features/home/home_screen.dart
  - lib/features/home/week_card.dart
  - lib/features/stats/stats.sdd
  - lib/features/stats/stats_model.dart
---

## Decided
The statistics' average speed for a period is total distance over total duration minus each ride's stored lift time. That is the rule a single ride already uses (#196). The total duration shown stays the full duration; lift time is not shown separately.

## Tried and ruled out
Showing lift time as its own figure in the statistics: the owner does not need it.

## Watch out
The stats code mixed two rules. A ride's own average left out lift time, but the period average divided by the full duration, so a ski period read about half the speed of its rides. A test with 10 km in 2 h including 1 h of lift covers it.
After pulling new code, `flutter test` can fail to compile with "getter ... isn't defined for AppLocalizations": the generated lib/l10n/app_localizations.dart is gitignored and stale. Run `flutter gen-l10n`; the repo itself is fine.

In the code: lib/domain/stats_aggregation.dart (aggregateStats, movingMs), lib/domain/ride_stats.dart (computeRideStats), lib/domain/stats_buckets.sdd.
