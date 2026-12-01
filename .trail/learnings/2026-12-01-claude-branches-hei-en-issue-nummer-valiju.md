---
title: "Claude-Branches heißen Issue-Nummer plus Kurztitel, der Name entsteht einmal im ersten Job"
author: Valiju
date: 2026-12-01
branch: feature/claude-branch-names
cost: { minutes: 1, tokens: 0 }
id: l-e037b70f
scope: repo
status: active
src: agent
touches:
  - ".github/workflows/claude-issues.yml"
  - docs/claude-issues.md
---

## Decided
Der Branch eines Claude-Issues heißt `claude/<N>-<kurztitel>` statt `claude/issue-<N>`. Der Job `pick` baut den Namen einmal aus dem Issue-Titel (Kleinbuchstaben, Umlaute als ae/oe/ue, nur a-z, 0-9 und Bindestriche, höchstens 40 Zeichen) und reicht ihn als Ausgabe `branches` (Karte Nummer zu Name) an alle Jobs weiter. Der Agent wählt den Namen nicht. Die veröffentlichenden Jobs lehnen Namen ab, die nicht auf `claude/<N>[-slug]` passen. Der Lauf startet alle 2 Stunden statt alle 3.
In the code: .github/workflows/claude-issues.yml (pick, Job-env BRANCH, finish), docs/claude-issues.md.

## Tried and ruled out
Den Namen in jedem Job aus dem Titel neu berechnen: ein inzwischen geänderter Titel ergäbe in späteren Jobs einen anderen Branch. Den Agenten den Namen wählen lassen: `allowedTools` erlaubt nur genau einen `git checkout -b`.

## Watch out
`trail check` meldet an der `allowedTools`-Zeile einen Fehlalarm zum Lesen-nur-Modell; dort ändert sich nur der Branch-Name. Der Zeilenumbruch von Umlauten in `tr` hängt von der Locale ab, darum werden Groß- und Kleinumlaute im `sed` beide ersetzt. Alte Branches `claude/issue-N` (z. B. PR #158) bleiben gültig, bis sie gemergt sind.
