---
title: "Datumsfilter werden nur per Wheel mit Bestätigen gesetzt, Woche nach ISO-Jahr"
author: Valiju
date: 2026-12-09
branch: feature/wheel-filters
cost: { minutes: 20, tokens: 158683 }
id: l-78ccde0c
scope: repo
status: active
src: agent
touches:
  - CHANGELOG.md
  - docs/decisions/0006-wheel-pickers-for-dates.md
  - lib/core/widgets/filter_parts.dart
  - lib/core/widgets/month_period_sheet.dart
  - lib/core/widgets/wheel_picker.dart
  - lib/core/widgets/widgets.sdd
  - lib/features/history/filter_sheet.dart
  - lib/features/history/history.sdd
  - lib/features/history/history_filter.dart
---

## Decided
Every date filter (History, map, saved routes, statistics) uses one wheel picker in a sheet with Cancel/Confirm; the period applies only on Confirm, the other filters stay live. Year and month range are set together via setPeriod; the old single setters were removed. Statistics weeks are grouped by ISO year (year of the Thursday), labelled "KW n · span".

## Tried and ruled out
Wheels inline in the filter sheet: every turn would reload list and map. Keeping the week calendar from #198: looked unlike the other filters.

## Watch out
ISO week number must be computed on UTC dates: a local spring DST day has 23 h and Duration.inDays rounds a day down. Month names in plain unit tests need initializeDateFormatting(). A wheel column follows an outside selection change only after the frame (post-frame jumpToItem), so tests need pumpAndSettle.

In the code: lib/core/widgets/wheel_picker.dart, lib/core/widgets/month_period_sheet.dart, lib/features/stats/widgets/stats_period_picker.dart (_isoWeek), docs/decisions/0006-wheel-pickers-for-dates.md
