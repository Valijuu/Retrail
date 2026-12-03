---
title: "Das Label claude startet den Workflow sofort, der Cron ist nur Auffangnetz"
author: Valiju
date: 2026-12-03
branch: fix/claude-issues-label-trigger
cost: { minutes: 1, tokens: 1737 }
id: l-4865d3a0
scope: repo
status: active
replaces: l-44de9fda
src: agent
touches:
  - ".github/workflows/claude-issues.yml"
  - docs/claude-issues.md
---

## Decided
claude-issues.yml startet zusätzlich bei `issues: labeled` mit dem Label `claude` (2026-12-03, auf Wunsch des Owners). Der Cron alle 2 Stunden bleibt als Auffangnetz. Grund: GitHub verwirft geplante Läufe oft, zwischen zwei Läufen lagen bis zu 28 Stunden, Issues liefen nur nach manuellem Start.

## Tried and ruled out
Lokaler Timer (Rechner läuft nur beim Entwickeln) und externer Cron-Dienst (bräuchte einen Token mit Actions-Schreibrecht beim Drittanbieter). Der frühere Sofort-Start war verworfen worden, weil fremde Label-Events wartende Läufe in der concurrency-Gruppe verdrängten.

## Watch out
Die concurrency-Gruppe ist für Label-Events mit anderem Namen eindeutig (run_id), damit sie keinen wartenden Lauf ersetzen; der pick-Job startet nur bei Label `claude`. Labels, die der Workflow selbst mit dem GITHUB_TOKEN setzt, lösen keinen Lauf aus.

In the code: .github/workflows/claude-issues.yml (on, concurrency, pick.if), docs/claude-issues.md.
