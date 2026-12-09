---
title: The Play feature graphic reads raw screenshots by name; deleting raws leaves an empty phone silently
author: Valiju
date: 2026-12-09
branch: feature/store-screenshots-2
cost: { minutes: 70, tokens: 1973937 }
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
  - store/ios/screenshots.tsv
  - store/ios/screenshots/de/01_track.png
  - store/ios/screenshots/de/02_stats.png
  - store/ios/screenshots/de/03_map.png
---

## Decided
The feature graphic template shows two raw emulator shots by fixed file name. When raw shots are replaced, the template is changed in the same commit and the graphic is looked at once.
The App Store set has ten motives and all ten are uploaded; nothing is held back any more. Enlarged excerpts sit over the spot they show.

## Tried and ruled out
Relying on the store check to catch a missing raw: it only checks sizes, texts and the screenshot list, not the images the feature graphic loads.
Placing an excerpt by its raw position alone: the excerpt then floats above the detail it enlarges and shows it twice.

## Watch out
Clearing the raw folder (replacing all raws with a new set) broke the left phone of the feature graphic without any error: the committed PNG was fine, so it only showed up on the next render. In the code: store/play/feature_graphic.html (img1, img2), store/play/screens/raw/, tool/render_store_graphics.sh. The Android shots from tool/android_screenshots.sh carry a thin border unless tool/clean_android_border.py ran on them.
On the 1320 x 2868 canvas the phone starts at about y 754 and draws the raw shot at about 0.635 of its size, so canvas y is roughly 754 + 0.635 * raw y. Crop an excerpt between two rows, not through one; a half-cut row looks like a bug. In the code: store/ios/screenshots.tsv (pop column), NOT_IN_STORE in tool/asc_screenshots.py (empty now), tool/render_ios_store_graphics.sh.
