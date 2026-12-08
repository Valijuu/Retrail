---
title: "Lifterkennung sieht nur gefilterte GPS-Punkte, Lücken im Lift sind meist Zeitlücken"
author: Valiju
date: 2026-12-08
branch: feature/lift-detection
cost: { minutes: 62, tokens: 814510 }
id: l-27beca44
scope: repo
status: active
src: agent
touches:
  - docs/decisions/0004-lift-detection.md
  - lib/domain/lift_classifier.sdd
  - lib/domain/lift_segmenter.sdd
  - test/domain/lift_classifier_test.dart
  - lib/data/db/db.sdd
  - lib/data/repositories/repositories.sdd
  - lib/domain/domain.sdd
  - lib/domain/ride_stats.sdd
  - lib/features/active_ride/active_ride.sdd
  - lib/features/follow/follow.sdd
---

## Decided
Die Lifterkennung arbeitet auf den aufgezeichneten Fixes, nicht auf dem rohen Strom. Deshalb gelten Zeitlücken ohne Punkte genauso als Lücke wie Punkte ohne Höhe oder Tempo, und ein Fenster zählt erst ab 55 s Spanne und 4 guten Punkten. Start streng (25 m), Weiterlaufen locker (überhaupt bergauf). Begründung und verworfene Alternativen: docs/decisions/0004-lift-detection.md.
Der Upgrade-Schritt zu Schema 11 prüft vor jedem ALTER TABLE per pragma_table_info, ob die Spalte schon da ist. So läuft er auch auf einer Datei, die schon die neue Form hat, aber eine alte user_version trägt.

## Tried and ruled out
Tempo-Spannweite max−min ≤ 3 km/h und Obergrenze 25 km/h (erster Entwurf): GPS-Tempo rauscht um etwa ±3,6 km/h, ein Ausreißer hätte jeden Lift beendet; Standseilbahnen fahren bis etwa 40 km/h. Gefunden in einer Opus-Prüfung der Testliste, bevor Code existierte.
Ein nacktes ALTER TABLE ADD COLUMN: bricht mit "duplicate column name", sobald eine Datei mit frischem Schema auf eine alte Version zurückgesetzt wird.

## Watch out
Der GpsFixFilter lässt in der Schlange und oft in der Gondelkabine gar nichts durch (stationär, Genauigkeit > 35 m). Bei 3 km/h kommt nur etwa alle 10 s ein Punkt, bei 12 km/h alle 1–3 s. Testdaten für den Classifier sollten unregelmäßig abgetastet sein, sonst täuschen sie eine Genauigkeit vor, die es auf dem Gerät nicht gibt.

In the code: lib/tracking/gps_fix_filter.dart, lib/tracking/location_source.dart (1 Hz, distanceFilter 0), lib/domain/lift_classifier.sdd, test/domain/lift_classifier_test.dart.
Eine NOT-NULL-Spalte mit Standardwert (hier is_lift) macht den generierten Trackpoint-Konstruktor überall zum Pflichtparameter, auch in Tests und im Backfill-Schritt von Version 2. Nach build_runner alle Trackpoint(...)-Aufrufe suchen.

In the code: lib/data/db/app_database.dart (_hasColumn, Schritt from < 11), test/data/ride_outlines_dao_test.dart (v8 auf v9 setzt die Version auf einer frischen Datei zurück).
