---
title: "Das Grilling-Interview vor jeder Featureanfrage ist eine globale Regel, kein Retrail-Prozessschritt"
author: Valiju
date: 2026-12-01
branch: main
cost: { minutes: 1, tokens: 0 }
id: l-d964a993
scope: repo
status: active
replaces: l-af635354
src: agent
touches:
  - CLAUDE.md
---

## Decided
Jede Featureanfrage läuft zuerst durch den Skill vaju:grilling, bevor Spec, Issue, Branch oder Code entstehen. Regel und Skill sind global, because sie in allen Projekten gleich gelten sollen. In Retrail liegt keine lokale Kopie mehr, otherwise gäbe es zwei Skills gleichen Namens. Bugfixes und kleine Chores sind ausgenommen.

## Watch out
Fehlt vaju:grilling, ist das Plugin nicht neu geladen. Das automatische Greifen hängt allein an der globalen Regel und ist nicht getestet.

In the code: CLAUDE.md Abschnitt "Feature requests"; Skill und Regel im Repo claude-config (plugins/vaju/skills/grilling, global/CLAUDE.md).
