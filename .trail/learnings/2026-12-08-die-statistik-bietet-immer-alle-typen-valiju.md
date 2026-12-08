---
title: "Die Statistik bietet immer alle Typen beider Gruppen an, und ein Verlaufsfilter aus der Statistik gilt nur bis zum Verlassen des Verlaufs"
author: Valiju
date: 2026-12-08
branch: feature/stats-screen
id: l-8105079b
scope: repo
status: active
src: agent
touches:
  - CHANGELOG.md
  - lib/domain/activity_group.dart
  - lib/domain/activity_group.sdd
  - lib/domain/stats_period.dart
  - lib/domain/stats_period.sdd
  - lib/features/home/home.sdd
  - lib/features/home/week_card.dart
  - lib/features/shell/main_shell.dart
  - lib/features/shell/shell.sdd
  - lib/features/stats/stats.sdd
---

## Decided
Die Aktivitätsauswahl der Statistik listet Rollsport und Snow, je mit "Alle" und jedem Typ, auch ohne Fahrten (so ist "Andere" immer wählbar). Der Filter, den "Im Verlauf ansehen" setzt, ist temporär: Verlässt man den Verlauf, wird er zurückgesetzt; Zurück öffnet die Statistik mit Zeitraum und Auswahl wieder.
Why: Nutzerbefund am Gerät: "Andere" fehlte, der Filter blieb hängen, Zurück landete auf Home.

## Tried and ruled out
Nur genutzte Typen anbieten (erste Fassung): verbarg "Andere" und machte die Auswahl je nach Daten unterschiedlich lang.

## Watch out
Der Rückweg parkt die Ansicht in statsReturnProvider; StatsViewNotifier liest sie einmal und räumt per Microtask auf (Provider-State darf beim Bauen nicht geändert werden).
In the code: lib/domain/activity_group.dart, lib/features/shell/main_shell.dart (_reopenStats, _dropStatsFilter), lib/features/stats/stats_providers.dart.
