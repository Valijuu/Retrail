---
title: The area pager opens its first page from a provider that must stay alive
author: Valiju
date: 2026-12-04
branch: fix/area-pager-followups
cost: { minutes: 10, tokens: 136138 }
id: l-533d8f20
scope: repo
status: active
src: agent
touches:
  - lib/domain/area_route_pages.dart
  - lib/domain/area_route_pages.sdd
  - lib/features/history_map/area_route_pager.dart
  - lib/features/history_map/history_map.sdd
  - lib/features/history_map/history_map_view.dart
  - lib/features/history_map/widgets/map_preview_card.dart
  - lib/l10n/app_de.arb
  - lib/l10n/app_en.arb
  - test/domain/area_route_pages_test.dart
  - test/history_map/area_pager_sync_test.dart
---

## Decided
The first page of a new area opens as soon as pages exist, even when the pages arrive after the pin was set (rides still loading). A card the user closed stays closed until the area changes. The route's rank uses its newest ride, not the ride nearest the pin.

## Tried and ruled out
Opening only when the pin is set: with rides still loading the card never opened.

## Watch out
In the code: lib/features/history_map/area_route_pager.dart (areaPagerSyncProvider), test/history_map/area_pager_sync_test.dart.
A Provider read with container.read and no listener is disposed at once, so its ref.listen never runs and nothing opens. Tests must keep it alive with container.listen, as the map view does by watching it.
