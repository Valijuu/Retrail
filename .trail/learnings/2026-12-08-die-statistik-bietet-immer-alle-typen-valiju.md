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
"Im Verlauf ansehen" setzt neben dem Verlaufsfilter auch die Aktivitäten der Karte auf dieselben Typen und merkt den Start-Standard der Karte als erledigt, damit er sie nicht überschreibt. Beim Verlassen des Verlaufs kommt die vorherige Karten-Auswahl zurück.
Der Zeitraum-Picker ist eine umgekehrte Liste (neuester Block unten) mit festen Blockhöhen, so ist der Start-Offset auf den gewählten Zeitraum exakt.
Die Gruppe "Alle Skate" zeigt vier Ringe in einem 2x2-Raster, selbst gezeichnet. Snow behält die Schneeflocke (der Nutzer findet sie gut).
Der Nutzer wählte Variante 3: Eine Pille oben links auf der Startkarte (Icon, Name, Wechsel-Pfeile) schaltet zwischen Skate und Snow um. Der Rest der Karte öffnet die Statistik, die dann auf derselben Gruppe startet. Die Wahl gilt nur, solange die App läuft.

## Tried and ruled out
Nur genutzte Typen anbieten (erste Fassung): verbarg "Andere" und machte die Auswahl je nach Daten unterschiedlich lang.
Nur den Verlaufsfilter setzen: die Karte filtert Aktivitäten absichtlich nicht über ihn, sie zeigte weiter alle Typen.
Vor dem Öffnen der Statistik zu Home springen: Home blitzte kurz auf; jetzt blendet die Statistik zuerst ein, die Shell wechselt danach.
Das Material-Icon "tire_repair" für die Gruppe: wirkte falsch und passte nicht zu den Typ-Glyphen. Das Material-Icon "skateboarding" für die Gruppe: sah aus wie das Skateboard-Icon des Typs, also doppelt.
Home der Sportart der neuesten Fahrt überlassen: der Nutzer erwartete, dass Snow nach der Wahl in der Statistik auf Home steht. Die Statistik-Auswahl auf Home merken: vom Nutzer nicht gewählt, weil ein gespeicherter Wert nötig wäre.

## Watch out
Der Rückweg parkt die Ansicht in statsReturnProvider; StatsViewNotifier liest sie einmal und räumt per Microtask auf (Provider-State darf beim Bauen nicht geändert werden).
In the code: lib/domain/activity_group.dart, lib/features/shell/main_shell.dart (_reopenStats, _dropStatsFilter), lib/features/stats/stats_providers.dart.
Auf dem Pixel steht die Karte auch ohne Filter auf der Weltansicht; das ist nicht diese Änderung und ungeklärt.
In the code: lib/features/shell/main_shell.dart (Listener der Anfrage, _reopenStats), lib/features/history_map/map_activities.dart, lib/features/stats/widgets/stats_period_picker.dart (_BlockList).
Die Startkarte folgt der Sportart der neuesten Fahrt, nicht der Statistik-Auswahl; das fiel dem Nutzer auf. Ob die Auswahl gemerkt werden soll, ist offen (Frage an den Nutzer gestellt).
In the code: assets/icons/activity/group_wheels.svg, lib/features/stats/stats_labels.dart (groupIcon).
Die Pille muss `container: true` in Semantics haben, sonst verschmilzt ihre Beschriftung mit der der ganzen Karte.
In the code: lib/features/home/week_card.dart, homeGroupProvider in lib/features/stats/stats_providers.dart.
