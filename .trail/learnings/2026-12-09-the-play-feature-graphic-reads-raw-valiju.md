---
title: The Play feature graphic reads raw screenshots by name; deleting raws leaves an empty phone silently
author: Valiju
date: 2026-12-09
branch: feature/store-screenshots-2
cost: { minutes: 54, tokens: 1917135 }
id: l-f6c98644
scope: repo
status: active
src: agent
touches:
  - store/play/screenshots.tsv
  - store/play/screenshots/de/03_map.png
  - store/play/screenshots/en/03_map.png
  - store/play/listing_preview.html
  - store/play/screens/raw/de_dark_07_track.png
  - store/play/screens/raw/de_light_04_best_time.png
---

## Decided
The feature graphic template shows two raw emulator shots by fixed file name. When raw shots are replaced, the template is changed in the same commit and the graphic is looked at once.

## Tried and ruled out
Relying on the store check to catch a missing raw: it only checks sizes, texts and the screenshot list, not the images the feature graphic loads.

## Watch out
Clearing the raw folder (replacing all raws with a new set) broke the left phone of the feature graphic without any error: the committed PNG was fine, so it only showed up on the next render. In the code: store/play/feature_graphic.html (img1, img2), store/play/screens/raw/, tool/render_store_graphics.sh. The Android shots from tool/android_screenshots.sh carry a thin border unless tool/clean_android_border.py ran on them.
