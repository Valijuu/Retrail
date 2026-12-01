---
title: "Jede Featureanfrage beginnt mit dem Grilling-Interview, bevor Spec, Issue oder Code entstehen"
author: Valiju
date: 2026-12-01
branch: main
cost: { minutes: 1, tokens: 0 }
id: l-af635354
scope: repo
status: active
src: agent
touches:
  - ".specdd/bootstrap.project.md"
  - CLAUDE.md
---

## Decided
Schritt 0 im Feature-Ablauf: Der Skill grilling führt ein Interview in Runden, jede Frage mit empfohlener Antwort. Erst nach Bestätigung des gemeinsamen Verständnisses folgen Spec, Issue und Branch. Bugfixes und kleine Chores sind ausgenommen. Die Regel steht in den Prozessregeln, weil die Projektanleitung laut eigenem Text keine Regeln enthält.

## Watch out
grill-me ist im Original nur manuell aufrufbar und verweist auf grilling. Das automatische Greifen bei Featureanfragen hängt allein an der Regel im Prozessdokument und ist nicht getestet.

In the code: .claude/skills/grilling/SKILL.md, .claude/skills/grill-me/SKILL.md (kopiert aus mattpocock/skills, MIT), .specdd/bootstrap.project.md Abschnitt "New feature workflow", CLAUDE.md Abschnitt "Feature requests".
