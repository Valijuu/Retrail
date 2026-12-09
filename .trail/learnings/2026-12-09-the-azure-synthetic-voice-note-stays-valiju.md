---
title: The Azure synthetic-voice note stays in the store texts
author: Valiju
date: 2026-12-09
branch: feature/store-screenshots-2
cost: { minutes: 16, tokens: 172583 }
id: l-f6b880b3
scope: repo
status: active
src: agent
touches:
  - store/ios/text/de_description.txt
  - store/ios/text/en_description.txt
  - store/play/text/de_full.txt
  - store/play/text/en_full.txt
  - store/ios/text/de_keywords.txt
  - store/ios/text/en_keywords.txt
  - docs/app-store.md
  - assets/audio/countdown/README.md
---

## Decided
Store long descriptions (Play and App Store, DE/EN) keep "künstlich erzeugte Stimme (Microsoft Azure)" for the countdown. Microsoft's TTS terms ask for the disclosure that the voice is synthetic (#90).

## Tried and ruled out
Dropping the Azure name from the store texts to save characters. It was reverted in the same branch because the disclosure is required, not optional.

## Watch out
Shortening the store texts must not touch the countdown sentence. The rules are in In the code: docs/app-store.md (around line 110) and assets/audio/countdown/README.md.
