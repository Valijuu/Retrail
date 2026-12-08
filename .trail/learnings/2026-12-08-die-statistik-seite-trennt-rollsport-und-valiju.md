---
title: Die Statistik-Seite trennt Rollsport und Snow und liest nur gespeicherte Fahrtwerte
author: Valiju
date: 2026-12-08
branch: feature/stats-screen
id: l-ff33aafa
scope: repo
status: active
src: agent
touches:
  - docs/decisions/0005-stats-screen.md
  - lib/domain/stats_aggregation.dart
  - lib/features/history/history_filter.dart
  - lib/domain/activity_group.dart
  - lib/features/shell/history_request.dart
---

## Decided
Die Statistik-Seite (Nike-Run-Club-Stil, #198) zeigt Rollsport in Kilometern und Snow in Abfahrtshöhenmetern, nie addiert. Die Auswahl geschieht über einen Chip, nicht über Einstellungen und nicht über Tipp aufs Diagramm. Die Seite startet immer frisch, die Wochenkarte auf Home nennt ihre Gruppe sichtbar. Begründung und verworfene Wege stehen in der ADR 0005.
Fährt jemand nur einen Snow-Typ (z. B. Ski), wird die Standardauswahl "Snow (alle)" zu "Ski" aufgelöst. Die Chip-Auswahl bietet dann nur "Ski" an, und ein Chip mit "Snow (alle)" passte zu keinem Eintrag der Liste. Gleiches gilt für Rollsport mit nur einem Typ.

## Tried and ruled out
Der erste Spec-Entwurf ließ `aggregateStats` weiterverwenden. Das widerspricht der Regel "keine Trackpunkte lesen": die Funktion rechnet heute die Distanz aus allen Trackpunkten, obwohl Distanz, Dauer und Abstieg schon an der Fahrt gespeichert sind. Die Spec stellt sie deshalb auf gespeicherte Werte um.

## Watch out
Der Verlauf kann bisher nur nach Jahr und Monaten filtern, nicht nach einer Woche. Der Link "Im Verlauf ansehen" braucht einen festen Zeitraum im Filter. Alte Snow-Fahrten vor Schema v6 haben keinen gespeicherten Abstieg und zeigen 0, daher der Hinweis auf der Seite.

In the code: docs/decisions/0005-stats-screen.md, lib/domain/stats_aggregation.dart, lib/features/history/history_filter.dart
Der Link "Im Verlauf ansehen" setzt den Verlauf-Filter nicht direkt. Er legt eine Anfrage in einen Shell-Provider. Die Shell ersetzt dann den Filter, schaltet auf die Listenansicht und wechselt den Tab. Wer die Übergabe ändert, muss beide Seiten anfassen.

In the code: ActivityChoices.resolve in lib/domain/activity_group.dart; historyFilterRequestProvider in lib/features/shell/history_request.dart, listener in main_shell.dart
