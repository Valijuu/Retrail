---
title: Ein Startfehler nach dem Update ist nicht die Migration selbst; der Start versucht es mehrfach und zeigt den echten Fehler
author: Valiju
date: 2026-12-10
branch: fix/startup-db-error-208
cost: { minutes: 19, tokens: 127669 }
id: l-843de478
scope: repo
status: active
src: agent
touches:
  - lib/data/db/database_startup.dart
  - test/data/database_startup_test.dart
  - lib/main.dart
  - test/data/migration_chain_test.dart
---

## Decided
Nach dem Update 1.6.0 → 1.7.0 zeigten zwei iPhones einmal den Startfehler-Screen (#208). Der Start versucht das Öffnen jetzt dreimal (Pausen 0,5 s und 2 s), schließt vor jedem neuen Versuch die alte Datenbank und wartet darauf, setzt busy_timeout 5 s und zählt einen Versuch über 30 s als gescheitert. Der Screen zeigt Fehlertyp und Text und kann sie kopieren, das Log bekommt den Stacktrace.

## Tried and ruled out
Die Migration 9 → 11 als Ursache: Eine echte 1.6.0-Datei (Schema aus dem Tag dumpen) mit 60 Fahrten, 180.000 Punkten und einer unfertigen Fahrt migriert lokal in 0,5 s fehlerfrei. Der CHECK-Scan beim ADD COLUMN kann mit DEFAULT 0 nicht scheitern, und es gibt kein Timeout. Die echte Ursache war nicht zu sehen, weil der Start den Fehler mit catch (_) verwarf.

## Watch out
1.6.0 hat Schema 9, nicht 10; die TestFlight-Builds 19–26 haben 10, ab 27 schon 11. Für Migrationstests das Schema eines Release-Tags per Worktree und sqlite_master-Dump holen, nicht aus dem Kopf nachbauen.
In the code: lib/data/db/database_startup.dart (openWithRetries), lib/main.dart (_openDatabase), test/data/migration_chain_test.dart (v9/v10-Tests).
