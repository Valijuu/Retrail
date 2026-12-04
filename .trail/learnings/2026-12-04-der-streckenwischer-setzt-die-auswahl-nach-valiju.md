---
title: Der Streckenwischer setzt die Auswahl nach dem Neuaufbau und wandert nie mit der Kamera
author: Valiju
date: 2026-12-04
branch: main
cost: { minutes: 24, tokens: 140538 }
id: l-e6bac5b3
scope: repo
status: active
src: agent
touches:
  - CHANGELOG.md
  - lib/domain/area_filter.dart
  - lib/domain/area_filter.sdd
  - lib/domain/area_route_pages.dart
  - lib/domain/area_route_pages.sdd
  - lib/features/history_map/area_route_pager.dart
  - lib/features/history_map/history_map.sdd
  - lib/features/history_map/history_map_view.dart
  - lib/features/history_map/map_items.dart
  - lib/features/history_map/map_selection.dart
---

## Decided
Mit Pin ist eine Seite eine Strecke (Fahrten auf derselben Linie), sortiert nach Abstand Pin zur Linie, höchstens 50. Gleich nah heißt: gleiche 10-m-Stufe, dann gewinnt die neueste. Die Seite wählt alle Fahrten der Strecke im Kreis aus, damit die Karte wie beim Tippen die beste Fahrt zeigt. Die Kamera bewegt sich beim Wischen nie (Regel #121).
Für einen Gerätetest mit erfundenen Fahrten die Demo-Datenbank (de, mit Nachfahrten) in die Debug-App tauschen: App stoppen, echte Datenbank und den Ordner mit den Vorschaubildern per run-as beiseite verschieben, Demo-Datei einspielen, testen, dann alles zurückschieben und die md5-Summe der echten Datenbank vergleichen. Die Kamera-Rahmung des Pin-Kreises hält unten Platz für die Karte frei, auch wenn im Kreis keine Strecke liegt.

## Tried and ruled out
Die Auswahl direkt im Listener des Seiten-Providers setzen: Riverpod meldet dann, dass die Karte mehrfach im selben Frame neu gebaut wird (Test "a header search leaves the camera alone" fiel um).
Ohne --build-number bauen: das Gerät hatte den Debug-Build mit Nummer 24, das Repo steht auf 21, adb install -r bricht mit Downgrade ab.

## Watch out
Die Auswahl der ersten Seite läuft per Microtask und prüft vorher, ob sie schon gesetzt ist. Wer das wieder direkt im Listener macht, bekommt den Fehler zurück.

In the code: lib/features/history_map/area_route_pager.dart (areaPagerSyncProvider), lib/domain/area_route_pages.dart, Issue #195.
Die Vorschaubilder liegen nach Fahrt-ID im Cache. Mit der Demo-Datenbank überschreiben sie sonst die Bilder echter Fahrten mit gleicher ID, deshalb den Ordner mitsichern.

In the code: flutter build apk --debug --build-number=24; RETRAIL_DEMO_LANG=de RETRAIL_DEMO_FOLLOWS=1 flutter test tool/demo_rides/build_demo_db_test.dart; app_flutter/retrail.sqlite und app_flutter/ride_previews_v18_de im Debug-Paket; lib/map/overview_map.dart (_fitArea).
