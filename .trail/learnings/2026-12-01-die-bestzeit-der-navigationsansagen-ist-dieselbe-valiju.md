---
title: "Die Bestzeit der Navigationsansagen ist dieselbe Fahrt wie die der Karte, nur in der eigenen Richtung"
author: Valiju
date: 2026-12-01
branch: feature/navigation-announcements
id: l-1d59ba18
scope: repo
status: active
src: agent
touches:
  - lib/domain/route_group.dart
  - lib/domain/best_splits.sdd
  - docs/decisions/0003-navigation-announcements.md
---

## Decided
Die Ansagen vergleichen mit der Fahrt, die die Karte schon als schnellste nennt (Original oder vollständige Nachfahrt ab 90 % Abdeckung), aber nur in der Richtung des laufenden Nachfahrens. Gründe und Alternativen stehen in der Entscheidungsnotiz 0003.

## Tried and ruled out
Eine eigene Bestzeit-Regel mit 95 % Abdeckung: hätte Karte und Ansage verschiedene "beste" Fahrten nennen lassen.

## Watch out
Die Richtung einer früheren Nachfahrt ist nicht gespeichert. Sie muss aus ihren Trackpunkten gelesen werden (Fortschritt auf der Strecke steigt oder fällt).

In the code: lib/domain/route_group.dart (fastestFirst), lib/domain/best_splits.sdd, docs/decisions/0003-navigation-announcements.md.
